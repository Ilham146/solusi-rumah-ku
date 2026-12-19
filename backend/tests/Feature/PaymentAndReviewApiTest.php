<?php

namespace Tests\Feature;

use App\Filament\Resources\Bookings\Pages\EditBooking;
use App\Filament\Resources\Bookings\RelationManagers\PaymentsRelationManager;
use App\Filament\Resources\TechnicianProfiles\Pages\EditTechnicianProfile;
use App\Filament\Resources\TechnicianProfiles\RelationManagers\ReviewsRelationManager;
use App\Models\Admin;
use App\Models\Booking;
use App\Models\BookingInvoice;
use App\Models\BookingPayment;
use App\Models\BookingReview;
use App\Models\Service;
use App\Models\TechnicianProfile;
use App\Models\User;
use App\Modules\Bookings\Enums\BookingStatus;
use App\Modules\Reviews\Services\BookingReviewService;
use Database\Seeders\MakassarServiceCatalogSeeder;
use Filament\Facades\Filament;
use Illuminate\Foundation\Testing\RefreshDatabase;
use Illuminate\Support\Facades\DB;
use Illuminate\Support\Facades\Hash;
use Illuminate\Support\Facades\Http;
use Illuminate\Support\Str;
use Laravel\Sanctum\Sanctum;
use Livewire\Livewire;
use Tests\TestCase;

class PaymentAndReviewApiTest extends TestCase
{
    use RefreshDatabase;

    private int $userSeq = 1;

    public function test_completing_booking_issues_invoice_supporting_discounts_and_zero_total(): void
    {
        $this->seed(MakassarServiceCatalogSeeder::class);

        $service = Service::query()->where('slug', 'servis-ac')->firstOrFail();
        $customer = User::findOrFail($this->createUser('cust'));
        $tech = $this->createTechnician($service->id);
        $techUser = User::findOrFail($tech->user_id);

        // Diskon: final_fee < base_service_fee + visit_fee
        $bookingDiscount = $this->createBooking($customer->id, $service, $tech->id, BookingStatus::InProgress);
        Sanctum::actingAs($techUser, ['mitra:access']);
        $this->postJson("/api/v1/mitra/bookings/{$bookingDiscount->public_id}/status", [
            'status' => 'completed',
            'final_fee' => 80000,
        ])
            ->assertOk()
            ->assertJsonPath('data.invoice.base_service_fee', 75000)
            ->assertJsonPath('data.invoice.visit_fee', 20000)
            ->assertJsonPath('data.invoice.adjustment_fee', -15000)
            ->assertJsonPath('data.invoice.total_amount', 80000)
            ->assertJsonPath('data.invoice.status', 'issued');

        // Total 0 (mis. garansi) otomatis berstatus paid
        $bookingFree = $this->createBooking($customer->id, $service, $tech->id, BookingStatus::InProgress);
        $this->postJson("/api/v1/mitra/bookings/{$bookingFree->public_id}/status", [
            'status' => 'completed',
            'final_fee' => 0,
        ])
            ->assertOk()
            ->assertJsonPath('data.invoice.total_amount', 0)
            ->assertJsonPath('data.invoice.status', 'paid');
    }

    public function test_cash_payment_lifecycle_switching_and_isolation(): void
    {
        config(['payments.gateway_driver' => 'mock']);
        $this->seed(MakassarServiceCatalogSeeder::class);

        $service = Service::query()->where('slug', 'servis-ac')->firstOrFail();
        $owner = User::findOrFail($this->createUser('owner'));
        $otherCustomer = User::findOrFail($this->createUser('other'));
        $tech = $this->createTechnician($service->id);
        $techUser = User::findOrFail($tech->user_id);
        $otherTech = $this->createTechnician($service->id);
        $otherTechUser = User::findOrFail($otherTech->user_id);

        $booking = $this->createBooking($owner->id, $service, $tech->id, BookingStatus::Completed, 120000);

        // Customer lain ditolak akses invoice
        Sanctum::actingAs($otherCustomer, ['customer:access']);
        $this->getJson("/api/v1/bookings/{$booking->public_id}/invoice")->assertForbidden();

        // Owner buat pembayaran gateway (mock), lalu ganti ke tunai -> yang lama dibatalkan
        Sanctum::actingAs($owner, ['customer:access']);
        $mockPayId = (string) $this->postJson("/api/v1/bookings/{$booking->public_id}/payments", [
            'method' => 'gateway',
            'payment_channel' => 'qris',
        ])
            ->assertCreated()
            ->assertJsonPath('data.provider', 'mock')
            ->assertJsonPath('data.amount', 120000)
            ->json('data.public_id');

        $cashPayId = (string) $this->postJson("/api/v1/bookings/{$booking->public_id}/payments", [
            'method' => 'cash',
        ])
            ->assertCreated()
            ->assertJsonPath('data.method', 'cash')
            ->assertJsonPath('data.status', 'pending')
            ->json('data.public_id');

        $this->assertSame('cancelled', BookingPayment::query()->where('public_id', $mockPayId)->value('status'));

        // Customer tidak bisa konfirmasi pembayaran tunai sendiri (role mitra wajib)
        $this->postJson("/api/v1/mitra/bookings/{$booking->public_id}/payments/{$cashPayId}/confirm-cash")
            ->assertForbidden();

        // Teknisi lain ditolak
        Sanctum::actingAs($otherTechUser, ['mitra:access']);
        $this->postJson("/api/v1/mitra/bookings/{$booking->public_id}/payments/{$cashPayId}/confirm-cash")
            ->assertForbidden();

        // Teknisi yang ditugaskan mengonfirmasi lunas (idempoten)
        Sanctum::actingAs($techUser, ['mitra:access']);
        $this->postJson("/api/v1/mitra/bookings/{$booking->public_id}/payments/{$cashPayId}/confirm-cash")
            ->assertOk()
            ->assertJsonPath('data.status', 'paid')
            ->assertJsonPath('data.confirmed_by_type', 'technician');

        $this->postJson("/api/v1/mitra/bookings/{$booking->public_id}/payments/{$cashPayId}/confirm-cash")
            ->assertOk()
            ->assertJsonPath('data.status', 'paid');

        $this->assertSame('paid', BookingInvoice::query()->where('booking_id', $booking->id)->value('status'));
    }

    public function test_midtrans_snap_webhook_signature_and_no_downgrade(): void
    {
        config([
            'payments.gateway_driver' => 'midtrans',
            'payments.midtrans.server_key' => 'SB-Mid-server-TESTKEY',
            'payments.midtrans.signature_secret_key' => '',
            'payments.midtrans.signature_secret_key_previous' => '',
            'payments.midtrans.snap_url' => 'https://app.sandbox.midtrans.com/snap/v1/transactions',
        ]);
        $this->seed(MakassarServiceCatalogSeeder::class);

        $service = Service::query()->where('slug', 'servis-ac')->firstOrFail();
        $owner = User::findOrFail($this->createUser('owner'));
        $tech = $this->createTechnician($service->id);
        $booking = $this->createBooking($owner->id, $service, $tech->id, BookingStatus::Completed, 95000);

        Http::fake([
            'https://app.sandbox.midtrans.com/snap/v1/transactions' => Http::response([
                'token' => 'snap-token-123',
                'redirect_url' => 'https://app.sandbox.midtrans.com/snap/v2/vtweb/snap-token-123',
            ], 201),
        ]);

        Sanctum::actingAs($owner, ['customer:access']);
        $orderId = (string) $this->postJson("/api/v1/bookings/{$booking->public_id}/payments", [
            'method' => 'gateway',
            'payment_channel' => 'qris',
        ])
            ->assertCreated()
            ->assertJsonPath('data.provider', 'midtrans')
            ->assertJsonPath('data.snap_token', 'snap-token-123')
            ->json('data.external_order_id');

        // Signature salah -> 403
        $this->postJson('/api/v1/webhooks/payments/midtrans', [
            'order_id' => $orderId,
            'status_code' => '200',
            'gross_amount' => '95000.00',
            'transaction_status' => 'settlement',
            'signature_key' => 'invalid-signature',
        ])->assertForbidden();

        // Nominal tidak cocok (signature valid) -> 422
        $wrongSig = hash('sha512', $orderId.'200'.'1000.00'.'SB-Mid-server-TESTKEY');
        $this->postJson('/api/v1/webhooks/payments/midtrans', [
            'order_id' => $orderId,
            'status_code' => '200',
            'gross_amount' => '1000.00',
            'transaction_status' => 'settlement',
            'signature_key' => $wrongSig,
        ])->assertUnprocessable();

        // Settlement valid -> paid & signature_key tidak tersimpan
        $validSig = hash('sha512', $orderId.'200'.'95000.00'.'SB-Mid-server-TESTKEY');
        $this->postJson('/api/v1/webhooks/payments/midtrans', [
            'order_id' => $orderId,
            'status_code' => '200',
            'gross_amount' => '95000.00',
            'transaction_status' => 'settlement',
            'payment_type' => 'qris',
            'transaction_id' => 'mid-tx-999',
            'signature_key' => $validSig,
        ])
            ->assertOk()
            ->assertJsonPath('status', 'paid');

        $payment = BookingPayment::query()->where('external_order_id', $orderId)->firstOrFail();
        $this->assertSame('paid', $payment->status);
        $this->assertSame('paid', BookingInvoice::query()->where('booking_id', $booking->id)->value('status'));
        $this->assertStringNotContainsString('signature_key', json_encode($payment->metadata));

        // Webhook expire terlambat tidak boleh menurunkan status paid
        $expireSig = hash('sha512', $orderId.'202'.'95000.00'.'SB-Mid-server-TESTKEY');
        $this->postJson('/api/v1/webhooks/payments/midtrans', [
            'order_id' => $orderId,
            'status_code' => '202',
            'gross_amount' => '95000.00',
            'transaction_status' => 'expire',
            'signature_key' => $expireSig,
        ])
            ->assertOk()
            ->assertJsonPath('status', 'paid');
    }

    public function test_review_lifecycle_rating_recalc_moderation_and_filament_managers(): void
    {
        $this->seed(MakassarServiceCatalogSeeder::class);

        $service = Service::query()->where('slug', 'servis-ac')->firstOrFail();
        $customer = User::findOrFail($this->createUser('cust'));
        $otherCustomer = User::findOrFail($this->createUser('other'));
        $tech = $this->createTechnician($service->id);
        $techUser = User::findOrFail($tech->user_id);

        $inProgress = $this->createBooking($customer->id, $service, $tech->id, BookingStatus::InProgress);
        $completed1 = $this->createBooking($customer->id, $service, $tech->id, BookingStatus::Completed, 95000);
        $completed2 = $this->createBooking($customer->id, $service, $tech->id, BookingStatus::Completed, 95000);

        // Booking belum selesai tidak bisa diulas
        Sanctum::actingAs($customer, ['customer:access']);
        $this->postJson("/api/v1/bookings/{$inProgress->public_id}/review", [
            'rating' => 5,
        ])->assertUnprocessable();

        // Customer lain ditolak
        Sanctum::actingAs($otherCustomer, ['customer:access']);
        $this->postJson("/api/v1/bookings/{$completed1->public_id}/review", [
            'rating' => 5,
        ])->assertForbidden();

        // Beri ulasan pertama (rating 5) dan kedua (rating 3) -> rata-rata 4.0
        Sanctum::actingAs($customer, ['customer:access']);
        $this->postJson("/api/v1/bookings/{$completed1->public_id}/review", [
            'rating' => 5,
            'comment' => 'Pengerjaan cepat dan bersih.',
            'tags' => ['tepat_waktu', 'rapi'],
        ])
            ->assertCreated()
            ->assertJsonPath('data.rating', 5);

        // Ulasan ganda ditolak 409
        $this->postJson("/api/v1/bookings/{$completed1->public_id}/review", [
            'rating' => 4,
        ])->assertConflict();

        $review2Id = (string) $this->postJson("/api/v1/bookings/{$completed2->public_id}/review", [
            'rating' => 3,
            'comment' => 'Cukup baik.',
        ])
            ->assertCreated()
            ->json('data.public_id');

        $tech->refresh();
        $this->assertEquals(4.0, $tech->rating_avg);

        // Mitra melihat ulasan dan ringkasan
        Sanctum::actingAs($techUser, ['mitra:access']);
        $this->getJson('/api/v1/mitra/reviews')
            ->assertOk()
            ->assertJsonCount(2, 'data')
            ->assertJsonPath('summary.reviews_count', 2)
            ->assertJsonPath('summary.rating_avg', 4);

        // Admin moderasi menyembunyikan review2 -> rating_avg kembali ke 5.0
        $admin = Admin::create([
            'name' => 'Review Admin',
            'email' => 'rev-admin-'.Str::lower(Str::random(6)).'@example.test',
            'password' => 'password123',
            'is_active' => true,
            'app_authentication_secret' => 'JBSWY3DPEHPK3PXP',
            'app_authentication_recovery_codes' => ['RECOVERY-1'],
        ]);

        $review2 = BookingReview::query()->where('public_id', $review2Id)->firstOrFail();
        app(BookingReviewService::class)->setVisibility($review2, false, $admin->id, 'Duplikat laporan');

        $tech->refresh();
        $this->assertEquals(5.0, $tech->rating_avg);

        // Render kedua Filament v5 RelationManager
        Sanctum::actingAs($customer, ['customer:access']);
        $this->postJson("/api/v1/bookings/{$completed1->public_id}/payments", ['method' => 'cash'])
            ->assertCreated();

        Filament::setCurrentPanel(Filament::getPanel('admin'));
        $this->actingAs($admin, 'admin');

        Livewire::test(PaymentsRelationManager::class, [
            'ownerRecord' => $completed1,
            'pageClass' => EditBooking::class,
        ])
            ->assertSuccessful()
            ->assertCanSeeTableRecords($completed1->payments);

        Livewire::test(ReviewsRelationManager::class, [
            'ownerRecord' => $tech,
            'pageClass' => EditTechnicianProfile::class,
        ])
            ->assertSuccessful()
            ->assertCanSeeTableRecords($tech->reviews);
    }

    private function createUser(string $prefix): int
    {
        $n = $this->userSeq++;

        return DB::table('users')->insertGetId([
            'public_id' => (string) Str::uuid(),
            'name' => Str::headline($prefix)." {$n}",
            'email' => "{$prefix}{$n}@example.test",
            'phone' => '62814'.str_pad((string) (3000000 + $n), 7, '0', STR_PAD_LEFT),
            'password' => Hash::make('password123'),
            'status' => 'active',
            'created_at' => now(),
            'updated_at' => now(),
        ]);
    }

    private function createTechnician(int $serviceId): TechnicianProfile
    {
        $userId = $this->createUser('tech');
        $profileId = DB::table('technician_profiles')->insertGetId([
            'public_id' => (string) Str::uuid(),
            'user_id' => $userId,
            'verification_status' => 'verified',
            'verified_at' => now(),
            'is_online' => true,
            'accepts_sos' => false,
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

        return TechnicianProfile::findOrFail($profileId);
    }

    private function createBooking(
        int $customerId,
        Service $service,
        int $technicianProfileId,
        BookingStatus $status,
        ?int $finalFee = null,
    ): Booking {
        $homeId = DB::table('homes')->insertGetId([
            'public_id' => (string) Str::uuid(),
            'name' => 'Rumah Rappocini',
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
            'street_address' => 'Jl. Sultan Alauddin No. 12, Rappocini',
            'province' => 'Sulawesi Selatan',
            'city' => 'Makassar',
            'district' => 'Rappocini',
            'is_primary' => true,
            'location' => DB::raw('ST_SetSRID(ST_MakePoint(119.4355, -5.1682), 4326)::geography'),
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
            'technician_profile_id' => $technicianProfileId,
            'is_emergency' => false,
            'status' => $status->value,
            'problem_description' => 'Cuci dan cek freon AC kamar.',
            'base_service_fee' => 75000,
            'visit_fee' => 20000,
            'total_estimated_fee' => 95000,
            'final_fee' => $finalFee,
            'completed_at' => $status === BookingStatus::Completed ? now() : null,
            'service_location' => DB::raw('ST_SetSRID(ST_MakePoint(119.4355, -5.1682), 4326)::geography'),
            'created_at' => now(),
            'updated_at' => now(),
        ]);

        return Booking::findOrFail($bookingId);
    }
}