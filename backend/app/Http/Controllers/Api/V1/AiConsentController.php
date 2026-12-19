<?php

namespace App\Http\Controllers\Api\V1;

use App\Http\Controllers\Controller;
use App\Models\AiTrainingConsent;
use App\Models\Booking;
use App\Models\BookingPhoto;
use App\Models\TechnicianProfile;
use App\Modules\Ai\Services\AiTrainingConsentService;
use App\Modules\Media\Services\PrivateMediaService;
use Illuminate\Http\JsonResponse;
use Illuminate\Http\Request;
use Illuminate\Validation\Rule;

class AiConsentController extends Controller
{
    public function __construct(
        private readonly AiTrainingConsentService $consentService,
        private readonly PrivateMediaService $mediaService,
    ) {}

    public function index(Request $request): JsonResponse
    {
        $perPage = max(1, min(50, (int) $request->query('per_page', 20)));
        $paginator = AiTrainingConsent::query()
            ->where('user_id', $request->user()->id)
            ->orderByDesc('updated_at')
            ->orderByDesc('id')
            ->paginate($perPage);

        $photoIds = $paginator->getCollection()
            ->where('source_type', AiTrainingConsent::SOURCE_BOOKING_PHOTO)
            ->pluck('source_id')
            ->unique()
            ->values();

        $photos = $photoIds->isEmpty()
            ? collect()
            : BookingPhoto::query()
                ->with('booking:id,public_id')
                ->whereIn('id', $photoIds)
                ->get(['id', 'public_id', 'booking_id', 'photo_type'])
                ->keyBy('id');

        $items = $paginator->getCollection()->map(function (AiTrainingConsent $consent) use ($photos): array {
            $photo = $consent->source_type === AiTrainingConsent::SOURCE_BOOKING_PHOTO
                ? $photos->get($consent->source_id)
                : null;

            return [
                'public_id' => $consent->public_id,
                'actor_role' => $consent->actor_role,
                'source_type' => $consent->source_type,
                'source_public_id' => $photo?->public_id,
                'booking_public_id' => $photo?->booking?->public_id,
                'photo_type' => $photo?->photo_type,
                'consent_version' => $consent->consent_version,
                'is_granted' => (bool) $consent->is_granted,
                'granted_at' => $consent->granted_at?->toIso8601String(),
                'revoked_at' => $consent->revoked_at?->toIso8601String(),
                'updated_at' => $consent->updated_at?->toIso8601String(),
            ];
        })->values();

        return response()->json([
            'data' => $items,
            'meta' => [
                'current_page' => $paginator->currentPage(),
                'last_page' => $paginator->lastPage(),
                'per_page' => $paginator->perPage(),
                'total' => $paginator->total(),
            ],
        ]);
    }

    public function updateCustomerPhotoConsent(Request $request, Booking $booking, BookingPhoto $photo): JsonResponse
    {
        abort_if((int) $booking->customer_id !== (int) $request->user()->id, 403, 'Anda tidak memiliki akses ke pesanan ini.');
        abort_if((int) $photo->booking_id !== (int) $booking->id, 404, 'Foto tidak ditemukan.');
        abort_if((int) $photo->uploaded_by !== (int) $request->user()->id, 403, 'Anda hanya dapat mengatur izin AI untuk foto yang Anda unggah.');

        $validated = $request->validate([
            'is_granted' => ['required', 'boolean'],
            'consent_version' => ['sometimes', 'string', Rule::in([AiTrainingConsent::CURRENT_VERSION])],
        ]);

        $this->consentService->recordForBookingPhoto(
            photo: $photo,
            user: $request->user(),
            actorRole: 'customer',
            isGranted: (bool) $validated['is_granted'],
            ipAddress: $request->ip(),
            version: (string) ($validated['consent_version'] ?? AiTrainingConsent::CURRENT_VERSION),
        );

        $photo->load(['uploader:id,name', 'aiTrainingConsents']);

        return response()->json([
            'data' => $this->mediaService->transformBookingPhoto($photo, $booking, 'bookings'),
        ]);
    }

    public function updateMitraPhotoConsent(Request $request, Booking $booking, BookingPhoto $photo): JsonResponse
    {
        $profile = TechnicianProfile::query()
            ->where('user_id', $request->user()->id)
            ->first();

        abort_if($profile === null, 404, 'Profil mitra belum terdaftar.');
        abort_if((int) $booking->technician_profile_id !== (int) $profile->id, 403, 'Anda tidak ditugaskan pada pesanan ini.');
        abort_if((int) $photo->booking_id !== (int) $booking->id, 404, 'Foto tidak ditemukan.');
        abort_if((int) $photo->uploaded_by !== (int) $request->user()->id, 403, 'Anda hanya dapat mengatur izin AI untuk foto yang Anda unggah.');

        $validated = $request->validate([
            'is_granted' => ['required', 'boolean'],
            'consent_version' => ['sometimes', 'string', Rule::in([AiTrainingConsent::CURRENT_VERSION])],
        ]);

        $this->consentService->recordForBookingPhoto(
            photo: $photo,
            user: $request->user(),
            actorRole: 'technician',
            isGranted: (bool) $validated['is_granted'],
            ipAddress: $request->ip(),
            version: (string) ($validated['consent_version'] ?? AiTrainingConsent::CURRENT_VERSION),
        );

        $photo->load(['uploader:id,name', 'aiTrainingConsents']);

        return response()->json([
            'data' => $this->mediaService->transformBookingPhoto($photo, $booking, 'mitra/bookings'),
        ]);
    }
}