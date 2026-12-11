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

        $tenant = null;
        if ($actor && $actor->role !== 'super_admin' && $actor->tenant_id) {
            // Staff and admins create users in their own tenant only.
            $tenant = Tenant::find($actor->tenant_id);
        } elseif (!empty($validated['tenant_code'])) {
            $tenant = Tenant::where('tenant_code', $validated['tenant_code'])->first();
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
        $email = $isEmail ? $validated['login'] : null;
        $username = $request->input('username');
        if (empty($username)) {
            $username = $isEmail ? explode('@', $validated['login'])[0] : $validated['login'];
            $base = $username;
            $counter = 1;
            while (User::where('username', $username)->exists()) {
                $username = $base . $counter++;
            }
        }

        // Double check uniqueness
        $existsQuery = User::query();
        if ($isEmail) {
            $existsQuery->where('email', $email);
        } else {
            $existsQuery->where('username', $username);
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

        $token = $user->createToken('auth_token')->plainTextToken;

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

        $isEmail = filter_var($validated['login'], FILTER_VALIDATE_EMAIL);
        $field = $isEmail ? 'email' : 'username';

        // Find user globally by email or username
        $user = User::where($field, $validated['login'])->first();

        if (!$user) {
            throw ValidationException::withMessages([
                'login' => ['Username/Email not found.'],
            ]);
        }

        // If user is tenant-scoped, check if tenant is active
        if ($user->tenant_id) {
            $tenant = Tenant::find($user->tenant_id);
            if (!$tenant || !$tenant->is_active) {
                throw ValidationException::withMessages([
                    'login' => ['Specified school/tenant is invalid or inactive.'],
                ]);
            }
        }

        // Removed legacy check that required staff (formerly property_manager) 
        // to have a matching property_code. Staff can now be generic academy users.


        // Verify password
        if (!Hash::check($validated['password'], $user->password)) {
            throw ValidationException::withMessages([
                'password' => ['Incorrect password.'],
            ]);
        }

        $token = $user->createToken('auth_token')->plainTextToken;

        return response()->json([
            'user' => $user,
            'access_token' => $token,
            'token_type' => 'Bearer',
            'tenant_code' => $user->tenant ? $user->tenant->tenant_code : null,
        ]);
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

            if (empty($row) || count($row) < 1 || empty(trim($row[$nameIdx]))) {
                continue;
            }

            $name = trim($row[$nameIdx]);

            // Read or generate username
            $username = null;
            if ($usernameIdx !== false && !empty(trim($row[$usernameIdx]))) {
                $username = trim($row[$usernameIdx]);
            } else {
                $counter = User::where('tenant_id', $activeTenant->id)->count() + count($importedUsers) + 1;
                $username = strtolower($activeTenant->tenant_code) . '_std_' . str_pad($counter, 3, '0', STR_PAD_LEFT);
            }

            // Read or generate password
            $rawPassword = null;
            if ($passwordIdx !== false && !empty(trim($row[$passwordIdx]))) {
                $rawPassword = trim($row[$passwordIdx]);
            } else {
                $rawPassword = bin2hex(random_bytes(3)); // 6 random characters
            }

            // Enforce max_users check (Option A: tenant-wide limit)
            if ($maxAllowedUsers > 0 && ($currentUserCount + count($importedUsers)) >= $maxAllowedUsers) {
                $errors[] = "Row {$rowNumber}: Cannot import student. Registration limit of {$maxAllowedUsers} users has been reached.";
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

        return response()->json($query->orderBy('name', 'asc')->get());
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
            'username' => 'required|string|max:255|unique:users,username,' . $user->id,
            'password' => 'nullable|string|min:6',
            'dob' => 'nullable|date',
        ]);

        $user->name = $validated['name'];
        $user->username = $validated['username'];
        $user->dob = $request->input('dob');
        
        if (!empty($validated['password'])) {
            $user->password = Hash::make($validated['password']);
        }

        $user->save();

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
            'avatar' => 'nullable|string',
        ]);

        try {
            $updateData = [
                'name' => $validated['name'],
                'email' => $email,
            ];

            if (\Illuminate\Support\Facades\Schema::hasColumn('users', 'avatar')) {
                $updateData['avatar'] = $validated['avatar'] ?? null;
            }

            $user->update($updateData);

            return response()->json([
                'message' => 'Profile updated successfully',
                'user' => $user->fresh()
            ]);
        } catch (\Throwable $e) {
            $user->name = $validated['name'];
            if ($email !== null) {
                $user->email = $email;
            }
            $user->save();

            return response()->json([
                'message' => 'Profile updated successfully',
                'user' => $user
            ]);
        }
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

        try {
            \Illuminate\Support\Facades\DB::beginTransaction();

            if (\Illuminate\Support\Facades\Schema::hasTable('user_purchases')) {
                \Illuminate\Support\Facades\DB::table('user_purchases')->where('user_id', $user->id)->delete();
            }
            if (\Illuminate\Support\Facades\Schema::hasTable('student_progress')) {
                \Illuminate\Support\Facades\DB::table('student_progress')->where('user_id', $user->id)->delete();
            }
            if (\Illuminate\Support\Facades\Schema::hasTable('user_streaks')) {
                \Illuminate\Support\Facades\DB::table('user_streaks')->where('user_id', $user->id)->delete();
            }
            if (\Illuminate\Support\Facades\Schema::hasTable('support_tickets')) {
                \Illuminate\Support\Facades\DB::table('support_tickets')->where('user_id', $user->id)->delete();
            }

            $user->tokens()->delete();
            $user->delete();

            \Illuminate\Support\Facades\DB::commit();

            return response()->json(['message' => 'User deleted successfully']);
        } catch (\Throwable $e) {
            \Illuminate\Support\Facades\DB::rollBack();
            return response()->json(['message' => 'Failed to delete user: ' . $e->getMessage()], 500);
        }
    }

    public function destroyUser(Request $request, $id)
    {
        return $this->deleteUser($request, $id);
    }
}
