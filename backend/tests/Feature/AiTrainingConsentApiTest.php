<?php

namespace Tests\Feature;

use App\Models\AiTrainingConsent;
use App\Models\Booking;
use App\Models\BookingPhoto;
use App\Models\Home;
use App\Models\Service;
use App\Models\TechnicianProfile;
use App\Models\User;
use App\Modules\Bookings\Enums\BookingStatus;
use Database\Seeders\MakassarServiceCatalogSeeder;
use Illuminate\Foundation\Testing\RefreshDatabase;
use Illuminate\Http\UploadedFile;
use Illuminate\Support\Facades\DB;
use Illuminate\Support\Facades\Hash;
use Illuminate\Support\Facades\Storage;
use Illuminate\Support\Str;
use Laravel\Sanctum\Sanctum;
use Tests\TestCase;

class AiTrainingConsentApiTest extends TestCase
{
    use RefreshDatabase;

    protected function setUp(): void
    {
        parent::setUp();
        Storage::fake('local');
        Storage::fake((string) config('media.disk', 'local'));
        $this->seed(MakassarServiceCatalogSeeder::class);
    }

    public function test_customer_upload_defaults_off_and_supports_opt_in_revoke_and_cleanup(): void
    {
        [$customer, $technician, $booking] = $this->seedAssignedBooking();
        Sanctum::actingAs($customer, ['customer:access']);

        // Default tanpa consent -> false dan tidak membuat baris.
        $resDefault = $this->post("/api/v1/bookings/{$booking->public_id}/photos", [
            'photo' => UploadedFile::fake()->image('ac1.jpg', 640, 480),
            'photo_type' => 'problem',
        ], ['Accept' => 'application/json'])
            ->assertCreated()
            ->assertJsonPath('data.ai_training_consent_granted', false)
            ->assertJsonPath('data.ai_training_consent_version', null);

        $photoIdDefault = $resDefault->json('data.public_id');
        $this->assertDatabaseCount('ai_training_consents', 0);

        // Nilai tidak valid -> 422.
        $this->post("/api/v1/bookings/{$booking->public_id}/photos", [
            'photo' => UploadedFile::fake()->image('ac_bad.jpg', 640, 480),
            'ai_training_consent' => 'bukan-bool',
        ], ['Accept' => 'application/json'])->assertUnprocessable();

        // Opt-in eksplisit saat upload.
        $resOptIn = $this->post("/api/v1/bookings/{$booking->public_id}/photos", [
            'photo' => UploadedFile::fake()->image('ac2.jpg', 640, 480),
            'photo_type' => 'problem',
            'ai_training_consent' => '1',
        ], ['Accept' => 'application/json'])
            ->assertCreated()
            ->assertJsonPath('data.ai_training_consent_granted', true)
            ->assertJsonPath('data.ai_training_consent_version', AiTrainingConsent::CURRENT_VERSION);

        $photoIdOptIn = $resOptIn->json('data.public_id');
        $photoOptIn = BookingPhoto::where('public_id', $photoIdOptIn)->firstOrFail();

        $consent = AiTrainingConsent::where('source_id', $photoOptIn->id)->firstOrFail();
        $this->assertSame('customer', $consent->actor_role);
        $this->assertNotNull($consent->granted_at);
        $this->assertNull($consent->revoked_at);
        $grantedAt = $consent->granted_at;

        // Booking selesai -> izin tetap bisa dicabut kapan saja, jejak granted_at dipertahankan.
        $booking->update(['status' => BookingStatus::Completed]);

        $this->putJson("/api/v1/bookings/{$booking->public_id}/photos/{$photoIdOptIn}/ai-consent", [
            'is_granted' => false,
        ])
            ->assertOk()
            ->assertJsonPath('data.ai_training_consent_granted', false);

        $consent->refresh();
        $this->assertFalse($consent->is_granted);
        $this->assertEquals($grantedAt, $consent->granted_at);
        $this->assertNotNull($consent->revoked_at);

        // Daftar consent user hanya mengembalikan milik customer.
        $this->getJson('/api/v1/ai/consents')
            ->assertOk()
            ->assertJsonPath('meta.total', 1)
            ->assertJsonPath('data.0.source_public_id', $photoIdOptIn)
            ->assertJsonPath('data.0.booking_public_id', $booking->public_id);

        // Teknisi tidak boleh mengubah consent foto milik customer.
        Sanctum::actingAs($technician, ['mitra:access']);
        $this->putJson("/api/v1/mitra/bookings/{$booking->public_id}/photos/{$photoIdOptIn}/ai-consent", [
            'is_granted' => true,
        ])->assertForbidden();

        // Hapus foto (saat non-terminal) ikut membersihkan consent.
        $booking->update(['status' => BookingStatus::InProgress]);
        Sanctum::actingAs($customer, ['customer:access']);
        $this->deleteJson("/api/v1/bookings/{$booking->public_id}/photos/{$photoIdOptIn}")->assertOk();
        $this->assertDatabaseMissing('ai_training_consents', ['id' => $consent->id]);
        $this->assertDatabaseHas('booking_photos', ['public_id' => $photoIdDefault]);
    }

    public function test_mitra_opt_in_and_customer_isolation(): void
    {
        [$customer, $technician, $booking] = $this->seedAssignedBooking();
        $otherUser = $this->createUser('Other');

        Sanctum::actingAs($technician, ['mitra:access']);
        $res = $this->post("/api/v1/mitra/bookings/{$booking->public_id}/photos", [
            'photo' => UploadedFile::fake()->image('before.png', 640, 480),
            'photo_type' => 'before',
            'ai_training_consent' => 'true',
        ], ['Accept' => 'application/json'])
            ->assertCreated()
            ->assertJsonPath('data.ai_training_consent_granted', true);

        $photoId = $res->json('data.public_id');
        $this->assertDatabaseHas('ai_training_consents', [
            'user_id' => $technician->id,
            'actor_role' => 'technician',
            'is_granted' => true,
        ]);

        // Customer tidak boleh mengubah consent foto milik teknisi.
        Sanctum::actingAs($customer, ['customer:access']);
        $this->putJson("/api/v1/bookings/{$booking->public_id}/photos/{$photoId}/ai-consent", [
            'is_granted' => false,
        ])->assertForbidden();

        // Customer melihat riwayat consent miliknya sendiri (kosong).
        $this->getJson('/api/v1/ai/consents')->assertOk()->assertJsonPath('meta.total', 0);

        // User lain tidak boleh mengakses booking orang lain.
        Sanctum::actingAs($otherUser, ['customer:access']);
        $this->putJson("/api/v1/bookings/{$booking->public_id}/photos/{$photoId}/ai-consent", [
            'is_granted' => false,
        ])->assertForbidden();

        // Mitra mencabut izinnya sendiri.
        Sanctum::actingAs($technician, ['mitra:access']);
        $this->putJson("/api/v1/mitra/bookings/{$booking->public_id}/photos/{$photoId}/ai-consent", [
            'is_granted' => false,
        ])
            ->assertOk()
            ->assertJsonPath('data.ai_training_consent_granted', false);
    }

    /** @return array{0: User, 1: User, 2: Booking} */
    private function seedAssignedBooking(): array
    {
        $customer = $this->createUser('Customer');
        $technician = $this->createUser('Mitra');
        $profile = TechnicianProfile::create([
            'user_id' => $technician->id,
            'business_name' => 'Mitra AI Test',
            'verification_status' => 'verified',
            'is_online' => true,
            'accepts_sos' => true,
            'service_radius_m' => 10000,
        ]);
        $homeId = DB::table('homes')->insertGetId([
            'public_id' => (string) Str::uuid(),
            'name' => 'Rumah Test',
            'region_code' => 'ID-SN-MKS',
            'timezone' => 'Asia/Makassar',
            'created_by' => $customer->id,
            'created_at' => now(),
            'updated_at' => now(),
        ]);
        $addressId = DB::table('home_addresses')->insertGetId([
            'public_id' => (string) Str::uuid(),
            'home_id' => $homeId,
            'label' => 'Utama',
            'street_address' => 'Jl. Pengayoman No. 1, Makassar',
            'location' => DB::raw("ST_SetSRID(ST_MakePoint(119.4327, -5.1477), 4326)::geography"),
            'created_at' => now(),
            'updated_at' => now(),
        ]);
        $service = Service::where('slug', 'servis-ac')->firstOrFail();
        $bookingId = DB::table('bookings')->insertGetId([
            'public_id' => (string) Str::uuid(),
            'booking_code' => 'SRK-'.Str::upper(Str::random(8)),
            'customer_id' => $customer->id,
            'home_id' => $homeId,
            'home_address_id' => $addressId,
            'service_id' => $service->id,
            'technician_profile_id' => $profile->id,
            'status' => BookingStatus::InProgress->value,
            'problem_description' => 'AC bocor test consent',
            'service_location' => DB::raw("ST_SetSRID(ST_MakePoint(119.4327, -5.1477), 4326)::geography"),
            'is_emergency' => false,
            'currency' => 'IDR',
            'created_at' => now(),
            'updated_at' => now(),
        ]);
        $booking = Booking::findOrFail($bookingId);

        return [$customer, $technician, $booking];
    }

    private function createUser(string $name): User
    {
        $id = DB::table('users')->insertGetId([
            'public_id' => (string) Str::uuid(),
            'name' => $name,
            'email' => Str::lower($name).'-'.Str::lower(Str::random(6)).'@example.test',
            'phone' => '62817'.rand(1000000, 9999999),
            'password' => Hash::make('password123'),
            'status' => 'active',
            'created_at' => now(),
            'updated_at' => now(),
        ]);

        return User::findOrFail($id);
    }
}