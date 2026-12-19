<?php

namespace Tests\Feature;

use App\Modules\Bookings\Enums\BookingStatus;
use App\Filament\Resources\TechnicianPayoutRequests\Pages\ListTechnicianPayoutRequests;
use App\Filament\Resources\TechnicianProfiles\Pages\EditTechnicianProfile;
use App\Filament\Resources\TechnicianProfiles\RelationManagers\LedgerEntriesRelationManager;
use App\Models\Admin;
use App\Models\Booking;
use App\Models\BookingInvoice;
use App\Models\BookingPayment;
use App\Models\Service;
use App\Models\TechnicianLedgerEntry;
use App\Models\TechnicianPayoutRequest;
use App\Models\TechnicianProfile;
use App\Models\User;
use App\Modules\Payments\Services\TechnicianLedgerService;
use Database\Seeders\MakassarServiceCatalogSeeder;
use Filament\Facades\Filament;
use Illuminate\Foundation\Testing\RefreshDatabase;
use Illuminate\Support\Facades\DB;
use Illuminate\Support\Facades\Hash;
use Illuminate\Support\Facades\Http;
use Illuminate\Support\Str;
use Illuminate\Validation\ValidationException;
use Laravel\Sanctum\Sanctum;
use Livewire\Livewire;
use LogicException;
use Tests\TestCase;

class CommissionLedgerAndPayoutTest extends TestCase
{
    use RefreshDatabase;

    private int $userSeq = 1;

    protected function setUp(): void
    {
        parent::setUp();

        config([
            'payments.gateway_driver' => 'midtrans',
            'payments.midtrans.server_key' => 'SB-Mid-server-TESTKEY',
            'payments.midtrans.signature_secret_key' => '',
            'payments.midtrans.signature_secret_key_previous' => '',
            'payments.midtrans.snap_url' => 'https://app.sandbox.midtrans.com/snap/v1/transactions',
            'payments.commission.rate_bps' => 1500,
            'payments.commission.base' => 'invoice_total',
            'payments.payout.min_amount' => 50000,
        ]);
    }

    public function test_commission_calculation_supports_invoice_total_and_service_only(): void
    {
        $service = app(TechnicianLedgerService::class);

        $invoice = new BookingInvoice();
        $invoice->forceFill(['base_service_fee' => 75000, 'visit_fee' => 20000, 'total_amount' => 95000]);

        $payment = new BookingPayment();
        $payment->forceFill(['amount' => 95000]);

        config(['payments.commission.base' => 'invoice_total', 'payments.commission.rate_bps' => 1500]);
        $totalCalc = $service->calculateCommission($invoice, $payment);
        $this->assertSame(14250, $totalCalc['commission_amount']);
        $this->assertSame(80750, $totalCalc['net_amount']);
        $this->assertSame(95000, $totalCalc['base_amount']);

        config(['payments.commission.base' => 'service_only', 'payments.commission.rate_bps' => 1500]);
        $serviceOnlyCalc = $service->calculateCommission($invoice, $payment);
        $this->assertSame(11250, $serviceOnlyCalc['commission_amount']);
        $this->assertSame(83750, $serviceOnlyCalc['net_amount']);
        $this->assertSame(75000, $serviceOnlyCalc['base_amount']);
    }

    public function test_gateway_cash_refund_idempotency_and_append_only_ledger(): void
    {
        $this->seed(MakassarServiceCatalogSeeder::class);

        $catalogService = Service::query()->where('slug', 'servis-ac')->firstOrFail();
        $customer = User::findOrFail($this->createUser('cust'));
        $tech = $this->createTechnician($catalogService->id);
        $techUser = User::findOrFail($tech->user_id);

        $gatewayBooking = $this->createBooking($customer->id, $catalogService, $tech->id, BookingStatus::Completed, 95000);
        $cashBooking = $this->createBooking($customer->id, $catalogService, $tech->id, BookingStatus::Completed, 100000);
        $refundBooking = $this->createBooking($customer->id, $catalogService, $tech->id, BookingStatus::Completed, 80000);

        Http::fake([
            'https://app.sandbox.midtrans.com/snap/v1/transactions' => Http::sequence()
                ->push(['token' => 'snap-tok-1', 'redirect_url' => 'https://app.sandbox.midtrans.com/snap/v2/vtweb/snap-tok-1'], 201)
                ->push(['token' => 'snap-tok-2', 'redirect_url' => 'https://app.sandbox.midtrans.com/snap/v2/vtweb/snap-tok-2'], 201),
        ]);

        // 1. Pembayaran gateway Rp95.000 -> kredit bersih +Rp80.750 (komisi Rp14.250)
        Sanctum::actingAs($customer, ['customer:access']);
        $orderId1 = (string) $this->postJson("/api/v1/bookings/{$gatewayBooking->public_id}/payments", [
            'method' => 'gateway',
        ])
            ->assertCreated()
            ->json('data.external_order_id');

        $this->postJson('/api/v1/webhooks/payments/midtrans', [
            'order_id' => $orderId1,
            'status_code' => '200',
            'gross_amount' => '95000.00',
            'transaction_status' => 'settlement',
            'signature_key' => hash('sha512', $orderId1.'200'.'95000.00'.'SB-Mid-server-TESTKEY'),
        ])->assertOk();

        // Pemanggilan ulang recordPaymentSettled tetap idempoten
        $payment1 = BookingPayment::query()->where('external_order_id', $orderId1)->firstOrFail();
        $firstEntry = app(TechnicianLedgerService::class)->recordPaymentSettled($payment1, 'webhook', null);
        $this->assertNotNull($firstEntry);
        $this->assertSame(1, TechnicianLedgerEntry::query()->where('booking_payment_id', $payment1->id)->count());

        // 2. Pembayaran tunai Rp100.000 -> debit komisi -Rp15.000
        Sanctum::actingAs($customer, ['customer:access']);
        $cashPaymentId = (string) $this->postJson("/api/v1/bookings/{$cashBooking->public_id}/payments", [
            'method' => 'cash',
        ])
            ->assertCreated()
            ->json('data.public_id');

        Sanctum::actingAs($techUser, ['mitra:access']);
        $this->postJson("/api/v1/mitra/bookings/{$cashBooking->public_id}/payments/{$cashPaymentId}/confirm-cash")
            ->assertOk()
            ->assertJsonPath('data.status', 'paid');

        // Cek ringkasan wallet sebelum refund
        $this->getJson('/api/v1/mitra/wallet')
            ->assertOk()
            ->assertJsonPath('data.summary.available_balance', 65750)
            ->assertJsonPath('data.summary.total_earned_net', 80750)
            ->assertJsonPath('data.summary.total_commission_charged', 29250)
            ->assertJsonPath('data.summary.total_cash_commission_due', 15000)
            ->assertJsonPath('data.summary.total_refund_reversals', 0)
            ->assertJsonPath('data.summary.can_request_payout', true)
            ->assertJsonCount(2, 'data.entries');

        // 3. Pembayaran gateway Rp80.000 settled (+Rp68.000) lalu di-refund (-Rp68.000)
        Sanctum::actingAs($customer, ['customer:access']);
        $orderId3 = (string) $this->postJson("/api/v1/bookings/{$refundBooking->public_id}/payments", [
            'method' => 'gateway',
        ])
            ->assertCreated()
            ->json('data.external_order_id');

        $this->postJson('/api/v1/webhooks/payments/midtrans', [
            'order_id' => $orderId3,
            'status_code' => '200',
            'gross_amount' => '80000.00',
            'transaction_status' => 'settlement',
            'signature_key' => hash('sha512', $orderId3.'200'.'80000.00'.'SB-Mid-server-TESTKEY'),
        ])->assertOk();

        $refundPayload = [
            'order_id' => $orderId3,
            'status_code' => '200',
            'gross_amount' => '80000.00',
            'transaction_status' => 'refund',
            'signature_key' => hash('sha512', $orderId3.'200'.'80000.00'.'SB-Mid-server-TESTKEY'),
        ];
        $this->postJson('/api/v1/webhooks/payments/midtrans', $refundPayload)->assertOk();
        // Webhook refund ganda tidak boleh membuat reversal kedua
        $this->postJson('/api/v1/webhooks/payments/midtrans', $refundPayload)->assertOk();

        Sanctum::actingAs($techUser, ['mitra:access']);
        $this->getJson('/api/v1/mitra/wallet')
            ->assertOk()
            ->assertJsonPath('data.summary.available_balance', 65750)
            ->assertJsonPath('data.summary.total_earned_net', 80750)
            ->assertJsonPath('data.summary.total_commission_charged', 29250)
            ->assertJsonPath('data.summary.total_refund_reversals', -68000)
            ->assertJsonCount(4, 'data.entries');

        // 4. Ledger bersifat append-only (tidak boleh update/delete via Eloquent)
        try {
            $firstEntry->update(['description' => 'Diubah']);
            $this->fail('Update entri ledger seharusnya melempar LogicException.');
        } catch (LogicException) {
            $this->assertTrue(true);
        }

        try {
            $firstEntry->delete();
            $this->fail('Delete entri ledger seharusnya melempar LogicException.');
        } catch (LogicException) {
            $this->assertTrue(true);
        }
    }

    public function test_payout_request_lifecycle_authorization_and_filament_rendering(): void
    {
        $this->seed(MakassarServiceCatalogSeeder::class);

        $catalogService = Service::query()->where('slug', 'servis-ac')->firstOrFail();
        $customer = User::findOrFail($this->createUser('cust'));
        $tech = $this->createTechnician($catalogService->id, 'verified');
        $otherTech = $this->createTechnician($catalogService->id, 'verified');
        $unverifiedTech = $this->createTechnician($catalogService->id, 'pending');

        $techUser = User::findOrFail($tech->user_id);
        $otherTechUser = User::findOrFail($otherTech->user_id);
        $unverifiedUser = User::findOrFail($unverifiedTech->user_id);

        // Customer ditolak di endpoint mitra
        Sanctum::actingAs($customer, ['customer:access']);
        $this->getJson('/api/v1/mitra/wallet')->assertForbidden();
        $this->getJson('/api/v1/mitra/payouts')->assertForbidden();

        // Mitra belum terverifikasi tidak bisa mengajukan payout
        Sanctum::actingAs($unverifiedUser, ['mitra:access']);
        $this->postJson('/api/v1/mitra/payouts', [
            'amount' => 50000,
            'bank_name' => 'BCA',
            'account_number' => '1234567890',
            'account_holder_name' => 'Belum Verified',
        ])->assertUnprocessable();

        // Isi saldo Rp80.750 via pembayaran gateway Rp95.000
        $booking = $this->createBooking($customer->id, $catalogService, $tech->id, BookingStatus::Completed, 95000);
        Http::fake([
            'https://app.sandbox.midtrans.com/snap/v1/transactions' => Http::response([
                'token' => 'snap-payout-1',
                'redirect_url' => 'https://app.sandbox.midtrans.com/snap/v2/vtweb/snap-payout-1',
            ], 201),
        ]);

        Sanctum::actingAs($customer, ['customer:access']);
        $orderId = (string) $this->postJson("/api/v1/bookings/{$booking->public_id}/payments", [
            'method' => 'gateway',
        ])->assertCreated()->json('data.external_order_id');

        $this->postJson('/api/v1/webhooks/payments/midtrans', [
            'order_id' => $orderId,
            'status_code' => '200',
            'gross_amount' => '95000.00',
            'transaction_status' => 'settlement',
            'signature_key' => hash('sha512', $orderId.'200'.'95000.00'.'SB-Mid-server-TESTKEY'),
        ])->assertOk();

        $payload = [
            'bank_name' => 'BCA',
            'account_number' => '8800123456',
            'account_holder_name' => 'Teknisi Makassar',
        ];

        // Di bawah minimum Rp50.000 -> 422
        Sanctum::actingAs($techUser, ['mitra:access']);
        $this->postJson('/api/v1/mitra/payouts', $payload + ['amount' => 40000])->assertUnprocessable();

        // Melebihi saldo Rp80.750 -> 422
        $this->postJson('/api/v1/mitra/payouts', $payload + ['amount' => 90000])->assertUnprocessable();

        // Ajukan payout C (Rp50.000) -> saldo tersisa Rp30.750
        $payoutCId = (string) $this->postJson('/api/v1/mitra/payouts', $payload + ['amount' => 50000])
            ->assertCreated()
            ->assertJsonPath('data.status', 'pending')
            ->assertJsonPath('wallet.available_balance', 30750)
            ->assertJsonPath('wallet.pending_payout_amount', 50000)
            ->json('data.public_id');

        // Mitra lain tidak bisa membatalkan payout milik orang lain -> 404
        Sanctum::actingAs($otherTechUser, ['mitra:access']);
        $this->postJson("/api/v1/mitra/payouts/{$payoutCId}/cancel")->assertNotFound();

        // Pemilik membatalkan payout C -> saldo kembali Rp80.750
        Sanctum::actingAs($techUser, ['mitra:access']);
        $this->postJson("/api/v1/mitra/payouts/{$payoutCId}/cancel", ['reason' => 'Salah rekening'])
            ->assertOk()
            ->assertJsonPath('data.status', 'cancelled')
            ->assertJsonPath('wallet.available_balance', 80750)
            ->assertJsonPath('wallet.pending_payout_amount', 0);

        // Tidak bisa dibatalkan ulang -> 422
        $this->postJson("/api/v1/mitra/payouts/{$payoutCId}/cancel")->assertUnprocessable();

        $admin = Admin::create([
            'name' => 'Finance Admin',
            'email' => 'fin-admin-'.Str::lower(Str::random(6)).'@example.test',
            'password' => 'password123',
            'is_active' => true,
            'app_authentication_secret' => 'JBSWY3DPEHPK3PXP',
            'app_authentication_recovery_codes' => ['RECOVERY-1'],
        ]);

        $ledgerService = app(TechnicianLedgerService::class);

        // Ajukan payout D -> ditolak admin -> saldo kembali Rp80.750
        $payoutDId = (string) $this->postJson('/api/v1/mitra/payouts', $payload + ['amount' => 50000])
            ->assertCreated()
            ->assertJsonPath('wallet.available_balance', 30750)
            ->json('data.public_id');

        $payoutD = TechnicianPayoutRequest::query()->where('public_id', $payoutDId)->firstOrFail();
        $ledgerService->rejectPayoutRequest($payoutD, $admin->id, 'Nama rekening tidak sesuai KTP');
        $this->assertSame(80750, $ledgerService->getAvailableBalance($tech));

        // Ajukan payout E -> disetujui admin -> gagal dibatalkan mitra -> ditandai dibayar
        $payoutEId = (string) $this->postJson('/api/v1/mitra/payouts', $payload + ['amount' => 50000])
            ->assertCreated()
            ->assertJsonPath('wallet.available_balance', 30750)
            ->json('data.public_id');

        $payoutE = TechnicianPayoutRequest::query()->where('public_id', $payoutEId)->firstOrFail();
        $ledgerService->approvePayoutRequest($payoutE, $admin->id, 'Terverifikasi');

        $this->postJson("/api/v1/mitra/payouts/{$payoutEId}/cancel")->assertUnprocessable();

        $ledgerService->markPayoutPaid($payoutE->refresh(), $admin->id, 'TRF-BCA-20261219-01', 'Transfer sukses');
        $this->getJson('/api/v1/mitra/wallet')
            ->assertOk()
            ->assertJsonPath('data.summary.available_balance', 30750)
            ->assertJsonPath('data.summary.pending_payout_amount', 0)
            ->assertJsonPath('data.summary.total_paid_out', 50000);

        $this->getJson('/api/v1/mitra/payouts')
            ->assertOk()
            ->assertJsonCount(3, 'data');

        // Payout yang sudah paid tidak boleh ditolak lagi
        try {
            $ledgerService->rejectPayoutRequest($payoutE->refresh(), $admin->id, 'Tidak valid');
            $this->fail('Menolak payout berstatus paid seharusnya melempar ValidationException.');
        } catch (ValidationException) {
            $this->assertTrue(true);
        }

        // Render Filament v5: ListTechnicianPayoutRequests & LedgerEntriesRelationManager
        Filament::setCurrentPanel(Filament::getPanel('admin'));
        $this->actingAs($admin, 'admin');

        Livewire::test(ListTechnicianPayoutRequests::class)
            ->assertSuccessful()
            ->assertCanSeeTableRecords(TechnicianPayoutRequest::query()->where('technician_profile_id', $tech->id)->get());

        Livewire::test(LedgerEntriesRelationManager::class, [
            'ownerRecord' => $tech,
            'pageClass' => EditTechnicianProfile::class,
        ])
            ->assertSuccessful()
            ->assertCanSeeTableRecords($tech->ledgerEntries);
    }

    private function createUser(string $prefix): int
    {
        $n = $this->userSeq++;

        return DB::table('users')->insertGetId([
            'public_id' => (string) Str::uuid(),
            'name' => Str::headline($prefix)." {$n}",
            'email' => "{$prefix}{$n}@example.test",
            'phone' => '62815'.str_pad((string) (4000000 + $n), 7, '0', STR_PAD_LEFT),
            'password' => Hash::make('password123'),
            'status' => 'active',
            'created_at' => now(),
            'updated_at' => now(),
        ]);
    }

    private function createTechnician(int $serviceId, string $verificationStatus = 'verified'): TechnicianProfile
    {
        $userId = $this->createUser('tech');
        $profileId = DB::table('technician_profiles')->insertGetId([
            'public_id' => (string) Str::uuid(),
            'user_id' => $userId,
            'verification_status' => $verificationStatus,
            'verified_at' => $verificationStatus === 'verified' ? now() : null,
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
            'name' => 'Rumah Panakkukang',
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
            'street_address' => 'Jl. Pengayoman No. 18, Panakkukang',
            'province' => 'Sulawesi Selatan',
            'city' => 'Makassar',
            'district' => 'Panakkukang',
            'is_primary' => true,
            'location' => DB::raw('ST_SetSRID(ST_MakePoint(119.4420, -5.1558), 4326)::geography'),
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
            'problem_description' => 'Pengecekan dan perawatan AC.',
            'base_service_fee' => 75000,
            'visit_fee' => 20000,
            'total_estimated_fee' => 95000,
            'final_fee' => $finalFee,
            'completed_at' => $status === BookingStatus::Completed ? now() : null,
            'service_location' => DB::raw('ST_SetSRID(ST_MakePoint(119.4420, -5.1558), 4326)::geography'),
            'created_at' => now(),
            'updated_at' => now(),
        ]);

        return Booking::findOrFail($bookingId);
    }
}