<?php

namespace Tests\Feature;

use App\Models\Admin;
use App\Models\User;
use Tests\TestCase;

class AuthGuardIsolationTest extends TestCase
{
    public function test_admin_and_sanctum_guards_use_separate_models(): void
    {
        $this->assertSame(Admin::class, config('auth.providers.admins.model'));
        $this->assertSame('admins', config('auth.guards.admin.provider'));
        $this->assertSame('admin_password_reset_tokens', config('auth.passwords.admins.table'));

        $this->assertSame(User::class, config('auth.providers.users.model'));
        $this->assertSame('users', config('auth.guards.sanctum.provider'));
        $this->assertNotSame(
            config('auth.guards.admin.provider'),
            config('auth.guards.sanctum.provider'),
        );
    }
}