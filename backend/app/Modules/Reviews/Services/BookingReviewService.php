<?php

namespace App\Modules\Reviews\Services;

use App\Models\Booking;
use App\Models\BookingReview;
use App\Models\TechnicianProfile;
use App\Models\User;
use App\Modules\Bookings\Enums\BookingStatus;
use Illuminate\Support\Facades\DB;
use Illuminate\Validation\ValidationException;
use Symfony\Component\HttpKernel\Exception\ConflictHttpException;

class BookingReviewService
{
    /** @var array<string, string> */
    public const TAG_LABELS = [
        'ramah' => 'Ramah',
        'tepat_waktu' => 'Tepat Waktu',
        'rapi' => 'Rapi & Bersih',
        'komunikatif' => 'Komunikatif',
        'hasil_bagus' => 'Hasil Bagus',
        'harga_sesuai' => 'Harga Sesuai',
    ];

    /**
     * @param  list<string>  $tags
     */
    public function submitReview(
        Booking $booking,
        User $customer,
        int $rating,
        ?string $comment = null,
        array $tags = [],
    ): BookingReview {
        if ($booking->status !== BookingStatus::Completed) {
            throw ValidationException::withMessages([
                'booking' => ['Ulasan hanya dapat diberikan setelah pesanan selesai.'],
            ]);
        }

        if ($booking->technician_profile_id === null) {
            throw ValidationException::withMessages([
                'booking' => ['Pesanan ini tidak memiliki teknisi yang dapat dinilai.'],
            ]);
        }

        return DB::transaction(function () use ($booking, $customer, $rating, $comment, $tags): BookingReview {
            /** @var TechnicianProfile $profile */
            $profile = TechnicianProfile::query()
                ->whereKey($booking->technician_profile_id)
                ->lockForUpdate()
                ->firstOrFail();

            $exists = BookingReview::query()
                ->where('booking_id', $booking->id)
                ->exists();

            if ($exists) {
                throw new ConflictHttpException('Pesanan ini sudah pernah diberi ulasan.');
            }

            $review = BookingReview::create([
                'booking_id' => $booking->id,
                'customer_id' => $customer->id,
                'technician_profile_id' => $profile->id,
                'rating' => $rating,
                'comment' => $comment !== null && trim($comment) !== '' ? trim($comment) : null,
                'tags' => array_values(array_unique($tags)),
                'is_visible' => true,
            ]);

            $this->recalculateTechnicianRating($profile);

            return $review->load('customer:id,name');
        });
    }

    public function setVisibility(
        BookingReview $review,
        bool $visible,
        ?int $adminId = null,
        ?string $note = null,
    ): BookingReview {
        return DB::transaction(function () use ($review, $visible, $adminId, $note): BookingReview {
            /** @var TechnicianProfile $profile */
            $profile = TechnicianProfile::query()
                ->whereKey($review->technician_profile_id)
                ->lockForUpdate()
                ->firstOrFail();

            $review->forceFill([
                'is_visible' => $visible,
                'moderated_by' => $adminId,
                'moderated_at' => now(),
                'moderation_note' => $note !== null && trim($note) !== '' ? trim($note) : null,
            ])->save();

            $this->recalculateTechnicianRating($profile);

            return $review->refresh();
        });
    }

    public function recalculateTechnicianRating(TechnicianProfile $profile): void
    {
        $avg = BookingReview::query()
            ->where('technician_profile_id', $profile->id)
            ->where('is_visible', true)
            ->avg('rating');

        $profile->forceFill([
            'rating_avg' => $avg !== null ? round((float) $avg, 2) : 0,
        ])->save();
    }

    /**
     * @return array<string, mixed>
     */
    public function transformReview(BookingReview $review): array
    {
        return [
            'public_id' => $review->public_id,
            'rating' => (int) $review->rating,
            'comment' => $review->comment,
            'tags' => array_values($review->tags ?? []),
            'is_visible' => (bool) $review->is_visible,
            'customer_name' => $review->relationLoaded('customer') ? $review->customer?->name : null,
            'booking_code' => $review->relationLoaded('booking') ? $review->booking?->booking_code : null,
            'service_name' => ($review->relationLoaded('booking') && $review->booking?->relationLoaded('service'))
                ? $review->booking->service?->name
                : null,
            'created_at' => $review->created_at?->toIso8601String(),
        ];
    }
}