<?php

namespace Tests\Feature;

use App\Models\Service;
use App\Models\ServiceCategory;
use App\Models\User;
use Database\Seeders\MakassarServiceCatalogSeeder;
use Illuminate\Foundation\Testing\RefreshDatabase;
use Illuminate\Support\Facades\DB;
use Illuminate\Support\Facades\Hash;
use Illuminate\Support\Str;
use Laravel\Sanctum\Sanctum;
use Tests\TestCase;

class CatalogAndSearchApiTest extends TestCase
{
    use RefreshDatabase;

    public function test_catalog_endpoints_filter_active_regular_sos_and_category(): void
    {
        $this->seed(MakassarServiceCatalogSeeder::class);

        $this->getJson('/api/v1/service-categories')
            ->assertOk()
            ->assertJsonCount(6, 'data');

        $this->getJson('/api/v1/services')
            ->assertOk()
            ->assertJsonCount(14, 'data');

        $this->getJson('/api/v1/services?emergency=0')
            ->assertOk()
            ->assertJsonCount(9, 'data');

        $sosResponse = $this->getJson('/api/v1/services?emergency=1')
            ->assertOk()
            ->assertJsonCount(5, 'data');

        foreach ($sosResponse->json('data') as $item) {
            $this->assertTrue($item['is_emergency']);
            $this->assertNotEmpty($item['safety_disclaimer']);
        }

        $this->getJson('/api/v1/services?category=kelistrikan')
            ->assertOk()
            ->assertJsonCount(2, 'data');

        $this->getJson('/api/v1/services/servis-ac')
            ->assertOk()
            ->assertJsonPath('data.slug', 'servis-ac')
            ->assertJsonPath('data.pricing.base_price', 75000)
            ->assertJsonPath('data.pricing.currency', 'IDR');

        // Layanan non-aktif tidak muncul di list maupun detail
        Service::query()->where('slug', 'home-cleaning')->update(['is_active' => false]);
        $this->getJson('/api/v1/services?emergency=0')->assertJsonCount(8, 'data');
        $this->getJson('/api/v1/services/home-cleaning')->assertNotFound();

        // Kategori non-aktif menyembunyikan layanan di bawahnya
        ServiceCategory::query()->where('slug', 'kelistrikan')->update(['is_active' => false]);
        $this->getJson('/api/v1/service-categories')->assertJsonCount(5, 'data');
        $this->getJson('/api/v1/services/instalasi-listrik')->assertNotFound();
    }

    public function test_nearby_technicians_requires_auth_enforces_sos_and_hides_coordinates(): void
    {
        $this->seed(MakassarServiceCatalogSeeder::class);

        $this->getJson('/api/v1/technicians/nearby?lat=-5.1477&lng=119.4327')
            ->assertUnauthorized();

        $sosElectric = Service::query()->where('slug', 'sos-korsleting-listrik')->firstOrFail();

        $customerId = $this->createUser('customer');
        Sanctum::actingAs(User::findOrFail($customerId));

        $sosTechPublicId = $this->createTechnician(true, -5.1400, 119.4327, $sosElectric->id);
        $this->createTechnician(false, -5.1450, 119.4327, $sosElectric->id);

        $response = $this->getJson('/api/v1/technicians/nearby?lat=-5.1477&lng=119.4327&service_slug=sos-korsleting-listrik')
            ->assertOk()
            ->assertJsonCount(1, 'data')
            ->assertJsonPath('data.0.public_id', $sosTechPublicId);

        $item = $response->json('data.0');
        $this->assertArrayNotHasKey('latitude', $item);
        $this->assertArrayNotHasKey('longitude', $item);
        $this->assertArrayNotHasKey('user_id', $item);
    }

    private function createUser(string $prefix): int
    {
        $suffix = Str::lower(Str::random(8));

        return DB::table('users')->insertGetId([
            'public_id' => (string) Str::uuid(),
            'name' => ucfirst($prefix).' '.$suffix,
            'email' => "{$prefix}-{$suffix}@example.test",
            'phone' => '0813'.str_pad((string) random_int(0, 99999999), 8, '0', STR_PAD_LEFT),
            'password' => Hash::make('password123'),
            'status' => 'active',
            'created_at' => now(),
            'updated_at' => now(),
        ]);
    }

    private function createTechnician(bool $acceptsSos, float $lat, float $lng, int $serviceId): string
    {
        $userId = $this->createUser('tech');
        $publicId = (string) Str::uuid();

        $profileId = DB::table('technician_profiles')->insertGetId([
            'public_id' => $publicId,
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
            'experience_years' => 2,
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

        return $publicId;
    }
}
