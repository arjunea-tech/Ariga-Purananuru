<?php

namespace App\Http\Controllers;

use App\Models\User;
use Illuminate\Http\Request;
use Illuminate\Support\Facades\Cache;
use Illuminate\Support\Facades\Hash;
use Illuminate\Support\Facades\Log;
use Illuminate\Support\Facades\Mail;
use Illuminate\Validation\ValidationException;

/** Self-service password and account actions. */
class AccountController extends Controller
{
    private const CODE_MINUTES = 15;
    private const MAX_TRIES = 5;

    public function changePassword(Request $request)
    {
        $validated = $request->validate([
            'current_password' => 'required|string',
            'password' => ['required', 'confirmed', ...User::passwordRules($request->user()->role)],
        ]);

        $user = $request->user();
        $this->requirePassword($user, $validated['current_password'], 'current_password');

        $user->update(['password' => $validated['password']]);
        // Sign out every other device.
        $user->tokens()->whereKeyNot($user->currentAccessToken()->getKey())->delete();

        return response()->json(['message' => 'Password changed successfully.']);
    }

    /** Students can delete their own account; staff accounts are removed by an admin. */
    public function destroy(Request $request)
    {
        $validated = $request->validate(['password' => 'required|string']);

        $user = $request->user();
        if ($user->role !== 'student') {
            return response()->json(['message' => 'Please ask your administrator to delete this account.'], 403);
        }
        $this->requirePassword($user, $validated['password'], 'password');

        $user->tokens()->delete();
        $user->delete();

        return response()->json(['message' => 'Your account has been deleted.']);
    }

    /** Emails a reset code. The reply is the same whether or not the account exists. */
    public function forgotPassword(Request $request)
    {
        $validated = $request->validate(['login' => 'required|string|max:255']);
        $user = User::findByLogin($validated['login']);

        if ($user?->email) {
            $code = (string) random_int(100000, 999999);
            Cache::put($this->cacheKey($user), ['hash' => Hash::make($code), 'tries' => 0], now()->addMinutes(self::CODE_MINUTES));

            try {
                Mail::raw(
                    "Your Azhagu Tamil password reset code is $code.\n\nIt expires in " . self::CODE_MINUTES . ' minutes. If you did not ask for it, ignore this email.',
                    fn ($mail) => $mail->to($user->email)->subject('Azhagu Tamil password reset code')
                );
            } catch (\Throwable $e) {
                Log::error('Password reset email failed: ' . $e->getMessage());
            }
        }

        return response()->json(['message' => 'If this account has an email address, we have sent a reset code to it. Otherwise, please ask your school to reset your password.']);
    }

    public function resetPassword(Request $request)
    {
        $validated = $request->validate([
            'login' => 'required|string|max:255',
            'code' => 'required|string',
            'password' => 'required|string|min:6|confirmed',
        ]);

        $user = User::findByLogin($validated['login']);
        $reset = $user ? Cache::get($this->cacheKey($user)) : null;

        if (!$reset || !Hash::check($validated['code'], $reset['hash'])) {
            if ($reset) {
                $reset['tries']++;
                $reset['tries'] >= self::MAX_TRIES
                    ? Cache::forget($this->cacheKey($user))
                    : Cache::put($this->cacheKey($user), $reset, now()->addMinutes(self::CODE_MINUTES));
            }
            throw ValidationException::withMessages(['code' => ['The code is wrong or has expired.']]);
        }

        $request->validate(['password' => User::passwordRules($user->role)]);

        Cache::forget($this->cacheKey($user));
        $user->update(['password' => $validated['password']]);
        $user->tokens()->delete();

        return response()->json(['message' => 'Password reset. Please sign in.']);
    }

    private function requirePassword(User $user, string $password, string $field): void
    {
        if (!Hash::check($password, $user->password)) {
            throw ValidationException::withMessages([$field => ['Incorrect password.']]);
        }
    }

    private function cacheKey(User $user): string
    {
        return 'password_reset_' . $user->id;
    }
}
