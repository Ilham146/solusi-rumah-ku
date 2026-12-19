<?php

namespace App\Http\Controllers\Api\V1;

use App\Http\Controllers\Controller;
use App\Models\Booking;
use App\Models\BookingPhoto;
use App\Models\TechnicianProfile;
use App\Modules\Bookings\Enums\BookingStatus;
use App\Modules\Ai\Services\AiTrainingConsentService;
use App\Modules\Media\Services\PrivateMediaService;
use Illuminate\Support\Facades\DB;
use Illuminate\Http\JsonResponse;
use Illuminate\Http\Request;
use Illuminate\Validation\Rule;
use Symfony\Component\HttpFoundation\StreamedResponse;
use Throwable;

class MitraBookingPhotoController extends Controller
{
    public function __construct(
        private readonly PrivateMediaService $mediaService,
        private readonly AiTrainingConsentService $consentService,
    ) {}

    public function index(Request $request, Booking $booking): JsonResponse
    {
        $this->authorizeAssignedTechnician($request, $booking);

        $photos = $booking->photos()
            ->with(['uploader:id,name', 'aiTrainingConsents'])
            ->orderBy('id')
            ->get()
            ->map(fn (BookingPhoto $photo): array => $this->mediaService->transformBookingPhoto($photo, $booking, 'mitra/bookings'))
            ->values();

        return response()->json(['data' => $photos]);
    }

    public function store(Request $request, Booking $booking): JsonResponse
    {
        $this->authorizeAssignedTechnician($request, $booking);

        $allowedStatuses = [
            BookingStatus::Accepted,
            BookingStatus::EnRoute,
            BookingStatus::Arrived,
            BookingStatus::InProgress,
            BookingStatus::Completed,
        ];

        if (! in_array($booking->status, $allowedStatuses, true)) {
            return response()->json([
                'message' => 'Foto tidak dapat ditambahkan pada status pesanan saat ini.',
            ], 422);
        }

        $maxCount = (int) config('media.booking_photo_max_count', 12);
        if ($booking->photos()->count() >= $maxCount) {
            return response()->json([
                'message' => "Maksimal {$maxCount} foto per pesanan.",
            ], 422);
        }

        $maxKb = (int) config('media.booking_photo_max_kb', 8192);
        $validated = $request->validate([
            'photo' => [
                'required',
                'file',
                "max:{$maxKb}",
                'mimes:jpg,jpeg,png,webp',
                'mimetypes:image/jpeg,image/png,image/webp',
            ],
            'photo_type' => ['required', 'string', Rule::in(['before', 'progress', 'after'])],
            'caption' => ['nullable', 'string', 'max:200'],
        ]);

        $rawConsent = $request->input('ai_training_consent');
        $grantConsent = false;
        if ($rawConsent !== null && $rawConsent !== '') {
            $parsedConsent = filter_var($rawConsent, FILTER_VALIDATE_BOOL, FILTER_NULL_ON_FAILURE);
            if ($parsedConsent === null) {
                return response()->json([
                    'message' => 'Nilai izin pelatihan AI tidak valid.',
                    'errors' => ['ai_training_consent' => ['Gunakan nilai true/false atau 1/0.']],
                ], 422);
            }
            $grantConsent = $parsedConsent;
        }

        $stored = $this->mediaService->storeUploadedFile(
            file: $request->file('photo'),
            directoryPrefix: 'booking-photos',
            ownerPublicId: (string) $booking->public_id,
            allowedMimeMap: PrivateMediaService::IMAGE_MIME_MAP,
            fieldName: 'photo',
        );

        try {
            $photo = DB::transaction(function () use ($booking, $request, $validated, $stored, $grantConsent): BookingPhoto {
                $created = BookingPhoto::create([
                    'booking_id' => $booking->id,
                    'uploaded_by' => $request->user()->id,
                    'photo_type' => $validated['photo_type'],
                    'object_key' => $stored['object_key'],
                    'mime_type' => $stored['mime_type'],
                    'file_size_bytes' => $stored['file_size_bytes'],
                    'caption' => $validated['caption'] ?? null,
                ]);

                if ($grantConsent) {
                    $this->consentService->recordForBookingPhoto(
                        photo: $created,
                        user: $request->user(),
                        actorRole: 'technician',
                        isGranted: true,
                        ipAddress: $request->ip(),
                    );
                }

                return $created;
            });
        } catch (Throwable $e) {
            $this->mediaService->deleteQuietly($stored['object_key']);
            throw $e;
        }

        $photo->load(['uploader:id,name', 'aiTrainingConsents']);

        return response()->json([
            'data' => $this->mediaService->transformBookingPhoto($photo, $booking, 'mitra/bookings'),
        ], 201);
    }

    public function content(Request $request, Booking $booking, BookingPhoto $photo): StreamedResponse
    {
        $this->authorizeAssignedTechnician($request, $booking);
        abort_if((int) $photo->booking_id !== (int) $booking->id, 404, 'Foto tidak ditemukan.');

        return $this->mediaService->streamStoredFile(
            objectKey: $photo->object_key,
            downloadBaseName: (string) $photo->public_id,
            knownMimeType: $photo->mime_type,
            sensitiveDocument: false,
        );
    }

    public function destroy(Request $request, Booking $booking, BookingPhoto $photo): JsonResponse
    {
        $this->authorizeAssignedTechnician($request, $booking);
        abort_if((int) $photo->booking_id !== (int) $booking->id, 404, 'Foto tidak ditemukan.');
        abort_if((int) $photo->uploaded_by !== (int) $request->user()->id, 403, 'Anda hanya dapat menghapus foto yang Anda unggah.');

        if ($booking->status->isTerminal()) {
            return response()->json([
                'message' => 'Foto tidak dapat dihapus pada pesanan yang sudah berakhir.',
            ], 422);
        }

        $objectKey = $photo->object_key;
        $photo->delete();
        $this->mediaService->deleteQuietly($objectKey);

        return response()->json([
            'message' => 'Foto berhasil dihapus.',
        ]);
    }

    private function authorizeAssignedTechnician(Request $request, Booking $booking): TechnicianProfile
    {
        $profile = TechnicianProfile::query()
            ->where('user_id', $request->user()->id)
            ->first();

        abort_if($profile === null, 404, 'Profil mitra belum terdaftar.');
        abort_if((int) $booking->technician_profile_id !== (int) $profile->id, 403, 'Anda tidak ditugaskan pada pesanan ini.');

        return $profile;
    }
}