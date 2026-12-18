<?php

namespace Tests\Feature;

use App\Events\BookingOfferCreated;
use App\Events\BookingOfferUpdated;
use App\Events\BookingStatusChanged;
use App\Events\TechnicianLocationUpdated;
use App\Jobs\SendWhatsAppMessageJob;
use App\Models\Booking;
use App\Models\BookingOffer;
use App\Models\Service;
use App\Models\TechnicianProfile;
use App\Models\User;
use App\Modules\Bookings\Enums\BookingActorType;
use App\Modules\Bookings\Enums\BookingStatus;
use App\Modules\Bookings\Services\BookingDispatchService;
use App\Modules\Bookings\Services\BookingStateMachine;
use Database\Seeders\MakassarServiceCatalogSeeder;
use Illuminate\Foundation\Testing\RefreshDatabase;
use Illuminate\Support\Facades\Broadcast;
use Illuminate\Support\Facades\DB;
use Illuminate\Support\Facades\Event;
use Illuminate\Support\Facades\Hash;
use Illuminate\Support\Facades\Http;
use Illuminate\Support\Facades\Queue;
use Illuminate\Support\Str;
use Laravel\Sanctum\Sanctum;
use Tests\TestCase;

class RealtimeAndNotificationTest extends TestCase
{
    use RefreshDatabase;

    private int $userSeq = 1;

    public function test_broadcasting_auth_enforces_sanctum_and_channel_ownership(): void
    {
        $this->seed(MakassarServiceCatalogSeeder::class);
        $this->activateReverbBroadcasterForChannelAuth();

        $service = Service::query()->where('slug', 'servis-ac')->firstOrFail();
        $owner = User::findOrFail($this->createUser('owner'));
        $otherCustomer = User::findOrFail($this->createUser('other'));
        $assignedTech = $this->createVerifiedTechnician(false, -5.1477, 119.4327, $service->id);
        $otherTech = $this->createVerifiedTechnician(false, -5.1480, 119.4330, $service->id);

        $booking = $this->createPendingBooking($owner->id, $service, -5.1477, 119.4327, false);
        $booking->forceFill([
            'status' => BookingStatus::Accepted,
            'technician_profile_id' => $assignedTech->id,
            'accepted_at' => now(),
        ])->save();

        // Belum autentikasi -> 401
        $this->postJson('/api/v1/broadcasting/auth', [
            'socket_id' => '12345.67890',
            'channel_name' => "private-booking.{$booking->public_id}",
        ])->assertUnauthorized();

        // Pemilik booking boleh subscribe booking miliknya, tetapi tidak boleh ke channel tidak valid / mitra
        Sanctum::actingAs($owner, ['customer:access']);
        $this->postJson('/api/v1/broadcasting/auth', [
            'socket_id' => '12345.67890',
            'channel_name' => "private-booking.{$booking->public_id}",
        ])
            ->assertOk()
            ->assertJsonStructure(['auth']);

        $this->postJson('/api/v1/broadcasting/auth', [
            'socket_id' => '12345.67890',
            'channel_name' => 'private-booking.not-a-uuid',
        ])->assertForbidden();

        $this->postJson('/api/v1/broadcasting/auth', [
            'socket_id' => '12345.67890',
            'channel_name' => "private-mitra.{$assignedTech->public_id}",
        ])->assertForbidden();

        // Customer lain ditolak akses booking
        Sanctum::actingAs($otherCustomer, ['customer:access']);
        $this->postJson('/api/v1/broadcasting/auth', [
            'socket_id' => '12345.67890',
            'channel_name' => "private-booking.{$booking->public_id}",
        ])->assertForbidden();

        // Teknisi yang ditugaskan boleh subscribe channel mitra & booking miliknya
        $assignedTechUser = User::findOrFail($assignedTech->user_id);
        Sanctum::actingAs($assignedTechUser, ['mitra:access']);
        $this->postJson('/api/v1/broadcasting/auth', [
            'socket_id' => '12345.67890',
            'channel_name' => "private-mitra.{$assignedTech->public_id}",
        ])
            ->assertOk()
            ->assertJsonStructure(['auth']);

        $this->postJson('/api/v1/broadcasting/auth', [
            'socket_id' => '12345.67890',
            'channel_name' => "private-booking.{$booking->public_id}",
        ])
            ->assertOk()
            ->assertJsonStructure(['auth']);

        $this->postJson('/api/v1/broadcasting/auth', [
            'socket_id' => '12345.67890',
            'channel_name' => 'private-mitra.not-a-uuid',
        ])->assertForbidden();

        // Teknisi lain ditolak
        $otherTechUser = User::findOrFail($otherTech->user_id);
        Sanctum::actingAs($otherTechUser, ['mitra:access']);
        $this->postJson('/api/v1/broadcasting/auth', [
            'socket_id' => '12345.67890',
            'channel_name' => "private-mitra.{$assignedTech->public_id}",
        ])->assertForbidden();

        $this->postJson('/api/v1/broadcasting/auth', [
            'socket_id' => '12345.67890',
            'channel_name' => "private-booking.{$booking->public_id}",
        ])->assertForbidden();
    }

    public function test_dispatch_accept_location_and_completion_broadcast_expected_events(): void
    {
        $this->seed(MakassarServiceCatalogSeeder::class);

        Event::fake([
            BookingOfferCreated::class,
            BookingOfferUpdated::class,
            BookingStatusChanged::class,
            TechnicianLocationUpdated::class,
        ]);
        Queue::fake([SendWhatsAppMessageJob::class]);

        $service = Service::query()->where('slug', 'servis-ac')->firstOrFail();
        $customer = User::findOrFail($this->createUser('cust'));
        $tech1 = $this->createVerifiedTechnician(false, -5.1477, 119.4327, $service->id);
        $tech2 = $this->createVerifiedTechnician(false, -5.1482, 119.4332, $service->id);
        $booking = $this->createPendingBooking($customer->id, $service, -5.1477, 119.4327, false);

        /** @var BookingDispatchService $dispatch */
        $dispatch = app(BookingDispatchService::class);
        $offers = $dispatch->dispatchOffers($booking, maxOffers: 5, offerTtlMinutes: 5);

        $this->assertCount(2, $offers);

        // Offer created disiarkan ke masing-masing teknisi tanpa membocorkan alamat/koordinat/no HP customer
        Event::assertDispatchedTimes(BookingOfferCreated::class, 2);
        Event::assertDispatched(BookingOfferCreated::class, function (BookingOfferCreated $event) use ($tech1, $booking): bool {
            $payload = $event->broadcastWith();

            return $event->broadcastAs() === 'offer.created'
                && $event->broadcastOn()[0]->name === "private-mitra.{$tech1->public_id}"
                && $payload['booking_public_id'] === $booking->public_id
                && ! array_key_exists('street_address', $payload)
                && ! array_key_exists('latitude', $payload)
                && ! array_key_exists('longitude', $payload)
                && ! array_key_exists('phone', $payload)
                && ! array_key_exists('problem_description', $payload);
        });

        Event::assertDispatched(BookingStatusChanged::class, function (BookingStatusChanged $event) use ($booking): bool {
            return $event->broadcastAs() === 'booking.status_changed'
                && $event->broadcastOn()[0]->name === "private-booking.{$booking->public_id}"
                && $event->fromStatus === BookingStatus::Pending->value
                && $event->toStatus === BookingStatus::Offering->value;
        });

        /** @var BookingOffer $offerForTech1 */
        $offerForTech1 = $offers->firstWhere('technician_profile_id', $tech1->id);
        $this->assertNotNull($offerForTech1);

        $acceptResult = $dispatch->acceptOffer($offerForTech1, $tech1);
        $this->assertTrue($acceptResult['ok']);
        $acceptedBooking = $acceptResult['booking'];

        Event::assertDispatched(BookingStatusChanged::class, function (BookingStatusChanged $event) use ($acceptedBooking, $offerForTech1): bool {
            return $event->fromStatus === BookingStatus::Offering->value
                && $event->toStatus === BookingStatus::Accepted->value
                && $event->totalEstimatedFee === ((int) $acceptedBooking->base_service_fee + (int) $offerForTech1->offered_visit_fee);
        });

        Event::assertDispatched(BookingOfferUpdated::class, function (BookingOfferUpdated $event) use ($tech1): bool {
            return $event->broadcastOn()[0]->name === "private-mitra.{$tech1->public_id}"
                && $event->status === 'accepted';
        });

        Event::assertDispatched(BookingOfferUpdated::class, function (BookingOfferUpdated $event) use ($tech2): bool {
            return $event->broadcastOn()[0]->name === "private-mitra.{$tech2->public_id}"
                && $event->status === 'cancelled';
        });

        // Update lokasi teknisi aktif disiarkan ke channel booking
        Sanctum::actingAs(User::findOrFail($tech1->user_id), ['mitra:access']);
        $this->postJson('/api/v1/mitra/location', [
            'lat' => -5.1460,
            'lng' => 119.4310,
            'accuracy_m' => 12.5,
        ])->assertOk();

        Event::assertDispatchedTimes(TechnicianLocationUpdated::class, 1);
        Event::assertDispatched(TechnicianLocationUpdated::class, function (TechnicianLocationUpdated $event) use ($booking, $tech1): bool {
            return $event->broadcastAs() === 'technician.location_updated'
                && $event->broadcastOn()[0]->name === "private-booking.{$booking->public_id}"
                && $event->technicianProfilePublicId === $tech1->public_id
                && abs($event->latitude - (-5.1460)) < 0.0001
                && abs($event->longitude - 119.4310) < 0.0001;
        });

        // Setelah booking selesai, update lokasi tidak lagi menyiarkan event ke booking tersebut
        /** @var BookingStateMachine $sm */
        $sm = app(BookingStateMachine::class);
        $b = $sm->transition($acceptedBooking, BookingStatus::EnRoute, BookingActorType::Technician, $tech1->user_id);
        $b = $sm->transition($b, BookingStatus::Arrived, BookingActorType::Technician, $tech1->user_id);
        $b = $sm->transition($b, BookingStatus::InProgress, BookingActorType::Technician, $tech1->user_id);
        $sm->transition($b, BookingStatus::Completed, BookingActorType::Technician, $tech1->user_id);

        $this->postJson('/api/v1/mitra/location', [
            'lat' => -5.1450,
            'lng' => 119.4300,
        ])->assertOk();

        Event::assertDispatchedTimes(TechnicianLocationUpdated::class, 1);

        // WA notifications default mati di test environment
        Queue::assertNotPushed(SendWhatsAppMessageJob::class);
    }

    public function test_whatsapp_notification_jobs_dispatch_when_enabled_and_call_send_message(): void
    {
        $this->seed(MakassarServiceCatalogSeeder::class);

        config([
            'services.wa_gateway.notifications_enabled' => true,
            'services.wa_gateway.base_url' => 'http://wa-gateway:3001',
            'services.wa_gateway.internal_token' => 'secret-internal-token',
            'services.wa_gateway.timeout_seconds' => 5,
        ]);

        Queue::fake([SendWhatsAppMessageJob::class]);

        $service = Service::query()->where('slug', 'servis-ac')->firstOrFail();
        $customer = User::findOrFail($this->createUser('cust'));
        $tech = $this->createVerifiedTechnician(false, -5.1477, 119.4327, $service->id);
        $techUser = User::findOrFail($tech->user_id);

        $booking = $this->createPendingBooking($customer->id, $service, -5.1477, 119.4327, false);
        $booking->forceFill([
            'status' => BookingStatus::Accepted,
            'technician_profile_id' => $tech->id,
            'accepted_at' => now(),
        ])->save();

        /** @var BookingStateMachine $sm */
        $sm = app(BookingStateMachine::class);
        $booking = $sm->transition($booking, BookingStatus::EnRoute, BookingActorType::Technician, $techUser->id);
        $sm->transition($booking, BookingStatus::Cancelled, BookingActorType::Customer, $customer->id, 'Jadwal berubah');

        Queue::assertPushed(SendWhatsAppMessageJob::class, function (SendWhatsAppMessageJob $job) use ($customer, $booking): bool {
            return $job->phone === $customer->phone
                && $job->context === 'booking_en_route'
                && str_contains($job->message, $booking->booking_code);
        });

        Queue::assertPushed(SendWhatsAppMessageJob::class, function (SendWhatsAppMessageJob $job) use ($techUser, $booking): bool {
            return $job->phone === $techUser->phone
                && $job->context === 'booking_cancelled_technician'
                && str_contains($job->message, $booking->booking_code);
        });

        Http::fake([
            'http://wa-gateway:3001/send-message' => Http::response(['sent' => true], 200),
        ]);

        (new SendWhatsAppMessageJob(
            phone: $customer->phone,
            message: 'Pesanan SRK-TEST01 telah diterima teknisi.',
            context: 'booking_accepted',
        ))->handle();

        Http::assertSent(function ($request) use ($customer): bool {
            return $request->url() === 'http://wa-gateway:3001/send-message'
                && $request->hasHeader('Authorization', 'Bearer secret-internal-token')
                && $request['phone'] === $customer->phone
                && str_contains((string) $request['message'], 'SRK-TEST01');
        });
    }

    private function activateReverbBroadcasterForChannelAuth(): void
    {
        config([
            'broadcasting.default' => 'reverb',
            'broadcasting.connections.reverb.key' => 'test-reverb-key',
            'broadcasting.connections.reverb.secret' => 'test-reverb-secret',
            'broadcasting.connections.reverb.app_id' => '945611',
        ]);
        Broadcast::purge('reverb');
        Broadcast::setDefaultDriver('reverb');
        require base_path('routes/channels.php');
    }

    private function createUser(string $prefix): int
    {
        $n = $this->userSeq++;

        return DB::table('users')->insertGetId([
            'public_id' => (string) Str::uuid(),
            'name' => Str::headline($prefix)." {$n}",
            'email' => "{$prefix}{$n}@example.test",
            'phone' => '62812'.str_pad((string) (1000000 + $n), 7, '0', STR_PAD_LEFT),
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