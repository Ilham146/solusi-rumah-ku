<?php

namespace App\Jobs;

use App\Models\Booking;
use App\Modules\Bookings\Enums\BookingStatus;
use App\Modules\Bookings\Exceptions\InvalidBookingTransitionException;
use App\Modules\Bookings\Services\BookingDispatchService;
use Illuminate\Contracts\Queue\ShouldQueue;
use Illuminate\Foundation\Queue\Queueable;

class DispatchBookingOffersJob implements ShouldQueue
{
    use Queueable;

    public int $tries = 3;

    public int $backoff = 10;

    public function __construct(
        public readonly int $bookingId,
        public readonly int $maxOffers = 5,
        public readonly int $offerTtlMinutes = 5,
        public readonly ?int $searchRadiusMeters = null,
    ) {
        $this->onQueue('default');
    }

    public function handle(BookingDispatchService $dispatchService): void
    {
        $booking = Booking::query()->find($this->bookingId);

        if (
            $booking === null
            || $booking->technician_profile_id !== null
            || ! in_array($booking->status, [BookingStatus::Pending, BookingStatus::Offering], true)
        ) {
            return;
        }

        try {
            $dispatchService->dispatchOffers(
                booking: $booking,
                maxOffers: $this->maxOffers,
                offerTtlMinutes: $this->offerTtlMinutes,
                searchRadiusMeters: $this->searchRadiusMeters,
            );
        } catch (InvalidBookingTransitionException) {
            // Booking sudah berubah status (diterima/dibatalkan/kedaluwarsa) sebelum worker jalan.
        }
    }
}