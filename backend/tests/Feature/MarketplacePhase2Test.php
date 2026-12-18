<?php

namespace Tests\Feature;

use App\Models\Booking;
use App\Models\Service;
use App\Models\TechnicianProfile;
use App\Modules\Bookings\Enums\BookingActorType;
use App\Modules\Bookings\Enums\BookingStatus;
use App\Modules\Bookings\Exceptions\InvalidBookingTransitionException;
use App\Modules\Bookings\Services\BookingStateMachine;
use App\Modules\Technicians\Services\TechnicianSearchService;
use Database\Seeders\MakassarServiceCatalogSeeder;
use Illuminate\Foundation\Testing\RefreshDatabase;
use Illuminate\Support\Facades\DB;
use Illuminate\Support\Facades\Hash;
use Illuminate\Support\Str;
use Tests\TestCase;

class MarketplacePhase2Test extends TestCase
{
    use RefreshDatabase;

    public function test_makassar_catalog_seeder_is_idempotent_and_seeds_9_regular_and_5_sos_services(): void
    {
        $this->seed(MakassarServiceCatalogSeeder::class);
        $this->seed(MakassarServiceCatalogSeeder::class);

        $this->assertSame(9, Service::query()->where('is_emergency', false)->count());
        $this->assertSame(5, Service::query()->where('is_emergency', true)->count());

        $sosWithoutDisclaimer = Service::query()
            ->where('is_emergency', true)
            ->where(function ($q): void {
                $q->whereNull('safety_disclaimer')
                    ->orWhereRaw("char_length(btrim(safety_disclaimer)) = 0");
            })
            ->count();

        $this->assertSame(0, $sosWithoutDisclaimer);
    }

    public function test_postgis_search_filters_by_verification_online_skill_sos_and_radius(): void
    {
        $this->seed(MakassarServiceCatalogSeeder::class);

        $acService = Service::query()->where('slug', 'servis-ac')->firstOrFail();
        $cleanService = Service::query()->where('slug', 'home-cleaning')->firstOrFail();

        // Titik acuan: Tamalanrea, Makassar (-5.1477, 119.4327)
        $techA = $this->createTechnician('verified', true, true, 10000, -5.1377, 119.4327, $acService->id); // ~1.1 km
        $techB = $this->createTechnician('verified', true, false, 10000, -5.1477, 119.4627, $acService->id); // ~3.3 km
        $this->createTechnician('pending', true, true, 10000, -5.1432, 119.4327, $acService->id); // unverified
        $this->createTechnician('verified', true, true, 1500, -5.1277, 119.4327, $acService->id); // ~2.2 km > radius 1.5 km
        $techE = $this->createTechnician('verified', true, true, 10000, -5.1477, 119.4380, $cleanService->id); // beda skill

        $search = app(TechnicianSearchService::class);

        $regularAc = $search->findNearby(-5.1477, 119.4327, 10000, $acService->id, false);
        $this->assertSame([$techA->id, $techB->id], $regularAc->pluck('id')->all());
        $this->assertLessThan($regularAc[1]->distance_meters, $regularAc[0]->distance_meters);

        $sosAc = $search->findNearby(-5.1477, 119.4327, 10000, $acService->id, true);
        $this->assertSame([$techA->id], $sosAc->pluck('id')->all());

        $cleaning = $search->findNearby(-5.1477, 119.4327, 10000, $cleanService->id, false);
        $this->assertSame([$techE->id], $cleaning->pluck('id')->all());
    }

    public function test_booking_state_machine_enforces_valid_transitions_and_logs_history(): void
    {
        $this->seed(MakassarServiceCatalogSeeder::class);
        $acService = Service::query()->where('slug', 'servis-ac')->firstOrFail();

        $customerId = $this->createUser('customer');
        $tech = $this->createTechnician('verified', true, true, 10000, -5.1377, 119.4327, $acService->id);

        $homeId = DB::table('homes')->insertGetId([
            'public_id' => (string) Str::uuid(),
            'name' => 'Rumah Utama',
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
            'street_address' => 'Jl. Perintis Kemerdekaan, Tamalanrea, Makassar',
            'is_primary' => true,
            'location' => DB::raw('ST_SetSRID(ST_MakePoint(119.4327, -5.1477), 4326)::geography'),
            'created_at' => now(),
            'updated_at' => now(),
        ]);

        $bookingId = DB::table('bookings')->insertGetId([
            'public_id' => (string) Str::uuid(),
            'booking_code' => 'SRK-TEST-0001',
            'home_id' => $homeId,
            'home_address_id' => $addressId,
            'customer_id' => $customerId,
            'service_id' => $acService->id,
            'is_emergency' => false,
            'status' => BookingStatus::Pending->value,
            'problem_description' => 'AC kurang dingin.',
            'base_service_fee' => 75000,
            'visit_fee' => 20000,
            'total_estimated_fee' => 95000,
            'service_location' => DB::raw('ST_SetSRID(ST_MakePoint(119.4327, -5.1477), 4326)::geography'),
            'created_at' => now(),
            'updated_at' => now(),
        ]);

        $booking = Booking::findOrFail($bookingId);
        $machine = app(BookingStateMachine::class);

        // Tidak boleh lompat pending -> completed
        try {
            $machine->transition($booking, BookingStatus::Completed, BookingActorType::Technician, $tech->user_id);
            $this->fail('Transisi pending -> completed seharusnya ditolak.');
        } catch (InvalidBookingTransitionException) {
            $this->assertTrue(true);
        }

        // Tidak boleh accepted tanpa technician_profile_id
        try {
            $machine->transition($booking, BookingStatus::Accepted, BookingActorType::Technician, $tech->user_id);
            $this->fail('Transisi accepted tanpa teknisi seharusnya ditolak.');
        } catch (InvalidBookingTransitionException) {
            $this->assertTrue(true);
        }

        $booking = $machine->transition($booking, BookingStatus::Offering, BookingActorType::System);
        $booking = $machine->transition($booking, BookingStatus::Accepted, BookingActorType::Technician, $tech->user_id, null, $tech->id);
        $booking = $machine->transition($booking, BookingStatus::EnRoute, BookingActorType::Technician, $tech->user_id);
        $booking = $machine->transition($booking, BookingStatus::Arrived, BookingActorType::Technician, $tech->user_id);
        $booking = $machine->transition($booking, BookingStatus::InProgress, BookingActorType::Technician, $tech->user_id);
        $booking = $machine->transition($booking, BookingStatus::Completed, BookingActorType::Technician, $tech->user_id);

        $this->assertSame(BookingStatus::Completed, $booking->status);
        $this->assertNotNull($booking->accepted_at);
        $this->assertNotNull($booking->started_at);
        $this->assertNotNull($booking->completed_at);

        // Tidak boleh cancel setelah completed
        try {
            $machine->transition($booking, BookingStatus::Cancelled, BookingActorType::Customer, $customerId, 'Berubah pikiran');
            $this->fail('Transisi completed -> cancelled seharusnya ditolak.');
        } catch (InvalidBookingTransitionException) {
            $this->assertTrue(true);
        }

        $histories = $booking->statusHistories()->pluck('to_status')->all();
        $this->assertSame([
            'offering',
            'accepted',
            'en_route',
            'arrived',
            'in_progress',
            'completed',
        ], $histories);
    }

    private function createUser(string $prefix): int
    {
        $suffix = Str::lower(Str::random(8));

        return DB::table('users')->insertGetId([
            'public_id' => (string) Str::uuid(),
            'name' => ucfirst($prefix).' '.$suffix,
            'email' => "{$prefix}-{$suffix}@example.test",
            'phone' => '0812'.str_pad((string) random_int(0, 99999999), 8, '0', STR_PAD_LEFT),
            'password' => Hash::make('password123'),
            'status' => 'active',
            'created_at' => now(),
            'updated_at' => now(),
        ]);
    }

    private function createTechnician(
        string $verificationStatus,
        bool $isOnline,
        bool $acceptsSos,
        int $radiusMeters,
        float $lat,
        float $lng,
        int $serviceId,
    ): TechnicianProfile {
        $userId = $this->createUser('tech');

        $profileId = DB::table('technician_profiles')->insertGetId([
            'public_id' => (string) Str::uuid(),
            'user_id' => $userId,
            'verification_status' => $verificationStatus,
            'is_online' => $isOnline,
            'accepts_sos' => $acceptsSos,
            'service_radius_m' => $radiusMeters,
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
