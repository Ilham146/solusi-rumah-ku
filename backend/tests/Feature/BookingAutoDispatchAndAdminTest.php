<?php

namespace Tests\Feature;

use App\Filament\Resources\Bookings\BookingResource;
use App\Filament\Resources\Bookings\Pages\EditBooking;
use App\Filament\Resources\Bookings\Pages\ListBookings;
use App\Filament\Resources\Bookings\RelationManagers\OffersRelationManager;
use App\Filament\Resources\Bookings\RelationManagers\StatusHistoriesRelationManager;
use App\Filament\Resources\TechnicianProfiles\Pages\ListTechnicianProfiles;
use App\Filament\Resources\TechnicianProfiles\TechnicianProfileResource;
use App\Jobs\DispatchBookingOffersJob;
use App\Models\Admin;
use App\Models\Booking;
use App\Models\BookingOffer;
use App\Models\Service;
use App\Models\TechnicianProfile;
use App\Modules\Bookings\Enums\BookingActorType;
use App\Modules\Bookings\Enums\BookingStatus;
use App\Modules\Bookings\Services\BookingDispatchService;
use App\Modules\Bookings\Services\BookingStateMachine;
use Database\Seeders\MakassarServiceCatalogSeeder;
use Filament\Actions\Testing\TestAction;
use Filament\Facades\Filament;
use Illuminate\Foundation\Testing\RefreshDatabase;
use Illuminate\Support\Facades\DB;
use Illuminate\Support\Facades\Queue;
use Illuminate\Support\Str;
use Livewire\Livewire;
use Tests\TestCase;

class BookingAutoDispatchAndAdminTest extends TestCase
{
    use RefreshDatabase;

    public function test_dispatch_job_creates_offers_and_skips_assigned_or_terminal_bookings(): void
    {
        $this->seed(MakassarServiceCatalogSeeder::class);

        $customerId = $this->createUser('cust');
        $service = Service::query()->where('is_emergency', false)->where('is_active', true)->firstOrFail();
        $tech = $this->createTechnician(true, true, -5.1480, 119.4330, $service->id);
        $booking = $this->createBooking($customerId, $service, -5.1477, 119.4327, false);

        DispatchBookingOffersJob::dispatchSync($booking->id, 5, 5);

        $booking->refresh();
        $this->assertSame(BookingStatus::Offering, $booking->status);
        $this->assertDatabaseHas('booking_offers', [
            'booking_id' => $booking->id,
            'technician_profile_id' => $tech->id,
            'status' => 'sent',
        ]);

        // Cancel lalu jalankan ulang job: harus no-op dan offer ikut tertutup.
        app(BookingStateMachine::class)->transition(
            booking: $booking,
            toStatus: BookingStatus::Cancelled,
            actorType: BookingActorType::Admin,
            actorId: null,
            note: 'Tes pembatalan',
        );

        (new DispatchBookingOffersJob($booking->id))->handle(app(BookingDispatchService::class));

        $this->assertSame(BookingStatus::Cancelled, $booking->refresh()->status);
        $this->assertSame(1, BookingOffer::query()->where('booking_id', $booking->id)->count());
        $this->assertDatabaseHas('booking_offers', [
            'booking_id' => $booking->id,
            'technician_profile_id' => $tech->id,
            'status' => 'cancelled',
        ]);
    }

    public function test_state_machine_closes_open_offers_on_cancel_and_expire(): void
    {
        $this->seed(MakassarServiceCatalogSeeder::class);

        $customerId = $this->createUser('cust');
        $service = Service::query()->where('is_emergency', false)->where('is_active', true)->firstOrFail();
        $tech = $this->createTechnician(true, true, -5.1480, 119.4330, $service->id);

        $cancelledBooking = $this->createBooking($customerId, $service, -5.1477, 119.4327, false);
        $expiredBooking = $this->createBooking($customerId, $service, -5.1477, 119.4327, false);

        $dispatch = app(BookingDispatchService::class);
        $stateMachine = app(BookingStateMachine::class);

        $offerCancel = $dispatch->dispatchOffers($cancelledBooking)->firstOrFail();
        $stateMachine->transition(
            booking: $cancelledBooking,
            toStatus: BookingStatus::Cancelled,
            actorType: BookingActorType::Customer,
            actorId: $customerId,
            note: 'Ubah rencana',
        );

        $offerCancel->refresh();
        $this->assertSame('cancelled', $offerCancel->status);
        $this->assertNotNull($offerCancel->responded_at);
        $this->assertSame('Ubah rencana', $offerCancel->rejection_reason);

        $offerExpire = $dispatch->dispatchOffers($expiredBooking)->firstOrFail();
        $stateMachine->transition(
            booking: $expiredBooking,
            toStatus: BookingStatus::Expired,
            actorType: BookingActorType::System,
            note: 'Tidak ada respons',
        );

        $offerExpire->refresh();
        $this->assertSame('expired', $offerExpire->status);
        $this->assertNotNull($offerExpire->responded_at);
        $this->assertSame('Tidak ada respons', $offerExpire->rejection_reason);
        $this->assertSame($tech->id, $offerExpire->technician_profile_id);
    }

    public function test_process_dispatch_command_expires_stale_items_and_routes_redispatch_queues(): void
    {
        $this->seed(MakassarServiceCatalogSeeder::class);

        $customerId = $this->createUser('cust');
        $regularService = Service::query()->where('is_emergency', false)->where('is_active', true)->firstOrFail();
        $sosService = Service::query()->where('is_emergency', true)->where('is_active', true)->firstOrFail();
        $tech = $this->createTechnician(true, true, -5.1480, 119.4330, $regularService->id);

        $oldSos = $this->createBooking($customerId, $sosService, -5.1477, 119.4327, true);
        DB::table('bookings')->where('id', $oldSos->id)->update(['created_at' => now()->subMinutes(16)]);

        $oldRegular = $this->createBooking($customerId, $regularService, -5.1477, 119.4327, false);
        DB::table('bookings')->where('id', $oldRegular->id)->update(['created_at' => now()->subMinutes(31)]);

        $scheduledExpired = $this->createBooking($customerId, $regularService, -5.1477, 119.4327, false);
        DB::table('bookings')->where('id', $scheduledExpired->id)->update(['scheduled_at' => now()->subMinute()]);

        $activeSos = $this->createBooking($customerId, $sosService, -5.1477, 119.4327, true);
        $activeRegular = $this->createBooking($customerId, $regularService, -5.1477, 119.4327, false);
        $withLiveOffer = $this->createBooking($customerId, $regularService, -5.1477, 119.4327, false);

        // Offer kadaluwarsa pada oldRegular harus berubah menjadi expired.
        $staleOffer = BookingOffer::create([
            'booking_id' => $oldRegular->id,
            'technician_profile_id' => $tech->id,
            'status' => 'sent',
            'distance_meters' => 100,
            'offered_visit_fee' => 20000,
            'expires_at' => now()->subMinute(),
        ]);

        // Offer masih aktif pada withLiveOffer harus membuat booking dilewati.
        BookingOffer::create([
            'booking_id' => $withLiveOffer->id,
            'technician_profile_id' => $tech->id,
            'status' => 'sent',
            'distance_meters' => 100,
            'offered_visit_fee' => 20000,
            'expires_at' => now()->addMinutes(5),
        ]);

        Queue::fake();

        $this->artisan('bookings:process-dispatch --sos-ttl=15 --regular-ttl=30')
            ->assertSuccessful();

        $this->assertSame('expired', $staleOffer->refresh()->status);
        $this->assertSame(BookingStatus::Expired, $oldSos->refresh()->status);
        $this->assertSame(BookingStatus::Expired, $oldRegular->refresh()->status);
        $this->assertSame(BookingStatus::Expired, $scheduledExpired->refresh()->status);
        $this->assertSame(BookingStatus::Pending, $activeSos->refresh()->status);
        $this->assertSame(BookingStatus::Pending, $activeRegular->refresh()->status);

        Queue::assertPushedOn('high', DispatchBookingOffersJob::class, fn (DispatchBookingOffersJob $job): bool => $job->bookingId === $activeSos->id);
        Queue::assertPushedOn('default', DispatchBookingOffersJob::class, fn (DispatchBookingOffersJob $job): bool => $job->bookingId === $activeRegular->id);
        Queue::assertNotPushed(DispatchBookingOffersJob::class, fn (DispatchBookingOffersJob $job): bool => $job->bookingId === $withLiveOffer->id);
    }

    public function test_process_dispatch_no_redispatch_flag_skips_queueing(): void
    {
        $this->seed(MakassarServiceCatalogSeeder::class);

        $customerId = $this->createUser('cust');
        $service = Service::query()->where('is_emergency', false)->where('is_active', true)->firstOrFail();
        $this->createBooking($customerId, $service, -5.1477, 119.4327, false);

        Queue::fake();

        $this->artisan('bookings:process-dispatch --no-redispatch')
            ->assertSuccessful();

        Queue::assertNothingPushed();
    }

    public function test_admin_panel_pages_and_relation_managers_render(): void
    {
        $this->seed(MakassarServiceCatalogSeeder::class);

        $admin = $this->createAdmin();
        $customerId = $this->createUser('cust');
        $service = Service::query()->where('is_emergency', false)->where('is_active', true)->firstOrFail();
        $this->createTechnician(true, true, -5.1480, 119.4330, $service->id);
        $booking = $this->createBooking($customerId, $service, -5.1477, 119.4327, false);

        $offers = app(BookingDispatchService::class)->dispatchOffers($booking);
        $booking->refresh()->load('statusHistories');

        Filament::setCurrentPanel(Filament::getPanel('admin'));

        $this->get(BookingResource::getUrl('index'))->assertRedirect();

        $this->actingAs($admin, 'admin');

        $this->get(BookingResource::getUrl('index'))->assertOk();
        $this->get(BookingResource::getUrl('edit', ['record' => $booking]))->assertOk();
        $this->get(TechnicianProfileResource::getUrl('index'))->assertOk();

        Livewire::test(ListBookings::class)
            ->assertSuccessful()
            ->assertCanSeeTableRecords([$booking]);

        Livewire::test(EditBooking::class, ['record' => $booking->getRouteKey()])
            ->assertSuccessful();

        Livewire::test(OffersRelationManager::class, [
            'ownerRecord' => $booking,
            'pageClass' => EditBooking::class,
        ])
            ->assertSuccessful()
            ->assertCanSeeTableRecords($offers);

        Livewire::test(StatusHistoriesRelationManager::class, [
            'ownerRecord' => $booking,
            'pageClass' => EditBooking::class,
        ])
            ->assertSuccessful()
            ->assertCanSeeTableRecords($booking->statusHistories);
    }

    public function test_admin_filament_actions_manage_booking_and_technician_verification(): void
    {
        $this->seed(MakassarServiceCatalogSeeder::class);

        $admin = $this->createAdmin();
        $customerId = $this->createUser('cust');
        $service = Service::query()->where('is_emergency', false)->where('is_active', true)->firstOrFail();
        $techA = $this->createTechnician(true, true, -5.1480, 119.4330, $service->id);
        $techB = $this->createTechnician(true, true, -5.1500, 119.4350, $service->id);
        $pendingTech = $this->createTechnician(false, false, -5.1510, 119.4360, $service->id, 'pending');
        $booking = $this->createBooking($customerId, $service, -5.1477, 119.4327, false);

        Filament::setCurrentPanel(Filament::getPanel('admin'));
        $this->actingAs($admin, 'admin');

        // 1. Verifikasi & tangguhkan teknisi
        Livewire::test(ListTechnicianProfiles::class)
            ->callAction(TestAction::make('approve')->table($pendingTech))
            ->assertHasNoActionErrors();

        $pendingTech->refresh();
        $this->assertSame('verified', $pendingTech->verification_status);
        $this->assertSame($admin->id, $pendingTech->verified_by);
        $this->assertNotNull($pendingTech->verified_at);

        Livewire::test(ListTechnicianProfiles::class)
            ->callAction(TestAction::make('suspend')->table($pendingTech), data: [
                'verification_notes' => 'Pelanggaran SOP sementara.',
            ])
            ->assertHasNoActionErrors();

        $pendingTech->refresh();
        $this->assertSame('suspended', $pendingTech->verification_status);
        $this->assertFalse($pendingTech->is_online);

        // 2. Dispatch -> tugaskan manual -> batalkan booking
        Livewire::test(ListBookings::class)
            ->callAction(TestAction::make('dispatch_offers')->table($booking))
            ->assertHasNoActionErrors();

        $this->assertSame(BookingStatus::Offering, $booking->refresh()->status);
        $this->assertDatabaseHas('booking_offers', [
            'booking_id' => $booking->id,
            'technician_profile_id' => $techA->id,
            'status' => 'sent',
        ]);

        Livewire::test(ListBookings::class)
            ->callAction(TestAction::make('assign_technician')->table($booking), data: [
                'technician_profile_id' => $techB->id,
                'note' => 'Penugasan manual admin.',
            ])
            ->assertHasNoActionErrors();

        $booking->refresh();
        $this->assertSame(BookingStatus::Accepted, $booking->status);
        $this->assertSame($techB->id, $booking->technician_profile_id);
        $this->assertDatabaseHas('booking_offers', [
            'booking_id' => $booking->id,
            'technician_profile_id' => $techA->id,
            'status' => 'cancelled',
        ]);

        Livewire::test(ListBookings::class)
            ->callAction(TestAction::make('cancel')->table($booking), data: [
                'reason' => 'Dibatalkan oleh tim operasional.',
            ])
            ->assertHasNoActionErrors();

        $booking->refresh();
        $this->assertSame(BookingStatus::Cancelled, $booking->status);
        $this->assertSame('Dibatalkan oleh tim operasional.', $booking->cancellation_reason);
    }

    private function createAdmin(): Admin
    {
        return Admin::create([
            'name' => 'Ops Admin',
            'email' => 'ops-'.Str::lower(Str::random(6)).'@example.test',
            'password' => 'password123',
            'is_active' => true,
            'app_authentication_secret' => 'JBSWY3DPEHPK3PXP',
            'app_authentication_recovery_codes' => ['RECOVERY-1'],
        ]);
    }

    private function createUser(string $prefix): int
    {
        $suffix = Str::lower(Str::random(8));

        return DB::table('users')->insertGetId([
            'public_id' => (string) Str::uuid(),
            'name' => ucfirst($prefix).' '.$suffix,
            'email' => "{$prefix}-{$suffix}@example.test",
            'phone' => '62815'.str_pad((string) random_int(0, 99999999), 8, '0', STR_PAD_LEFT),
            'password' => bcrypt('password123'),
            'status' => 'active',
            'created_at' => now(),
            'updated_at' => now(),
        ]);
    }

    private function createBooking(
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

        $baseFee = (int) ($service->activeMakassarPricing?->base_price ?? 75000);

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
            'base_service_fee' => $baseFee,
            'visit_fee' => 20000,
            'total_estimated_fee' => $baseFee + 20000,
            'service_location' => DB::raw("ST_SetSRID(ST_MakePoint({$lng}, {$lat}), 4326)::geography"),
            'created_at' => now(),
            'updated_at' => now(),
        ]);

        return Booking::findOrFail($bookingId);
    }

    private function createTechnician(
        bool $isOnline,
        bool $acceptsSos,
        float $lat,
        float $lng,
        int $serviceId,
        string $verificationStatus = 'verified',
    ): TechnicianProfile {
        $userId = $this->createUser('tech');
        $profileId = DB::table('technician_profiles')->insertGetId([
            'public_id' => (string) Str::uuid(),
            'user_id' => $userId,
            'verification_status' => $verificationStatus,
            'verified_at' => $verificationStatus === 'verified' ? now() : null,
            'is_online' => $isOnline,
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