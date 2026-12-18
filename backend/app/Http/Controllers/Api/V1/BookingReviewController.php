<?php

namespace App\Http\Controllers\Api\V1;

use App\Http\Controllers\Controller;
use App\Models\Booking;
use App\Modules\Reviews\Services\BookingReviewService;
use Illuminate\Http\JsonResponse;
use Illuminate\Http\Request;
use Illuminate\Validation\Rule;

class BookingReviewController extends Controller
{
    public function __construct(
        private readonly BookingReviewService $reviewService,
    ) {}

    public function show(Request $request, Booking $booking): JsonResponse
    {
        abort_if((int) $booking->customer_id !== (int) $request->user()->id, 403, 'Anda tidak memiliki akses ke pesanan ini.');

        $review = $booking->review()->with(['customer:id,name', 'booking.service:id,name'])->first();
        if ($review === null) {
            return response()->json(['data' => null]);
        }

        return response()->json([
            'data' => $this->reviewService->transformReview($review),
        ]);
    }

    public function store(Request $request, Booking $booking): JsonResponse
    {
        abort_if((int) $booking->customer_id !== (int) $request->user()->id, 403, 'Anda tidak memiliki akses ke pesanan ini.');

        $validated = $request->validate([
            'rating' => ['required', 'integer', 'min:1', 'max:5'],
            'comment' => ['nullable', 'string', 'max:1000'],
            'tags' => ['nullable', 'array', 'max:6'],
            'tags.*' => ['string', Rule::in(array_keys(BookingReviewService::TAG_LABELS))],
        ]);

        $review = $this->reviewService->submitReview(
            booking: $booking,
            customer: $request->user(),
            rating: (int) $validated['rating'],
            comment: $validated['comment'] ?? null,
            tags: $validated['tags'] ?? [],
        );

        return response()->json([
            'data' => $this->reviewService->transformReview($review),
        ], 201);
    }
}