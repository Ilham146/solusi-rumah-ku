<?php

namespace Tests\Feature;

use App\Models\Booking;
use App\Models\BookingOffer;
use App\Models\Service;
use App\Models\TechnicianProfile;
use App\Models\User;
use App\Modules\Bookings\Enums\BookingStatus;
use App\Modules\Bookings\Services\BookingDispatchService;
use Database\Seeders\MakassarServiceCatalogSeeder;
use Illuminate\Foundation\Testing\RefreshDatabase;
use Illuminate\Support\Facades\DB;
use Illuminate\Support\Facades\Hash;
use Illuminate\Support\Str;
use Laravel\Sanctum\Sanctum;
use Tests\TestCase;

class MitraDispatchApiTest extends TestCase
{
    use RefreshDatabase;

    public function test_mitra_routes_reject_unauthenticated_and_customer_tokens(): void
    {
        $this->getJson('/api/v1/mitra/profile')->assertUnauthorized();

        $customer = User::findOrFail($this->createUser('cust'));
        Sanctum::actingAs($customer, ['customer:access']);

        $this->getJson('/api/v1/mitra/profile')->assertForbidden();
        $this->postJson('/api/v1/mitra/location', ['lat' => -5.1477, 'lng' => 119.4327])->assertForbidden();
    }

    public function test_technician_onboarding_skills_availability_and_postgis_location(): void
    {
        $this->seed(MakassarServiceCatalogSeeder::class);

        $techUser = User::findOrFail($this->createUser('mitra'));
        Sanctum::actingAs($techUser, ['mitra:access']);

        $this->postJson('/api/v1/mitra/profile', [
            'business_name' => 'Teknik Sejuk Makassar',
            'bio' => 'Spesialis AC dan kelistrikan rumah.',
            'service_radius_m' => 12000,
            'accepts_sos' => true,
        ])
            ->assertCreated()
            ->assertJsonPath('data.verification_status', 'pending')
            ->assertJsonPath('data.is_online', false);

        // Tidak boleh online sebelum diverifikasi admin
        $this->patchJson('/api/v1/mitra/profile', ['is_online' => true])
            ->assertStatus(422);

        // Registrasi ganda ditolak
        $this->postJson('/api/v1/mitra/profile', ['business_name' => 'Duplikat'])
            ->assertStatus(409);

        // Sync skills
        $this->putJson('/api/v1/mitra/skills', [
            'skills' => [
                ['service_slug' => 'servis-ac', 'experience_years' => 4],
                ['service_slug' => 'sos-korsleting-listrik', 'experience_years' => 3],
            ],
        ])
            ->assertOk()
            ->assertJsonCount(2, 'data');

        // Jam selesai <= jam mulai ditolak
        $this->putJson('/api/v1/mitra/availability', [
            'slots' => [
                ['day_of_week' => 1, 'start_time' => '17:00', 'end_time' => '09:00'],
            ],
        ])->assertStatus(422);

        // Jadwal valid tersimpan
        $this->putJson('/api/v1/mitra/availability', [
            'slots' => [
                ['day_of_week' => 1, 'start_time' => '08:00', 'end_time' => '17:00'],
                ['day_of_week' => 2, 'start_time' => '08:00', 'end_time' => '17:00'],
            ],
        ])
            ->assertOk()
            ->assertJsonCount(2, 'data');

        // Update & upsert lokasi PostGIS
        $this->postJson('/api/v1/mitra/location', [
            'lat' => -5.1477,
            'lng' => 119.4327,
            'accuracy_m' => 15.5,
        ])->assertOk();

        $this->postJson('/api/v1/mitra/location', [
            'lat' => -5.1350,
            'lng' => 119.4400,
            'accuracy_m' => 8.0,
        ])->assertOk();

        $this->assertSame(1, DB::table('technician_locations')->count());

        // Setelah admin memverifikasi, teknisi bisa online
        TechnicianProfile::query()->where('user_id', $techUser->id)->update([
            'verification_status' => 'verified',
            'verified_at' => now(),
        ]);

        $this->patchJson('/api/v1/mitra/profile', ['is_online' => true])
            ->assertOk()
            ->assertJsonPath('data.is_online', true);

        $this->getJson('/api/v1/mitra/profile')
            ->assertOk()
            ->assertJsonPath('data.location.latitude', -5.135)
            ->assertJsonPath('data.location.longitude', 119.44)
            ->assertJsonCount(2, 'data.skills')
            ->assertJsonCount(2, 'data.availabilities');
    }

    public function test_dispatch_creates_offers_hides_exact_address_and_respects_sos_filter(): void
    {
        $this->seed(MakassarServiceCatalogSeeder::class);
        $sosService = Service::query()->where('slug', 'sos-korsleting-listrik')->firstOrFail();

        $customerId = $this->createUser('cust');
        $booking = $this->createPendingBooking($customerId, $sosService, -5.1477, 119.4327, true);

        $sosTech = $this->createVerifiedTechnician(true, -5.1377, 119.4327, $sosService->id);
        $this->createVerifiedTechnician(false, -5.1450, 119.4327, $sosService->id);

        $offers = app(BookingDispatchService::class)->dispatchOffers($booking);
        $this->assertCount(1, $offers);
        $this->assertSame(BookingStatus::Offering, $booking->refresh()->status);

        Sanctum::actingAs(User::findOrFail($sosTech->user_id), ['mitra:access']);

        $response = $this->getJson('/api/v1/mitra/offers')
            ->assertOk()
            ->assertJsonCount(1, 'data')
            ->assertJsonPath('data.0.booking.area.district', 'Tamalanrea');

        $bookingPayload = $response->json('data.0.booking');
        $this->assertArrayNotHasKey('customer', $bookingPayload);
        $this->assertArrayNotHasKey('address', $bookingPayload);
        $this->assertArrayNotHasKey('street_address', $bookingPayload['area']);
    }

    public function test_accept_offer_is_exclusive_updates_booking_fee_and_cancels_competing_offers(): void
    {
        $this->seed(MakassarServiceCatalogSeeder::class);
        $acService = Service::query()->where('slug', 'servis-ac')->firstOrFail();

        $customerId = $this->createUser('cust');
        $booking = $this->createPendingBooking($customerId, $acService, -5.1477, 119.4327, false);

        $techA = $this->createVerifiedTechnician(true, -5.1377, 119.4327, $acService->id); // ~1.1 km -> Rp 20.000
        $techB = $this->createVerifiedTechnician(true, -5.1477, 119.4777, $acService->id); // ~5.0 km -> lebih mahal

        $offers = app(BookingDispatchService::class)->dispatchOffers($booking, maxOffers: 5);
        $this->assertCount(2, $offers);

        $offerA = $offers->firstWhere('technician_profile_id', $techA->id);
        $offerB = $offers->firstWhere('technician_profile_id', $techB->id);

        // Tech A tidak boleh menerima offer milik Tech B
        Sanctum::actingAs(User::findOrFail($techA->user_id), ['mitra:access']);
        $this->postJson("/api/v1/mitra/offers/{$offerB->public_id}/accept")->assertForbidden();

        // Tech A menerima offer miliknya
        $this->postJson("/api/v1/mitra/offers/{$offerA->public_id}/accept")
            ->assertOk()
            ->assertJsonPath('data.status', 'accepted')
            ->assertJsonPath('data.visit_fee', $offerA->offered_visit_fee)
            ->assertJsonPath('data.address.street_address', 'Jl. Perintis Kemerdekaan No. 10, Tamalanrea');

        $booking->refresh();
        $this->assertSame(BookingStatus::Accepted, $booking->status);
        $this->assertSame($techA->id, $booking->technician_profile_id);
        $this->assertSame('cancelled', $offerB->refresh()->status);

        // Tech B gagal menerima offer yang sudah dibatalkan otomatis
        Sanctum::actingAs(User::findOrFail($techB->user_id), ['mitra:access']);
        $this->postJson("/api/v1/mitra/offers/{$offerB->public_id}/accept")->assertStatus(422);
    }

    public function test_expired_and_rejected_offers_are_handled_correctly(): void
    {
        $this->seed(MakassarServiceCatalogSeeder::class);
        $acService = Service::query()->where('slug', 'servis-ac')->firstOrFail();

        $customerId = $this->createUser('cust');
        $booking = $this->createPendingBooking($customerId, $acService, -5.1477, 119.4327, false);

        $techA = $this->createVerifiedTechnician(true, -5.1377, 119.4327, $acService->id);
        $techB = $this->createVerifiedTechnician(true, -5.1420, 119.4327, $acService->id);

        $offers = app(BookingDispatchService::class)->dispatchOffers($booking);
        $offerA = $offers->firstWhere('technician_profile_id', $techA->id);
        $offerB = $offers->firstWhere('technician_profile_id', $techB->id);

        // Tandai offer A kedaluwarsa
        BookingOffer::query()->whereKey($offerA->id)->update(['expires_at' => now()->subMinute()]);

        Sanctum::actingAs(User::findOrFail($techA->user_id), ['mitra:access']);
        $this->postJson("/api/v1/mitra/offers/{$offerA->public_id}/accept")->assertStatus(422);
        $this->assertSame('expired', $offerA->refresh()->status);

        // Tech B menolak offer
        Sanctum::actingAs(User::findOrFail($techB->user_id), ['mitra:access']);
        $this->postJson("/api/v1/mitra/offers/{$offerB->public_id}/reject", [
            'reason' => 'Sedang menangani pekerjaan lain.',
        ])
            ->assertOk()
            ->assertJsonPath('data.status', 'rejected');
    }

    public function test_technician_progresses_booking_lifecycle_and_enforces_isolation(): void
    {
        $this->seed(MakassarServiceCatalogSeeder::class);
        $acService = Service::query()->where('slug', 'servis-ac')->firstOrFail();

        $customerId = $this->createUser('cust');
        $booking = $this->createPendingBooking($customerId, $acService, -5.1477, 119.4327, false);

        $techA = $this->createVerifiedTechnician(true, -5.1377, 119.4327, $acService->id);
        $techB = $this->createVerifiedTechnician(true, -5.1420, 119.4327, $acService->id);

        $offers = app(BookingDispatchService::class)->dispatchOffers($booking);
        $offerA = $offers->firstWhere('technician_profile_id', $techA->id);

        Sanctum::actingAs(User::findOrFail($techA->user_id), ['mitra:access']);
        $this->postJson("/api/v1/mitra/offers/{$offerA->public_id}/accept")->assertOk();

        // Tidak boleh lompat langsung accepted -> completed
        $this->postJson("/api/v1/mitra/bookings/{$booking->public_id}/status", [
            'status' => 'completed',
        ])->assertStatus(422);

        // Tech B tidak boleh melihat atau mengubah booking Tech A
        Sanctum::actingAs(User::findOrFail($techB->user_id), ['mitra:access']);
        $this->getJson("/api/v1/mitra/bookings/{$booking->public_id}")->assertForbidden();
        $this->postJson("/api/v1/mitra/bookings/{$booking->public_id}/status", [
            'status' => 'en_route',
        ])->assertForbidden();

        // Tech A menjalankan siklus lengkap sampai completed
        Sanctum::actingAs(User::findOrFail($techA->user_id), ['mitra:access']);
        foreach (['en_route', 'arrived', 'in_progress'] as $nextStatus) {
            $this->postJson("/api/v1/mitra/bookings/{$booking->public_id}/status", [
                'status' => $nextStatus,
            ])
                ->assertOk()
                ->assertJsonPath('data.status', $nextStatus);
        }

        $this->postJson("/api/v1/mitra/bookings/{$booking->public_id}/status", [
            'status' => 'completed',
            'final_fee' => 110000,
            'note' => 'Cuci AC selesai dan dingin normal.',
        ])
            ->assertOk()
            ->assertJsonPath('data.status', 'completed')
            ->assertJsonPath('data.final_fee', 110000)
            ->assertJsonPath('data.service_location.latitude', -5.1477);

        $this->assertSame(1, $techA->refresh()->completed_jobs_count);
    }

    private function createUser(string $prefix): int
    {
        $suffix = Str::lower(Str::random(8));

        return DB::table('users')->insertGetId([
            'public_id' => (string) Str::uuid(),
            'name' => ucfirst($prefix).' '.$suffix,
            'email' => "{$prefix}-{$suffix}@example.test",
            'phone' => '62815'.str_pad((string) random_int(0, 99999999), 8, '0', STR_PAD_LEFT),
            'password' => Hash::make('password123'),
            'status' => 'active',
            'created_at' => now(),
            'updated_at' => now(),
        ]);
    }

    private function createPendingBooking(
        int $customerId,
        Service $service,
        float $lat,
        float $lng,
        bool $isEmergency,
    ): Booking {
        $homeId = DB::table('homes')->insertGetId([
            'public_id' => (string) Str::uuid(),
            'name' => 'Rumah Tamalanrea',
            'region_code' => 'ID-SN-MKS',
            'timezone' => 'Asia/Makassar',
            'created_by' => $customerId,
            'created_at' => now(),
            'updated_at' => now(),
        ]);

        $addressId = DB::table('home_addresses')->insertGetId([
            'public_id' => (string) Str::uuid(),
            'home_id' => $homeId,
            'label' => 'Utama',
            'street_address' => 'Jl. Perintis Kemerdekaan No. 10, Tamalanrea',
            'province' => 'Sulawesi Selatan',
            'city' => 'Makassar',
            'district' => 'Tamalanrea',
            'is_primary' => true,
            'location' => DB::raw("ST_SetSRID(ST_MakePoint({$lng}, {$lat}), 4326)::geography"),
            'created_at' => now(),
            'updated_at' => now(),
        ]);

        $bookingId = DB::table('bookings')->insertGetId([
            'public_id' => (string) Str::uuid(),
            'booking_code' => 'SRK-'.Str::upper(Str::random(8)),
            'home_id' => $homeId,
            'home_address_id' => $addressId,
            'customer_id' => $customerId,
            'service_id' => $service->id,
            'is_emergency' => $isEmergency,
            'status' => BookingStatus::Pending->value,
            'problem_description' => 'Butuh penanganan segera.',
            'safety_disclaimer_accepted_at' => $isEmergency ? now() : null,
            'base_service_fee' => (int) ($service->activeMakassarPricing?->base_price ?? 75000),
            'visit_fee' => 20000,
            'total_estimated_fee' => (int) ($service->activeMakassarPricing?->base_price ?? 75000) + 20000,
            'service_location' => DB::raw("ST_SetSRID(ST_MakePoint({$lng}, {$lat}), 4326)::geography"),
            'created_at' => now(),
            'updated_at' => now(),
        ]);

        return Booking::findOrFail($bookingId);
    }

    private function createVerifiedTechnician(
        bool $acceptsSos,
        float $lat,
        float $lng,
        int $serviceId,
    ): TechnicianProfile {
        $userId = $this->createUser('tech');
        $profileId = DB::table('technician_profiles')->insertGetId([
            'public_id' => (string) Str::uuid(),
            'user_id' => $userId,
            'verification_status' => 'verified',
            'verified_at' => now(),
            'is_online' => true,
            'accepts_sos' => $acceptsSos,
            'service_radius_m' => 15000,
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

        return TechnicianProfile::findOrFail($profileId);
    }
}