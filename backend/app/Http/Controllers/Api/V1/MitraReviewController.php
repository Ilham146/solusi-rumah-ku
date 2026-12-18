<?php

namespace App\Http\Controllers\Api\V1;

use App\Http\Controllers\Controller;
use App\Models\BookingReview;
use App\Models\TechnicianProfile;
use App\Modules\Reviews\Services\BookingReviewService;
use Illuminate\Http\JsonResponse;
use Illuminate\Http\Request;

class MitraReviewController extends Controller
{
    public function __construct(
        private readonly BookingReviewService $reviewService,
    ) {}

    public function index(Request $request): JsonResponse
    {
        $profile = TechnicianProfile::query()
            ->where('user_id', $request->user()->id)
            ->first();

        abort_if($profile === null, 404, 'Profil mitra belum terdaftar.');

        $paginator = BookingReview::query()
            ->where('technician_profile_id', $profile->id)
            ->where('is_visible', true)
            ->with(['customer:id,name', 'booking:id,booking_code,service_id', 'booking.service:id,name'])
            ->orderByDesc('id')
            ->paginate(20);

        return response()->json([
            'data' => collect($paginator->items())
                ->map(fn (BookingReview $r): array => $this->reviewService->transformReview($r))
                ->values(),
            'summary' => [
                'rating_avg' => (float) ($profile->rating_avg ?? 0),
                'reviews_count' => $paginator->total(),
            ],
            'meta' => [
                'current_page' => $paginator->currentPage(),
                'last_page' => $paginator->lastPage(),
                'per_page' => $paginator->perPage(),
                'total' => $paginator->total(),
            ],
        ]);
    }
}