<?php

namespace Database\Seeders;

use App\Models\User;
use App\Models\Tenant;
use Illuminate\Database\Seeder;
use Illuminate\Support\Facades\Hash;
use Illuminate\Support\Facades\DB;

class DatabaseSeeder extends Seeder
{
    /**
     * Seed the application's database.
     */
    public function run(): void
    {
        // 1. Seed Super Admin. An existing one keeps its password.
        $password = config('app.super_admin_password');
        if (!$password) {
            if (app()->environment('production')) {
                throw new \RuntimeException('Set SUPER_ADMIN_PASSWORD in .env before seeding production.');
            }
            $password = 'admin123';
        }
        User::firstOrCreate(
            ['email' => 'admin@ariga.local'],
            [
                'username' => 'superadmin',
                'name' => 'Super Admin',
                'password' => $password,
                'role' => 'super_admin',
                'tenant_id' => null,
            ]
        );

        if (!app()->environment('production')) {
            $this->seedDemoUsers();
        }

        $this->call([
            TamilYappuSeeder::class,
            PracticeWordSeeder::class,
            EluthuActivitySeeder::class,
            YappuSeerActivitySeeder::class,
            YappuSeerWordSeeder::class,
            GlobalTenantSeeder::class,
        ]);
    }

    /** These have known passwords, so they are never seeded in production. */
    private function seedDemoUsers(): void
    {
        // 2. Seed a default Tenant (strictly required to link tenant-scoped users)
        $tenant = Tenant::updateOrCreate(
            ['tenant_code' => 'SCH-001'],
            [
                'tenant_name' => 'Ariga Public School',
                'contact_person' => 'Principal Office',
                'email' => 'contact@ariga.school',
                'is_active' => true,
                'primary_color' => '#7c3aed',
                'secondary_color' => '#db2777',
            ]
        );

        // 4. Seed Staff (School Coordinator)
        User::updateOrCreate(
            ['email' => 'staff@ariga.school'],
            [
                'username' => 'staff',
                'name' => 'Staff',
                'password' => Hash::make('test123'),
                'role' => 'staff',
                'tenant_id' => $tenant->id,
            ]
        );

        // 5. Seed Student
        User::updateOrCreate(
            ['username' => 'karthik'],
            [
                'name' => 'Karthik',
                'email' => null,
                'password' => Hash::make('test123'),
                'role' => 'student',
                'tenant_id' => $tenant->id,
            ]
        );
    }
}
