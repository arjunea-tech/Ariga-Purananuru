<?php

namespace Tests\Feature;

use App\Models\Tenant;
use App\Models\User;
use Illuminate\Foundation\Testing\RefreshDatabase;
use Laravel\Sanctum\Sanctum;
use Tests\TestCase;

/**
 * /api/register is public, so the role and tenant of the new account
 * must depend on who is calling it, not on what the request says.
 */
class RegisterRoleTest extends TestCase
{
    use RefreshDatabase;

    private Tenant $public;
    private Tenant $school;
    private Tenant $otherSchool;

    protected function setUp(): void
    {
        parent::setUp();
        $this->public = Tenant::create(['tenant_name' => 'Public', 'tenant_code' => 'PUBLIC']);
        $this->school = Tenant::create(['tenant_name' => 'School A', 'tenant_code' => 'SCHOOL_A']);
        $this->otherSchool = Tenant::create(['tenant_name' => 'School B', 'tenant_code' => 'SCHOOL_B']);
    }

    private function payload(array $overrides = []): array
    {
        return array_merge([
            'name' => 'New Person',
            'login' => 'new_person',
            'password' => 'secret123',
            'password_confirmation' => 'secret123',
        ], $overrides);
    }

    private function actingAsRole(string $role, ?Tenant $tenant): User
    {
        $user = User::create([
            'name' => "Acting $role",
            'username' => "acting_$role",
            'password' => 'secret123',
            'role' => $role,
            'tenant_id' => $tenant?->id,
        ]);
        Sanctum::actingAs($user, guard: 'sanctum');
        return $user;
    }

    public function test_public_signup_creates_a_student_in_public_tenant(): void
    {
        $this->postJson('/api/register', $this->payload(['role' => 'student']))->assertCreated();

        $this->assertDatabaseHas('users', [
            'username' => 'new_person',
            'role' => 'student',
            'tenant_id' => $this->public->id,
        ]);
    }

    public function test_public_signup_without_role_defaults_to_student(): void
    {
        $this->postJson('/api/register', $this->payload())->assertCreated();

        $this->assertDatabaseHas('users', ['username' => 'new_person', 'role' => 'student']);
    }

    public function test_public_signup_cannot_create_admin_or_staff(): void
    {
        foreach (['admin', 'staff'] as $role) {
            $this->postJson('/api/register', $this->payload(['role' => $role, 'login' => "x_$role"]))
                ->assertForbidden();
        }

        $this->assertDatabaseMissing('users', ['role' => 'admin']);
        $this->assertDatabaseMissing('users', ['role' => 'staff']);
    }

    public function test_super_admin_can_create_admin_in_chosen_tenant(): void
    {
        $this->actingAsRole('super_admin', null);

        $this->postJson('/api/register', $this->payload(['role' => 'admin', 'tenant_code' => 'SCHOOL_B']))
            ->assertCreated();

        $this->assertDatabaseHas('users', [
            'username' => 'new_person',
            'role' => 'admin',
            'tenant_id' => $this->otherSchool->id,
        ]);
    }

    public function test_admin_can_create_staff_but_not_admin(): void
    {
        $this->actingAsRole('admin', $this->school);

        $this->postJson('/api/register', $this->payload(['role' => 'admin']))->assertForbidden();
        $this->postJson('/api/register', $this->payload(['role' => 'staff']))->assertCreated();

        $this->assertDatabaseHas('users', ['username' => 'new_person', 'role' => 'staff']);
    }

    public function test_admin_creates_users_in_own_tenant_even_if_another_is_requested(): void
    {
        $this->actingAsRole('admin', $this->school);

        $this->postJson('/api/register', $this->payload(['role' => 'student', 'tenant_code' => 'SCHOOL_B']))
            ->assertCreated();

        $this->assertDatabaseHas('users', [
            'username' => 'new_person',
            'tenant_id' => $this->school->id,
        ]);
    }

    public function test_staff_can_create_students_only(): void
    {
        $this->actingAsRole('staff', $this->school);

        $this->postJson('/api/register', $this->payload(['role' => 'staff']))->assertForbidden();
        $this->postJson('/api/register', $this->payload(['role' => 'student']))->assertCreated();

        $this->assertDatabaseHas('users', [
            'username' => 'new_person',
            'role' => 'student',
            'tenant_id' => $this->school->id,
        ]);
    }

    public function test_test_db_route_is_gone(): void
    {
        $this->getJson('/api/test-db')->assertNotFound();
    }
}
