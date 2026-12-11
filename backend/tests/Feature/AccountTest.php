<?php

namespace Tests\Feature;

use App\Models\Tenant;
use App\Models\User;
use Illuminate\Foundation\Testing\RefreshDatabase;
use Illuminate\Support\Facades\Cache;
use Illuminate\Support\Facades\Hash;
use Tests\TestCase;

/** Signing in, passwords and account deletion. */
class AccountTest extends TestCase
{
    use RefreshDatabase;

    private Tenant $school;

    protected function setUp(): void
    {
        parent::setUp();
        $this->school = Tenant::create(['tenant_name' => 'A', 'tenant_code' => 'A', 'email' => 'a@a.com', 'is_active' => true]);
        Tenant::create(['tenant_name' => 'P', 'tenant_code' => 'PUBLIC', 'email' => 'p@a.com', 'is_active' => true]);
    }

    private function user(string $role = 'student', string $name = 'stu'): User
    {
        return User::create(['name' => $name, 'username' => $name, 'email' => "$name@x.com", 'password' => 'oldpass1', 'role' => $role, 'tenant_id' => $this->school->id]);
    }

    /** Sends the next request with this bearer token. */
    private function asToken(string $token): static
    {
        $this->app['auth']->forgetGuards();

        return $this->withToken($token);
    }

    private function asUser(User $user): static
    {
        return $this->asToken($user->createToken('t')->plainTextToken);
    }

    private function tokenWorks(string $token): bool
    {
        return $this->asToken($token)->getJson('/api/me')->status() === 200;
    }

    public function test_sign_in_does_not_reveal_which_accounts_exist(): void
    {
        $this->user();
        $bad = fn (string $login) => $this->postJson('/api/login', ['login' => $login, 'password' => 'nope'])->assertStatus(422)->json('message');
        $this->assertSame($bad('nobody'), $bad('stu'));
    }

    public function test_the_sign_in_limit_cannot_be_avoided_with_a_fake_ip(): void
    {
        $this->user();
        for ($i = 0; $i < 6; $i++) {
            $status = $this->withServerVariables(['REMOTE_ADDR' => '203.0.113.9'])
                ->postJson('/api/login', ['login' => 'stu', 'password' => 'nope'], ['X-Forwarded-For' => "1.2.3.$i"])->status();
        }
        $this->assertSame(429, $status);
    }

    public function test_users_of_a_closed_school_are_locked_out(): void
    {
        $user = $this->user();
        $this->school->update(['is_active' => false]);
        $this->asUser($user)->getJson('/api/me')->assertUnauthorized();
        $this->postJson('/api/login', ['login' => 'stu', 'password' => 'oldpass1'])->assertStatus(422);
    }

    public function test_public_sign_up_cannot_join_a_school(): void
    {
        $body = ['name' => 'N', 'login' => 'newbie', 'password' => 'secret1', 'password_confirmation' => 'secret1', 'tenant_code' => 'A'];
        $this->postJson('/api/register', $body)->assertCreated()->assertJson(['tenant_code' => 'PUBLIC']);
        $this->postJson('/api/register', $body)->assertStatus(422);
        $this->postJson('/api/register', ['login' => str_repeat('a', 60)] + $body)->assertStatus(422);
    }

    public function test_changing_the_password_signs_out_other_devices(): void
    {
        $user = $this->user();
        $other = $user->createToken('other')->plainTextToken;
        $mine = $user->createToken('mine')->plainTextToken;
        $change = fn (string $current) => $this->asToken($mine)->putJson('/api/password', ['current_password' => $current, 'password' => 'newpass1', 'password_confirmation' => 'newpass1']);

        $change('wrong')->assertStatus(422);
        $change('oldpass1')->assertOk();
        $this->assertTrue(Hash::check('newpass1', $user->fresh()->password));
        $this->assertFalse($this->tokenWorks($other));
        $this->assertTrue($this->tokenWorks($mine));
    }

    public function test_a_reset_by_staff_signs_the_student_out(): void
    {
        $student = $this->user();
        $token = $student->createToken('t')->plainTextToken;
        $this->asUser($this->user('staff', 'staffa'))
            ->putJson("/api/users/{$student->id}", ['name' => 'S', 'username' => 'stu', 'password' => 'newpass1'])->assertOk();
        $this->assertFalse($this->tokenWorks($token));
    }

    public function test_students_can_delete_their_account(): void
    {
        $student = $this->user();
        $this->asUser($student)->deleteJson('/api/account', ['password' => 'wrong'])->assertStatus(422);
        $this->asUser($student)->deleteJson('/api/account', ['password' => 'oldpass1'])->assertOk();
        $this->assertNull($student->fresh());

        $this->asUser($this->user('admin', 'admina'))->deleteJson('/api/account', ['password' => 'oldpass1'])->assertForbidden();
    }

    public function test_a_forgotten_password_is_reset_with_an_emailed_code(): void
    {
        $user = $this->user();
        $token = $user->createToken('t')->plainTextToken;
        $unknown = $this->postJson('/api/forgot-password', ['login' => 'nobody'])->assertOk()->json();
        $known = $this->postJson('/api/forgot-password', ['login' => 'stu'])->assertOk()->json();
        $this->assertSame($unknown, $known);

        $mail = app('mailer')->getSymfonyTransport()->messages()->last()->getOriginalMessage();
        $this->assertSame('stu@x.com', $mail->getTo()[0]->getAddress());
        preg_match('/\d{6}/', $mail->getTextBody(), $code);

        $reset = fn (string $c) => $this->postJson('/api/reset-password', ['login' => 'stu', 'code' => $c, 'password' => 'newpass1', 'password_confirmation' => 'newpass1']);
        $reset('000000')->assertStatus(422);
        $reset($code[0])->assertOk();
        $reset($code[0])->assertStatus(422);
        $this->assertTrue(Hash::check('newpass1', $user->fresh()->password));
        $this->assertFalse($this->tokenWorks($token));
    }

    public function test_a_reset_code_dies_after_five_wrong_tries(): void
    {
        $user = $this->user();
        Cache::put('password_reset_' . $user->id, ['hash' => Hash::make('123456'), 'tries' => 0], 900);
        $try = fn (string $code, string $ip) => $this->withServerVariables(['REMOTE_ADDR' => $ip])->postJson('/api/reset-password',
            ['login' => 'stu', 'code' => $code, 'password' => 'newpass1', 'password_confirmation' => 'newpass1']);

        for ($i = 0; $i < 5; $i++) {
            $try('999999', "203.0.113.$i")->assertStatus(422);
        }
        $try('123456', '203.0.113.9')->assertStatus(422);
    }

    public function test_profile_photos_are_checked(): void
    {
        $user = $this->user();
        $save = fn (array $extra) => $this->asUser($user)->putJson('/api/profile', $extra + ['name' => 's', 'email' => 'stu@x.com']);
        $save(['avatar' => 'assets/a.png'])->assertOk();
        $save([])->assertOk();
        $this->assertSame('assets/a.png', $user->fresh()->avatar);
        $save(['avatar' => 'javascript:alert(1)'])->assertStatus(422);
        $save(['avatar' => 'data:image/png;base64,' . str_repeat('a', 3000000)])->assertStatus(422);
    }
}
