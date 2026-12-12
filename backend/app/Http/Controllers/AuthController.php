<?php

namespace App\Http\Controllers;

use App\Models\User;
use App\Models\Tenant;
use Illuminate\Http\Request;
use Illuminate\Support\Facades\Hash;
use Illuminate\Validation\ValidationException;

class AuthController extends Controller
{
    /**
     * Register a new user under a specific tenant.
     */
    public function register(Request $request)
    {
        $loginInput = $request->input('login') ?? $request->input('email') ?? $request->input('username');
        if ($loginInput) {
            $request->merge(['login' => $loginInput]);
        }

        $validated = $request->validate([
            'name' => 'required|string|max:255',
            'login' => 'required|string|max:255', // email or username
            'username' => 'nullable|string|max:50',
            'password' => 'required|string|min:6|confirmed',
            'role' => 'nullable|string|in:admin,staff,student',
            'tenant_code' => 'nullable|string|exists:tenants,tenant_code',
            'dob' => 'nullable|date',
        ]);

        // This route is public (no auth:sanctum middleware), so read the optional
        // bearer token explicitly: $request->user() would use the session guard.
        $actor = auth('sanctum')->user();

        // Who may create which role. Public sign-up creates students only.
        $creatableRoles = match ($actor?->role) {
            'super_admin' => ['admin', 'staff', 'student'],
            'admin'       => ['staff', 'student'],
            default       => ['student'],
        };
        $role = $validated['role'] ?? 'student';
        if (!in_array($role, $creatableRoles, true)) {
            return response()->json(['message' => 'You are not allowed to create a user with this role.'], 403);
        }
        $request->validate(['password' => User::passwordRules($role)]);

        $tenant = null;
        if ($actor && $actor->role !== 'super_admin' && $actor->tenant_id) {
            // Staff and admins create users in their own tenant only.
            $tenant = Tenant::find($actor->tenant_id);
        } elseif ($actor?->role === 'super_admin' && !empty($validated['tenant_code'])) {
            // Public sign-up never joins a school: that would unlock its courses for free.
            $tenant = Tenant::where('tenant_code', $validated['tenant_code'])->where('is_active', true)->first();
        } else {
            $tenant = Tenant::where('tenant_code', 'PUBLIC')->first();
        }

        if (!$tenant) {
            throw ValidationException::withMessages([
                'tenant_code' => ['A valid tenant could not be resolved. Please seed or create a tenant first.'],
            ]);
        }

        // Enforce max_users check (Option A: tenant-wide limit)
        $maxAllowedUsers = (int) \App\Models\Property::where('tenant_id', $tenant->id)
            ->where('is_active', true)
            ->sum('max_users');

        if ($maxAllowedUsers > 0) {
            $currentUserCount = User::where('tenant_id', $tenant->id)->count();
            if ($currentUserCount >= $maxAllowedUsers) {
                throw ValidationException::withMessages([
                    'login' => ["The registration limit of {$maxAllowedUsers} users for this tenant/school has been reached."],
                ]);
            }
        }

        $isEmail = filter_var($validated['login'], FILTER_VALIDATE_EMAIL);
        if (!$isEmail && mb_strlen($validated['login']) > 50) {
            throw ValidationException::withMessages(['login' => ['The username may not be longer than 50 characters.']]);
        }
        $email = $isEmail ? $validated['login'] : null;
        $username = $request->input('username');
        if (empty($username)) {
            $username = $isEmail ? substr(explode('@', $validated['login'])[0], 0, 40) : $validated['login'];
            $base = $username;
            $counter = 1;
            // An email's local part may be taken; a typed username must be free as it is.
            while ($isEmail && User::where('username', $username)->exists()) {
                $username = $base . $counter++;
            }
        }

        // Double check uniqueness
        $existsQuery = User::where('username', $username);
        if ($isEmail) {
            $existsQuery->orWhere('email', $email);
        }

        if ($existsQuery->exists()) {
            throw ValidationException::withMessages([
                'login' => ['This email or username is already registered.'],
            ]);
        }

        $user = User::create([
            'name' => $validated['name'],
            'email' => $email,
            'username' => $username,
            'password' => Hash::make($validated['password']),
            'role' => $role,
            'tenant_id' => $tenant->id,
            'dob' => $request->input('dob'),
        ]);

        $token = $user->issueToken();

        return response()->json([
            'user' => $user,
            'access_token' => $token,
            'token_type' => 'Bearer',
            'tenant_code' => $tenant->tenant_code,
        ], 201);
    }

    /**
     * Authenticate a user (email/username + password + optional tenant_code).
     */
    public function login(Request $request)
    {
        $validated = $request->validate([
            'login' => 'required|string', // username or email
            'password' => 'required|string',
            'tenant_code' => 'nullable|string',
        ]);

        $user = User::findByLogin($validated['login']);

        // Same message and same work whether or not the account exists.
        $passwordOk = Hash::check($validated['password'], $user->password ?? self::dummyHash());
        if (!$user || !$passwordOk) {
            throw ValidationException::withMessages([
                'login' => ['Incorrect username/email or password.'],
            ]);
        }

        if ($user->tenant_id && !$user->tenant?->is_active) {
            throw ValidationException::withMessages([
                'login' => ['Specified school/tenant is invalid or inactive.'],
            ]);
        }

        $token = $user->issueToken();

        return response()->json([
            'user' => $user,
            'access_token' => $token,
            'token_type' => 'Bearer',
            'tenant_code' => $user->tenant ? $user->tenant->tenant_code : null,
        ]);
    }

    /** A throwaway hash, so a login for an unknown account takes as long as a real one. */
    private static function dummyHash(): string
    {
        static $hash;

        return $hash ??= Hash::make('unused');
    }

    /**
     * Terminate user session.
     */
    public function logout(Request $request)
    {
        $request->user()->currentAccessToken()->delete();
        return response()->json(['message' => 'Logged out successfully']);
    }

    /**
     * Retrieve current user profile.
     */
    public function me(Request $request)
    {
        return response()->json($request->user()->load('tenant'));
    }

    /**
     * Batch import student accounts from a CSV file.
     */
    public function batchImport(Request $request)
    {
        $request->validate([
            'file' => 'required|file|mimes:csv,txt|max:4096',
        ]);

        $file = $request->file('file');
        $filePath = $file->getRealPath();

        $fileHandle = fopen($filePath, 'r');
        $header = fgetcsv($fileHandle);

        if (!$header) {
            return response()->json(['error' => 'The uploaded file is empty.'], 422);
        }

        // Clean headers (remove spaces and BOM)
        $header = array_map(function($h) {
            return strtolower(trim(preg_replace('/[\x00-\x1F\x80-\xFF]/', '', $h)));
        }, $header);

        $nameIdx = array_search('name', $header);
        $usernameIdx = array_search('username', $header);
        $passwordIdx = array_search('password', $header);

        if ($nameIdx === false) {
            fclose($fileHandle);
            return response()->json(['error' => 'CSV file must contain a "name" column.'], 422);
        }

        $activeTenant = null;
        if ($request->user()->role !== 'super_admin') {
            // The tenant header comes from the client, so only a super admin may choose the school.
            $activeTenant = Tenant::find($request->user()->tenant_id);
        } elseif (app()->bound('active_tenant')) {
            $activeTenant = app('active_tenant');
        } elseif ($request->has('tenant_code')) {
            $activeTenant = Tenant::where('tenant_code', $request->input('tenant_code'))->first();
        }

        if (!$activeTenant) {
            fclose($fileHandle);
            return response()->json(['error' => 'A valid school/tenant could not be resolved. Please select a tenant.'], 422);
        }

        $maxAllowedUsers = (int) \App\Models\Property::where('tenant_id', $activeTenant->id)
            ->where('is_active', true)
            ->sum('max_users');
        $currentUserCount = User::where('tenant_id', $activeTenant->id)->count();

        $importedUsers = [];
        $errors = [];
        $rowNumber = 1;

        while (($row = fgetcsv($fileHandle)) !== false) {
            $rowNumber++;

            if (empty($row) || count($row) < 1 || empty(trim($row[$nameIdx] ?? ''))) {
                continue;
            }

            $name = trim($row[$nameIdx]);

            // Read or generate username
            $username = null;
            if ($usernameIdx !== false && !empty(trim($row[$usernameIdx] ?? ''))) {
                $username = trim($row[$usernameIdx]);
            } else {
                $counter = User::where('tenant_id', $activeTenant->id)->count() + count($importedUsers) + 1;
                $username = strtolower($activeTenant->tenant_code) . '_std_' . str_pad($counter, 3, '0', STR_PAD_LEFT);
            }

            // Read or generate password
            $rawPassword = null;
            if ($passwordIdx !== false && !empty(trim($row[$passwordIdx] ?? ''))) {
                $rawPassword = trim($row[$passwordIdx]);
            } else {
                $rawPassword = bin2hex(random_bytes(3)); // 6 random characters
            }

            // Enforce max_users check (Option A: tenant-wide limit)
            if ($maxAllowedUsers > 0 && ($currentUserCount + count($importedUsers)) >= $maxAllowedUsers) {
                $errors[] = "Row {$rowNumber}: Cannot import student. Registration limit of {$maxAllowedUsers} users has been reached.";
                continue;
            }

            if (mb_strlen($username) > 50 || mb_strlen($name) > 255) {
                $errors[] = "Row {$rowNumber}: Name or username is too long.";
                continue;
            }

            // Verify unique username across DB
            if (User::where('username', $username)->exists()) {
                $errors[] = "Row {$rowNumber}: Username '{$username}' is already taken.";
                continue;
            }

            // Create Student
            $user = User::create([
                'name' => $name,
                'username' => $username,
                'email' => null,
                'password' => Hash::make($rawPassword),
                'role' => 'student',
                'tenant_id' => $activeTenant->id,
            ]);

            $importedUsers[] = [
                'id' => $user->id,
                'name' => $user->name,
                'username' => $user->username,
                'password' => $rawPassword,
            ];
        }

        fclose($fileHandle);

        return response()->json([
            'imported' => $importedUsers,
            'errors' => $errors,
        ]);
    }

    /**
     * Get list of users based on the requesting user's role.
     */
    public function indexUsers(Request $request)
    {
        return $this->getUsers($request);
    }

    public function getUsers(Request $request)
    {
        $user = $request->user();
        $query = User::with('tenant');

        if ($user->role === 'super_admin') {
            $selectedTenantId = $request->query('tenant_id');
            if ($selectedTenantId && $selectedTenantId !== 'all') {
                $query->where('tenant_id', $selectedTenantId);
            }
        } else {
            $query->where('tenant_id', $user->tenant_id);
            
            if ($user->role === 'admin') {
                $query->whereIn('role', ['admin', 'staff', 'student']);
            } else if ($user->role === 'staff') {
                $query->where('role', 'student');
            }
        }

        return response()->json($query->orderBy('name', 'asc')->get()->makeHidden('avatar'));
    }

    /**
     * Whether $actor may edit or delete $target: super admins anyone, admins the
     * staff and students of their school, staff the students of their school.
     */
    private function canManage(User $actor, User $target): bool
    {
        if ($actor->role === 'super_admin') {
            return true;
        }

        $manageableRoles = match ($actor->role) {
            'admin' => ['staff', 'student'],
            'staff' => ['student'],
            default => [],
        };

        return $actor->tenant_id !== null
            && (int) $actor->tenant_id === (int) $target->tenant_id
            && in_array($target->role, $manageableRoles, true);
    }

    /**
     * Update an existing user.
     */
    public function updateUser(Request $request, User $user)
    {
        $actor = $request->user();
        if ($actor->id !== $user->id && !$this->canManage($actor, $user)) {
            return response()->json(['message' => 'You are not allowed to edit this user.'], 403);
        }

        $validated = $request->validate([
            'name' => 'required|string|max:255',
            'username' => 'required|string|max:50|unique:users,username,' . $user->id,
            'password' => ['nullable', ...User::passwordRules($user->role)],
            'dob' => 'nullable|date',
        ]);

        $user->name = $validated['name'];
        $user->username = $validated['username'];
        $user->dob = $request->input('dob');
        
        if (!empty($validated['password'])) {
            $user->password = Hash::make($validated['password']);
        }

        $user->save();

        if (!empty($validated['password'])) {
            // A new password signs the user out everywhere, except the device making the change.
            $user->tokens()
                ->when($actor->id === $user->id, fn ($q) => $q->whereKeyNot($actor->currentAccessToken()->getKey()))
                ->delete();
        }

        return response()->json(['message' => 'User updated successfully', 'user' => $user]);
    }

    /**
     * Update current user profile.
     */
    public function updateProfile(Request $request)
    {
        $user = $request->user();

        // Convert empty string email to null to prevent SQL unique constraint issues
        $email = $request->input('email');
        if (is_string($email) && trim($email) === '') {
            $email = null;
        }

        $validated = $request->validate([
            'name' => 'required|string|max:255',
            'email' => 'nullable|email|unique:users,email,' . $user->id,
            // A bundled image path or an uploaded photo (2 MB as base64).
            'avatar' => ['nullable', 'string', 'max:2900000', 'regex:#^(assets/|https://|data:image/(png|jpe?g|gif|webp);base64,)#'],
        ]);

        $updateData = ['name' => $validated['name'], 'email' => $email];
        // Clients that do not edit the photo leave it out.
        if ($request->has('avatar')) {
            $updateData['avatar'] = $validated['avatar'] ?? null;
        }
        $user->update($updateData);

        return response()->json([
            'message' => 'Profile updated successfully',
            'user' => $user->fresh()
        ]);
    }

    /**
     * Delete a user account and cleanup related tables.
     */
    public function deleteUser(Request $request, $id)
    {
        $user = User::find($id);
        if (!$user) {
            return response()->json(['message' => 'User not found'], 404);
        }

        if ($request->user() && $request->user()->id == $user->id) {
            return response()->json(['message' => 'You cannot delete your own active account.'], 400);
        }

        if (!$this->canManage($request->user(), $user)) {
            return response()->json(['message' => 'You are not allowed to delete this user.'], 403);
        }

        // Progress, purchases and tickets go with the user through their foreign keys.
        $user->tokens()->delete();
        $user->delete();

        return response()->json(['message' => 'User deleted successfully']);
    }

    public function destroyUser(Request $request, $id)
    {
        return $this->deleteUser($request, $id);
    }
}
