<?php

namespace Tests\Feature;

use App\Models\Announcement;
use App\Models\Course;
use App\Models\Tenant;
use App\Models\User;
use Illuminate\Foundation\Testing\RefreshDatabase;
use Illuminate\Http\UploadedFile;
use Illuminate\Support\Facades\DB;
use Illuminate\Support\Facades\Hash;
use Laravel\Sanctum\Sanctum;
use Tests\TestCase;

/** Who may manage users, announcements and purchases, across roles and schools. */
class AccessControlTest extends TestCase
{
    use RefreshDatabase;

    private Tenant $schoolA;
    private Tenant $schoolB;

    protected function setUp(): void
    {
        parent::setUp();
        $this->schoolA = Tenant::create(['tenant_name' => 'A', 'tenant_code' => 'A', 'email' => 'a@a.com', 'is_active' => true]);
        $this->schoolB = Tenant::create(['tenant_name' => 'B', 'tenant_code' => 'B', 'email' => 'b@b.com', 'is_active' => true]);
    }

    private function user(string $role, ?Tenant $tenant): User
    {
        $name = $role . '_' . User::count();

        return User::create(['name' => $name, 'username' => $name, 'password' => 'oldpass1', 'role' => $role, 'tenant_id' => $tenant?->id]);
    }

    private function actAs(string $role, ?Tenant $tenant): User
    {
        $user = $this->user($role, $tenant);
        Sanctum::actingAs($user, guard: 'sanctum');

        return $user;
    }

    private function edit(User $target)
    {
        return $this->putJson("/api/users/{$target->id}", ['name' => 'Edited', 'username' => $target->username, 'password' => 'newpass1']);
    }

    private function announcement(?Tenant $tenant): Announcement
    {
        return Announcement::create(['tenant_id' => $tenant?->id, 'title' => 't', 'message' => 'm']);
    }

    public function test_students_cannot_use_staff_routes(): void
    {
        $target = $this->user('student', $this->schoolA);
        $announcement = $this->announcement($this->schoolA);
        $this->actAs('student', $this->schoolA);

        $this->getJson('/api/users')->assertForbidden();
        $this->edit($target)->assertForbidden();
        $this->deleteJson("/api/users/{$target->id}")->assertForbidden();
        $this->getJson('/api/dashboard/tenant-stats')->assertForbidden();
        $this->postJson('/api/announcements', ['title' => 't', 'message' => 'm'])->assertForbidden();
        $this->putJson("/api/announcements/{$announcement->id}", ['title' => 't', 'message' => 'm'])->assertForbidden();
        $this->deleteJson("/api/announcements/{$announcement->id}")->assertForbidden();
        $this->getJson('/api/announcements')->assertOk();
    }

    public function test_staff_and_admins_cannot_touch_users_above_them_or_in_other_schools(): void
    {
        $cases = [
            'staff' => [['super_admin', null], ['admin', $this->schoolA], ['staff', $this->schoolA], ['student', $this->schoolB]],
            'admin' => [['super_admin', null], ['admin', $this->schoolA], ['admin', $this->schoolB], ['student', $this->schoolB]],
        ];
        foreach ($cases as $actorRole => $targets) {
            $this->actAs($actorRole, $this->schoolA);
            foreach ($targets as [$role, $tenant]) {
                $target = $this->user($role, $tenant);
                $this->edit($target)->assertForbidden();
                $this->deleteJson("/api/users/{$target->id}")->assertForbidden();
                $this->assertTrue(Hash::check('oldpass1', $target->fresh()->password));
            }
        }
    }

    public function test_allowed_user_management_still_works(): void
    {
        $cases = [['staff', 'student'], ['admin', 'student'], ['admin', 'staff'], ['super_admin', 'admin']];
        foreach ($cases as [$actorRole, $targetRole]) {
            $this->actAs($actorRole, $actorRole === 'super_admin' ? null : $this->schoolA);
            $target = $this->user($targetRole, $this->schoolA);
            $this->getJson('/api/users')->assertOk();
            $this->edit($target)->assertOk();
            $this->deleteJson("/api/users/{$target->id}")->assertOk();
            $this->assertNull($target->fresh());
        }
        $this->edit($this->actAs('admin', $this->schoolA))->assertOk();
    }

    public function test_announcements_are_managed_only_by_their_own_school(): void
    {
        $this->actAs('staff', $this->schoolA);
        foreach ([$this->schoolB, null] as $tenant) {
            $other = $this->announcement($tenant);
            $this->putJson("/api/announcements/{$other->id}", ['title' => 'x', 'message' => 'x'])->assertForbidden();
            $this->deleteJson("/api/announcements/{$other->id}")->assertForbidden();
        }

        $id = $this->postJson('/api/announcements', ['title' => 't', 'message' => 'm'])->assertCreated()->json('id');
        $this->putJson("/api/announcements/$id", ['title' => 'x', 'message' => 'x'])->assertOk();
        $this->deleteJson("/api/announcements/$id")->assertOk();

        $this->actAs('super_admin', null);
        $this->deleteJson('/api/announcements/' . $this->announcement($this->schoolB)->id)->assertOk();
    }

    public function test_import_goes_to_the_importers_own_school(): void
    {
        $import = fn (string $username) => $this->post('/api/users/import', [
            'file' => UploadedFile::fake()->createWithContent('s.csv', "name,username,password\nS,$username,pass123\n"),
        ], ['X-Tenant-Code' => 'B', 'Accept' => 'application/json'])->assertOk();

        $this->actAs('staff', $this->schoolA);
        $import('one');
        $this->assertDatabaseHas('users', ['username' => 'one', 'tenant_id' => $this->schoolA->id]);

        $this->actAs('super_admin', null);
        $import('two');
        $this->assertDatabaseHas('users', ['username' => 'two', 'tenant_id' => $this->schoolB->id]);
    }

    public function test_courses_cannot_be_unlocked_without_paying(): void
    {
        $course = Course::create(['name' => 'C', 'is_active' => true, 'price' => 999]);
        $this->actAs('student', $this->schoolA);

        $this->postJson('/api/payment/order', ['course_id' => $course->id])->assertStatus(503);
        config(['services.mock_payments' => true]);
        $this->app['env'] = 'production';
        $this->postJson('/api/payment/order', ['course_id' => $course->id])->assertStatus(503);

        $this->assertDatabaseCount('user_purchases', 0);
    }

    public function test_a_failed_verification_cannot_cancel_another_users_purchase(): void
    {
        $course = Course::create(['name' => 'C', 'is_active' => true, 'price' => 999]);
        $buyer = $this->user('student', $this->schoolA);
        DB::table('user_purchases')->insert(['user_id' => $buyer->id, 'course_id' => $course->id, 'transaction_id' => 'order_1', 'status' => 'successful']);
        $this->actAs('student', $this->schoolA);
        $body = ['razorpay_order_id' => 'order_1', 'razorpay_payment_id' => 'p', 'razorpay_signature' => 'bad'];

        $this->postJson('/api/payment/verify', $body)->assertStatus(503);
        config(['services.razorpay' => ['key' => 'k', 'secret' => 's']]);
        $this->postJson('/api/payment/verify', $body)->assertStatus(400);

        $this->assertDatabaseHas('user_purchases', ['transaction_id' => 'order_1', 'status' => 'successful']);
    }
}
