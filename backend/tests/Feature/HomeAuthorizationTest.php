<?php

namespace Tests\Feature;

use App\Models\User;
use Illuminate\Foundation\Testing\RefreshDatabase;
use Illuminate\Support\Str;
use Laravel\Sanctum\Sanctum;
use Tests\TestCase;

class HomeAuthorizationTest extends TestCase
{
    use RefreshDatabase;

    private function createActiveUser(string $email, string $phone): User
    {
        $user = User::create([
            'public_id' => (string) Str::uuid(),
            'name' => 'User Uji',
            'email' => $email,
            'phone' => $phone,
            'password' => 'Password123!',
            'status' => 'active',
        ]);

        $user->forceFill(['phone_verified_at' => now()])->save();

        return $user;
    }

    private function homePayload(string $name = 'Rumah Tamalanrea'): array
    {
        return [
            'name' => $name,
            'address' => [
                'label' => 'Utama',
                'street_address' => 'Jl. Contoh No. 1, Tamalanrea, Makassar',
                'latitude' => -5.1477,
                'longitude' => 119.4327,
            ],
        ];
    }

    public function test_unauthenticated_request_to_homes_is_rejected(): void
    {
        $this->getJson('/api/v1/homes')->assertUnauthorized();
    }

    public function test_owner_can_crud_own_home_via_public_id(): void
    {
        $owner = $this->createActiveUser('owner@example.test', '6281200000001');
        Sanctum::actingAs($owner, ['customer:access']);

        $createResp = $this->postJson('/api/v1/homes', $this->homePayload());
        $createResp->assertCreated()
            ->assertJsonPath('data.name', 'Rumah Tamalanrea')
            ->assertJsonPath('data.members.0.role', 'owner');

        $homePublicId = (string) $createResp->json('data.public_id');

        $this->getJson('/api/v1/homes')
            ->assertOk()
            ->assertJsonCount(1, 'data')
            ->assertJsonPath('data.0.public_id', $homePublicId);

        $this->getJson("/api/v1/homes/{$homePublicId}")
            ->assertOk()
            ->assertJsonPath('data.public_id', $homePublicId);

        $this->patchJson("/api/v1/homes/{$homePublicId}", ['name' => 'Rumah Utama'])
            ->assertOk()
            ->assertJsonPath('data.name', 'Rumah Utama');

        $this->deleteJson("/api/v1/homes/{$homePublicId}")->assertOk();

        $this->assertSoftDeleted('homes', ['public_id' => $homePublicId]);
        $this->getJson('/api/v1/homes')->assertOk()->assertJsonCount(0, 'data');
    }

    public function test_non_member_cannot_access_update_or_delete_another_users_home(): void
    {
        $owner = $this->createActiveUser('owner2@example.test', '6281200000002');
        $stranger = $this->createActiveUser('stranger@example.test', '6281200000003');

        Sanctum::actingAs($owner, ['customer:access']);
        $homePublicId = (string) $this->postJson('/api/v1/homes', $this->homePayload('Rumah Rahasia'))
            ->assertCreated()
            ->json('data.public_id');

        $this->app['auth']->forgetGuards();
        Sanctum::actingAs($stranger, ['customer:access']);

        $this->getJson('/api/v1/homes')->assertOk()->assertJsonCount(0, 'data');
        $this->getJson("/api/v1/homes/{$homePublicId}")->assertForbidden();
        $this->patchJson("/api/v1/homes/{$homePublicId}", ['name' => 'Diambil'])->assertForbidden();
        $this->deleteJson("/api/v1/homes/{$homePublicId}")->assertForbidden();

        $this->assertDatabaseHas('homes', [
            'public_id' => $homePublicId,
            'name' => 'Rumah Rahasia',
            'deleted_at' => null,
        ]);
    }
}