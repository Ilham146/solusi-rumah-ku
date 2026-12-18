<?php

namespace Tests\Feature;

use App\Models\Service;
use App\Models\User;
use Database\Seeders\MakassarServiceCatalogSeeder;
use Illuminate\Foundation\Testing\RefreshDatabase;
use Illuminate\Support\Facades\DB;
use Illuminate\Support\Facades\Hash;
use Illuminate\Support\Str;
use Laravel\Sanctum\Sanctum;
use Tests\TestCase;

class BookingAndProfileApiTest extends TestCase
{
    use RefreshDatabase;

    public function test_update_me_edits_allowed_fields_only(): void
    {
        $user = User::findOrFail($this->createUser('cust'));
        $originalEmail = $user->email;
        $originalPhone = $user->phone;

        Sanctum::actingAs($user);

        $this->patchJson('/api/v1/auth/me', [
            'name' => 'Ilham Baru',
            'locale' => 'id',
            'timezone' => 'Asia/Makassar',
            'email' => 'hacked@example.test',
            'phone' => '628999999999',
        ])
            ->assertOk()
            ->assertJsonPath('user.name', 'Ilham Baru')
            ->assertJsonPath('user.email', $originalEmail)
            ->assertJsonPath('user.phone', $originalPhone)
            ->assertJsonPath('user.profile.locale', 'id')
            ->assertJsonPath('user.profile.timezone', 'Asia/Makassar');
    }

    public function test_customer_can_estimate_create_view_and_cancel_regular_booking(): void
    {
        $this->seed(MakassarServiceCatalogSeeder::class);
        $acService = Service::query()->where('slug', 'servis-ac')->firstOrFail();

        $customer = User::findOrFail($this->createUser('owner'));
        [$homePublicId, $addressPublicId] = $this->createHomeWithAddress($customer->id, -5.1477, 119.4327);
        $this->createTechnician(true, -5.1377, 119.4327, $acService->id); // ~1.1 km

        Sanctum::actingAs($customer);

        $this->postJson('/api/v1/bookings/estimate', [
            'home_public_id' => $homePublicId,
            'home_address_public_id' => $addressPublicId,
            'service_slug' => 'servis-ac',
        ])
            ->assertOk()
            ->assertJsonPath('data.base_service_fee', 75000)
            ->assertJsonPath('data.visit_fee', 20000)
            ->assertJsonPath('data.total_estimated_fee', 95000)
            ->assertJsonPath('data.within_service_area', true)
            ->assertJsonPath('data.nearby_technicians_count', 1);

        $createResponse = $this->postJson('/api/v1/bookings', [
            'home_public_id' => $homePublicId,
            'home_address_public_id' => $addressPublicId,
            'service_slug' => 'servis-ac',
            'problem_description' => 'AC ruang tamu tidak dingin dan berbunyi.',
        ])
            ->assertCreated()
            ->assertJsonPath('data.status', 'pending')
            ->assertJsonPath('data.total_estimated_fee', 95000)
            ->assertJsonCount(1, 'data.status_histories');

        $bookingPublicId = (string) $createResponse->json('data.public_id');

        $this->getJson('/api/v1/bookings')
            ->assertOk()
            ->assertJsonCount(1, 'data');

        $this->postJson("/api/v1/bookings/{$bookingPublicId}/cancel", [
            'reason' => 'Jadwal berubah',
        ])
            ->assertOk()
            ->assertJsonPath('data.status', 'cancelled')
            ->assertJsonPath('data.cancellation_reason', 'Jadwal berubah')
            ->assertJsonPath('data.status_histories.0.to_status', 'pending')
            ->assertJsonPath('data.status_histories.1.to_status', 'offering')
            ->assertJsonPath('data.status_histories.2.to_status', 'cancelled')
            ->assertJsonCount(3, 'data.status_histories');

        $this->postJson("/api/v1/bookings/{$bookingPublicId}/cancel")
            ->assertStatus(422);
    }

    public function test_sos_booking_requires_safety_disclaimer_acceptance(): void
    {
        $this->seed(MakassarServiceCatalogSeeder::class);
        $customer = User::findOrFail($this->createUser('sosuser'));
        [$homePublicId, $addressPublicId] = $this->createHomeWithAddress($customer->id, -5.1477, 119.4327);

        Sanctum::actingAs($customer);

        $this->postJson('/api/v1/bookings', [
            'home_public_id' => $homePublicId,
            'home_address_public_id' => $addressPublicId,
            'service_slug' => 'sos-korsleting-listrik',
            'problem_description' => 'MCB turun terus dan ada percikan.',
        ])
            ->assertStatus(422)
            ->assertJsonValidationErrors(['safety_disclaimer_accepted']);

        $this->postJson('/api/v1/bookings', [
            'home_public_id' => $homePublicId,
            'home_address_public_id' => $addressPublicId,
            'service_slug' => 'sos-korsleting-listrik',
            'problem_description' => 'MCB turun terus dan ada percikan.',
            'safety_disclaimer_accepted' => true,
        ])
            ->assertCreated()
            ->assertJsonPath('data.is_emergency', true)
            ->assertJsonPath('data.status', 'pending');
    }

    public function test_booking_enforces_home_and_owner_isolation(): void
    {
        $this->seed(MakassarServiceCatalogSeeder::class);

        $ownerA = User::findOrFail($this->createUser('ownera'));
        $ownerB = User::findOrFail($this->createUser('ownerb'));

        [$homeAPublicId, $addressAPublicId] = $this->createHomeWithAddress($ownerA->id, -5.1477, 119.4327);
        [$homeBPublicId, $addressBPublicId] = $this->createHomeWithAddress($ownerB->id, -5.1500, 119.4400);

        Sanctum::actingAs($ownerA);

        $this->postJson('/api/v1/bookings', [
            'home_public_id' => $homeAPublicId,
            'home_address_public_id' => $addressBPublicId,
            'service_slug' => 'servis-ac',
            'problem_description' => 'Tes lintas alamat.',
        ])->assertNotFound();

        $bookingPublicId = (string) $this->postJson('/api/v1/bookings', [
            'home_public_id' => $homeAPublicId,
            'home_address_public_id' => $addressAPublicId,
            'service_slug' => 'servis-ac',
            'problem_description' => 'AC kamar utama perlu dicuci.',
        ])->assertCreated()->json('data.public_id');

        Sanctum::actingAs($ownerB);

        $this->postJson('/api/v1/bookings', [
            'home_public_id' => $homeAPublicId,
            'service_slug' => 'servis-ac',
            'problem_description' => 'Akses tanpa izin.',
        ])->assertForbidden();

        $this->getJson("/api/v1/bookings/{$bookingPublicId}")->assertForbidden();
        $this->postJson("/api/v1/bookings/{$bookingPublicId}/cancel")->assertForbidden();

        $this->assertNotEmpty($homeBPublicId);
        $this->getJson('/api/v1/bookings')
            ->assertOk()
            ->assertJsonCount(0, 'data');
    }

    private function createUser(string $prefix): int
    {
        $suffix = Str::lower(Str::random(8));

        return DB::table('users')->insertGetId([
            'public_id' => (string) Str::uuid(),
            'name' => ucfirst($prefix).' '.$suffix,
            'email' => "{$prefix}-{$suffix}@example.test",
            'phone' => '62812'.str_pad((string) random_int(0, 99999999), 8, '0', STR_PAD_LEFT),
            'password' => Hash::make('password123'),
            'status' => 'active',
            'created_at' => now(),
            'updated_at' => now(),
        ]);
    }

    /**
     * @return array{0: string, 1: string}
     */
    private function createHomeWithAddress(int $userId, float $lat, float $lng): array
    {
        $homePublicId = (string) Str::uuid();
        $homeId = DB::table('homes')->insertGetId([
            'public_id' => $homePublicId,
            'name' => 'Rumah Makassar',
            'region_code' => 'ID-SN-MKS',
            'timezone' => 'Asia/Makassar',
            'created_by' => $userId,
            'created_at' => now(),
            'updated_at' => now(),
        ]);

        DB::table('home_members')->insert([
            'home_id' => $homeId,
            'user_id' => $userId,
            'role' => 'owner',
            'permissions' => '{}',
            'created_at' => now(),
            'updated_at' => now(),
        ]);

        $addressPublicId = (string) Str::uuid();
        DB::table('home_addresses')->insert([
            'public_id' => $addressPublicId,
            'home_id' => $homeId,
            'label' => 'Utama',
            'street_address' => 'Jl. Perintis Kemerdekaan, Makassar',
            'is_primary' => true,
            'location' => DB::raw("ST_SetSRID(ST_MakePoint({$lng}, {$lat}), 4326)::geography"),
            'created_at' => now(),
            'updated_at' => now(),
        ]);

        return [$homePublicId, $addressPublicId];
    }

    private function createTechnician(bool $acceptsSos, float $lat, float $lng, int $serviceId): void
    {
        $userId = $this->createUser('tech');
        $profileId = DB::table('technician_profiles')->insertGetId([
            'public_id' => (string) Str::uuid(),
            'user_id' => $userId,
            'verification_status' => 'verified',
            'is_online' => true,
            'accepts_sos' => $acceptsSos,
            'service_radius_m' => 10000,
            'region_code' => 'ID-SN-MKS',
            'created_at' => now(),
            'updated_at' => now(),
        ]);

        DB::table('technician_skills')->insert([
            'technician_profile_id' => $profileId,
            'service_id' => $serviceId,
            'is_active' => true,
            'experience_years' => 3,
            'created_at' => now(),
            'updated_at' => now(),
        ]);

        DB::table('technician_locations')->insert([
            'technician_profile_id' => $profileId,
            'recorded_at' => now(),
            'location' => DB::raw("ST_SetSRID(ST_MakePoint({$lng}, {$lat}), 4326)::geography"),
            'created_at' => now(),
            'updated_at' => now(),
        ]);
    }
}