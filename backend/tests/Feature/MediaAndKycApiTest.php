<?php

namespace Tests\Feature;

use App\Models\Admin;
use App\Models\Booking;
use App\Models\BookingPhoto;
use App\Models\Service;
use App\Models\TechnicianDocument;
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

class MediaAndKycApiTest extends TestCase
{
    use RefreshDatabase;

    private int $userSeq = 1;

    public function test_customer_and_technician_booking_photo_lifecycle_and_isolation(): void
    {
        Storage::fake('local');
        config(['media.disk' => 'local']);
        $this->seed(MakassarServiceCatalogSeeder::class);

        $service = Service::query()->where('slug', 'servis-ac')->firstOrFail();
        $owner = User::findOrFail($this->createUser('owner'));
        $otherCustomer = User::findOrFail($this->createUser('other'));
        $assignedTech = $this->createTechnician('verified', $service->id);
        $assignedTechUser = User::findOrFail($assignedTech->user_id);
        $otherTech = $this->createTechnician('verified', $service->id);
        $otherTechUser = User::findOrFail($otherTech->user_id);

        $booking = $this->createBooking($owner->id, $service, $assignedTech->id, BookingStatus::InProgress);
        $secondBooking = $this->createBooking($owner->id, $service, $assignedTech->id, BookingStatus::InProgress);

        // Customer boleh unggah 'problem', tidak boleh unggah 'after' atau file HTML tersamar
        Sanctum::actingAs($owner, ['customer:access']);
        $this->post("/api/v1/bookings/{$booking->public_id}/photos", [
            'photo' => $this->fakePng('after.png'),
            'photo_type' => 'after',
        ], ['Accept' => 'application/json'])->assertUnprocessable();

        $this->post("/api/v1/bookings/{$booking->public_id}/photos", [
            'photo' => UploadedFile::fake()->createWithContent('bad.png', '<html><script>alert(1)</script></html>'),
            'photo_type' => 'problem',
        ], ['Accept' => 'application/json'])->assertUnprocessable();

        $uploadResp = $this->post("/api/v1/bookings/{$booking->public_id}/photos", [
            'photo' => $this->fakePng('ac-rusak.png'),
            'photo_type' => 'problem',
            'caption' => 'Unit indoor meneteskan air.',
        ], ['Accept' => 'application/json'])
            ->assertCreated()
            ->assertJsonPath('data.photo_type', 'problem')
            ->assertJsonPath('data.uploaded_by_role', 'customer')
            ->assertJsonPath('data.mime_type', 'image/png');

        $problemPhotoId = (string) $uploadResp->json('data.public_id');
        $contentPath = (string) $uploadResp->json('data.content_path');
        $problemPhoto = BookingPhoto::query()->where('public_id', $problemPhotoId)->firstOrFail();

        Storage::disk('local')->assertExists($problemPhoto->object_key);
        $this->assertStringStartsWith("booking-photos/{$booking->public_id}/", $problemPhoto->object_key);

        // Stream konten berhasil dengan header keamanan
        $this->get("/api/v1{$contentPath}")
            ->assertOk()
            ->assertHeader('Content-Type', 'image/png')
            ->assertHeader('X-Content-Type-Options', 'nosniff');

        // Akses lintas booking -> 404
        $this->get("/api/v1/bookings/{$secondBooking->public_id}/photos/{$problemPhotoId}/content")
            ->assertNotFound();

        // Customer lain ditolak
        Sanctum::actingAs($otherCustomer, ['customer:access']);
        $this->getJson("/api/v1/bookings/{$booking->public_id}/photos")->assertForbidden();
        $this->get("/api/v1{$contentPath}")->assertForbidden();
        $this->deleteJson("/api/v1/bookings/{$booking->public_id}/photos/{$problemPhotoId}")->assertForbidden();

        // Teknisi tidak ditugaskan ditolak
        Sanctum::actingAs($otherTechUser, ['mitra:access']);
        $this->getJson("/api/v1/mitra/bookings/{$booking->public_id}/photos")->assertForbidden();
        $this->get("/api/v1/mitra/bookings/{$booking->public_id}/photos/{$problemPhotoId}/content")->assertForbidden();

        // Teknisi yang ditugaskan bisa lihat foto customer, unggah before/after, dan tidak bisa hapus foto customer
        Sanctum::actingAs($assignedTechUser, ['mitra:access']);
        $this->get("/api/v1/mitra/bookings/{$booking->public_id}/photos/{$problemPhotoId}/content")
            ->assertOk()
            ->assertHeader('Content-Type', 'image/png');

        $this->deleteJson("/api/v1/mitra/bookings/{$booking->public_id}/photos/{$problemPhotoId}")
            ->assertForbidden();

        $afterResp = $this->post("/api/v1/mitra/bookings/{$booking->public_id}/photos", [
            'photo' => $this->fakePng('selesai.png'),
            'photo_type' => 'after',
            'caption' => 'Saluran pembuangan sudah dibersihkan.',
        ], ['Accept' => 'application/json'])
            ->assertCreated()
            ->assertJsonPath('data.photo_type', 'after')
            ->assertJsonPath('data.uploaded_by_role', 'technician');

        $afterPhotoId = (string) $afterResp->json('data.public_id');

        // Detail booking Customer & Mitra memuat kedua foto
        Sanctum::actingAs($owner, ['customer:access']);
        $this->getJson("/api/v1/bookings/{$booking->public_id}")
            ->assertOk()
            ->assertJsonCount(2, 'data.photos');

        $this->get("/api/v1/bookings/{$booking->public_id}/photos/{$afterPhotoId}/content")
            ->assertOk();

        // Customer boleh hapus foto miliknya saat status belum terminal
        $this->deleteJson("/api/v1/bookings/{$booking->public_id}/photos/{$problemPhotoId}")
            ->assertOk();
        Storage::disk('local')->assertMissing($problemPhoto->object_key);
        $this->assertDatabaseMissing('booking_photos', ['public_id' => $problemPhotoId]);

        Sanctum::actingAs($assignedTechUser, ['mitra:access']);
        $this->getJson("/api/v1/mitra/bookings/{$booking->public_id}")
            ->assertOk()
            ->assertJsonCount(1, 'data.photos');
    }

    public function test_mitra_kyc_document_upload_isolation_and_delete_rules(): void
    {
        Storage::fake('local');
        config(['media.disk' => 'local']);
        $this->seed(MakassarServiceCatalogSeeder::class);

        $service = Service::query()->where('slug', 'servis-ac')->firstOrFail();
        $customer = User::findOrFail($this->createUser('cust'));
        $pendingTech = $this->createTechnician('pending', $service->id);
        $pendingTechUser = User::findOrFail($pendingTech->user_id);
        $otherTech = $this->createTechnician('verified', $service->id);
        $otherTechUser = User::findOrFail($otherTech->user_id);

        // Customer ditolak
        Sanctum::actingAs($customer, ['customer:access']);
        $this->getJson('/api/v1/mitra/documents')->assertForbidden();

        // Teknisi pending boleh unggah KTP & sertifikat PDF sebelum diverifikasi
        Sanctum::actingAs($pendingTechUser, ['mitra:access']);
        $ktpResp = $this->post('/api/v1/mitra/documents', [
            'document_type' => 'ktp',
            'file' => $this->fakePng('ktp.png'),
        ], ['Accept' => 'application/json'])
            ->assertCreated()
            ->assertJsonPath('data.document_type', 'ktp')
            ->assertJsonPath('data.status', 'pending')
            ->assertJsonPath('data.mime_type', 'image/png');

        $certResp = $this->post('/api/v1/mitra/documents', [
            'document_type' => 'certificate',
            'file' => $this->fakePdf('sertifikat.pdf'),
            'expires_at' => now()->addYear()->toDateString(),
        ], ['Accept' => 'application/json'])
            ->assertCreated()
            ->assertJsonPath('data.document_type', 'certificate')
            ->assertJsonPath('data.mime_type', 'application/pdf');

        $ktpId = (string) $ktpResp->json('data.public_id');
        $certId = (string) $certResp->json('data.public_id');
        $ktpDoc = TechnicianDocument::query()->where('public_id', $ktpId)->firstOrFail();

        Storage::disk('local')->assertExists($ktpDoc->object_key);
        $this->assertStringStartsWith("technician-documents/{$pendingTech->public_id}/", $ktpDoc->object_key);

        // Stream konten dokumen sensitif memakai Cache-Control no-store
        $streamResp = $this->get("/api/v1/mitra/documents/{$certId}/content")
            ->assertOk()
            ->assertHeader('Content-Type', 'application/pdf')
            ->assertHeader('X-Content-Type-Options', 'nosniff');
        $this->assertStringContainsString('no-store', (string) $streamResp->headers->get('Cache-Control'));

        // Mitra lain ditolak akses & hapus
        Sanctum::actingAs($otherTechUser, ['mitra:access']);
        $this->get("/api/v1/mitra/documents/{$ktpId}/content")->assertForbidden();
        $this->deleteJson("/api/v1/mitra/documents/{$ktpId}")->assertForbidden();

        // Pemilik boleh hapus dokumen pending, tidak boleh hapus dokumen approved
        Sanctum::actingAs($pendingTechUser, ['mitra:access']);
        $this->deleteJson("/api/v1/mitra/documents/{$ktpId}")->assertOk();
        Storage::disk('local')->assertMissing($ktpDoc->object_key);

        TechnicianDocument::query()->where('public_id', $certId)->update(['status' => 'approved']);
        $this->deleteJson("/api/v1/mitra/documents/{$certId}")->assertUnprocessable();
    }

    public function test_admin_media_routes_enforce_admin_guard_and_stream_files(): void
    {
        Storage::fake('local');
        config([
            'media.disk' => 'local',
            'media.admin_domain' => 'admin.localhost',
        ]);
        $this->seed(MakassarServiceCatalogSeeder::class);

        $service = Service::query()->where('slug', 'servis-ac')->firstOrFail();
        $owner = User::findOrFail($this->createUser('owner'));
        $tech = $this->createTechnician('pending', $service->id);
        $techUser = User::findOrFail($tech->user_id);
        $booking = $this->createBooking($owner->id, $service, $tech->id, BookingStatus::InProgress);

        Sanctum::actingAs($owner, ['customer:access']);
        $photoId = (string) $this->post("/api/v1/bookings/{$booking->public_id}/photos", [
            'photo' => $this->fakePng('bukti.png'),
            'photo_type' => 'problem',
        ], ['Accept' => 'application/json'])->assertCreated()->json('data.public_id');

        Sanctum::actingAs($techUser, ['mitra:access']);
        $docId = (string) $this->post('/api/v1/mitra/documents', [
            'document_type' => 'certificate',
            'file' => $this->fakePdf('sertifikat-admin.pdf'),
        ], ['Accept' => 'application/json'])->assertCreated()->json('data.public_id');

        $photoUrl = "http://admin.localhost/media/booking-photos/{$photoId}";
        $docUrl = "http://admin.localhost/media/technician-documents/{$docId}";

        // Token Sanctum (mitra/customer) tidak membuka guard admin
        $this->getJson($photoUrl)->assertUnauthorized();
        $this->getJson($docUrl)->assertUnauthorized();

        // Guard admin dapat melakukan streaming file dengan header keamanan
        $admin = Admin::create([
            'name' => 'Media Admin',
            'email' => 'media-admin-'.Str::lower(Str::random(6)).'@example.test',
            'password' => 'password123',
            'is_active' => true,
            'app_authentication_secret' => 'JBSWY3DPEHPK3PXP',
            'app_authentication_recovery_codes' => ['RECOVERY-1'],
        ]);

        $this->actingAs($admin, 'admin');

        $this->get($photoUrl)
            ->assertOk()
            ->assertHeader('Content-Type', 'image/png')
            ->assertHeader('X-Content-Type-Options', 'nosniff');

        $docResp = $this->get($docUrl)
            ->assertOk()
            ->assertHeader('Content-Type', 'application/pdf')
            ->assertHeader('X-Content-Type-Options', 'nosniff');
        $this->assertStringContainsString('no-store', (string) $docResp->headers->get('Cache-Control'));
    }

    private function fakePng(string $filename): UploadedFile
    {
        $bytes = base64_decode('iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR42mNk+M9QDwADhgGAWjR9awAAAABJRU5ErkJggg==', true);

        return UploadedFile::fake()->createWithContent($filename, (string) $bytes);
    }

    private function fakePdf(string $filename): UploadedFile
    {
        return UploadedFile::fake()->createWithContent(
            $filename,
            "%PDF-1.4\n1 0 obj<<>>endobj\ntrailer<<>>\n%%EOF\n",
        );
    }

    private function createUser(string $prefix): int
    {
        $n = $this->userSeq++;

        return DB::table('users')->insertGetId([
            'public_id' => (string) Str::uuid(),
            'name' => Str::headline($prefix)." {$n}",
            'email' => "{$prefix}{$n}@example.test",
            'phone' => '62813'.str_pad((string) (2000000 + $n), 7, '0', STR_PAD_LEFT),
            'password' => Hash::make('password123'),
            'status' => 'active',
            'created_at' => now(),
            'updated_at' => now(),
        ]);
    }

    private function createTechnician(string $verificationStatus, int $serviceId): TechnicianProfile
    {
        $userId = $this->createUser('tech');
        $profileId = DB::table('technician_profiles')->insertGetId([
            'public_id' => (string) Str::uuid(),
            'user_id' => $userId,
            'verification_status' => $verificationStatus,
            'verified_at' => $verificationStatus === 'verified' ? now() : null,
            'is_online' => $verificationStatus === 'verified',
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
            'experience_years' => 2,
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
            'street_address' => 'Jl. Boulevard No. 5, Panakkukang',
            'province' => 'Sulawesi Selatan',
            'city' => 'Makassar',
            'district' => 'Panakkukang',
            'is_primary' => true,
            'location' => DB::raw('ST_SetSRID(ST_MakePoint(119.4425, -5.1542), 4326)::geography'),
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
            'problem_description' => 'AC bocor dan kurang dingin.',
            'base_service_fee' => 75000,
            'visit_fee' => 20000,
            'total_estimated_fee' => 95000,
            'service_location' => DB::raw('ST_SetSRID(ST_MakePoint(119.4425, -5.1542), 4326)::geography'),
            'created_at' => now(),
            'updated_at' => now(),
        ]);

        return Booking::findOrFail($bookingId);
    }
}