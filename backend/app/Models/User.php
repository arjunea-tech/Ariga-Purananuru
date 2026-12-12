<?php

namespace App\Models;

use Illuminate\Validation\Rules\Password;
// use Illuminate\Contracts\Auth\MustVerifyEmail;
use Database\Factories\UserFactory;
use Illuminate\Database\Eloquent\Factories\HasFactory;
use Illuminate\Foundation\Auth\User as Authenticatable;
use Illuminate\Notifications\Notifiable;
use Laravel\Sanctum\HasApiTokens;

class User extends Authenticatable
{
    /** @use HasFactory<UserFactory> */
    use HasApiTokens, HasFactory, Notifiable;

    /**
     * The attributes that are mass assignable.
     *
     * @var list<string>
     */
    protected $fillable = [
        'name',
        'email',
        'username',
        'password',
        'role',
        'tenant_id',
        'dob',
        'avatar',
    ];

    /**
     * The attributes that should be hidden for serialization.
     *
     * @var list<string>
     */
    protected $hidden = [
        'password',
        'remember_token',
    ];

    /**
     * Get the attributes that should be cast.
     *
     * @return array<string, string>
     */
    protected function casts(): array
    {
        return [
            'email_verified_at' => 'datetime',
            'password' => 'hashed',
        ];
    }

    /** Signs the user in. Accounts that manage others have to sign in again every day. */
    public function issueToken(): string
    {
        $expiresAt = $this->role === 'student' ? null : now()->addHours(12);

        return $this->createToken('auth_token', ['*'], $expiresAt)->plainTextToken;
    }

    /** Validation rules for a new password; stricter for accounts that manage others. */
    public static function passwordRules(string $role): array
    {
        return $role === 'student'
            ? ['string', 'min:6']
            : ['string', Password::min(8)->letters()->numbers()];
    }

    /** Finds a user by what they type on the sign-in form: email or username. */
    public static function findByLogin(string $login): ?self
    {
        $field = filter_var($login, FILTER_VALIDATE_EMAIL) ? 'email' : 'username';

        return static::where($field, $login)->first();
    }

    /**
     * Relationship with Tenant
     */
    public function tenant(): \Illuminate\Database\Eloquent\Relations\BelongsTo
    {
        return $this->belongsTo(Tenant::class);
    }
}
