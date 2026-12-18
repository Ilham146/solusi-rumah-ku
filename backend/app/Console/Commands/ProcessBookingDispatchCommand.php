<?php

namespace App\Console\Commands;

use App\Jobs\DispatchBookingOffersJob;
use App\Models\Booking;
use App\Models\BookingOffer;
use App\Modules\Bookings\Enums\BookingActorType;
use App\Modules\Bookings\Enums\BookingStatus;
use App\Modules\Bookings\Exceptions\InvalidBookingTransitionException;
use App\Modules\Bookings\Services\BookingStateMachine;
use Illuminate\Console\Command;

class ProcessBookingDispatchCommand extends Command
{
    protected $signature = 'bookings:process-dispatch
        {--sos-ttl=15 : Batas menit kedaluwarsa pesanan SOS tanpa teknisi}
        {--regular-ttl=30 : Batas menit kedaluwarsa pesanan reguler tanpa jadwal}
        {--max-offers=5 : Maksimum penawaran per gelombang dispatch}
        {--no-redispatch : Hanya kedaluwarsakan penawaran & booking tanpa dispatch ulang}';

    protected $description = 'Kedaluwarsakan penawaran/booking yang melewati batas waktu dan kirim ulang penawaran aktif.';

    public function handle(BookingStateMachine $stateMachine): int
    {
        $now = now();
        $sosTtl = max(1, (int) $this->option('sos-ttl'));
        $regularTtl = max(1, (int) $this->option('regular-ttl'));
        $maxOffers = max(1, (int) $this->option('max-offers'));
        $shouldRedispatch = ! (bool) $this->option('no-redispatch');

        $expiredOffers = BookingOffer::query()
            ->where('status', 'sent')
            ->where('expires_at', '<=', $now)
            ->update([
                'status' => 'expired',
                'updated_at' => $now,
            ]);

        $candidates = Booking::query()
            ->whereIn('status', [BookingStatus::Pending->value, BookingStatus::Offering->value])
            ->whereNull('technician_profile_id')
            ->orderByDesc('is_emergency')
            ->orderBy('id')
            ->limit(50)
            ->get();

        $expiredBookings = 0;
        $redispatched = 0;

        foreach ($candidates as $booking) {
            $hasActiveOffer = BookingOffer::query()
                ->where('booking_id', $booking->id)
                ->where('status', 'sent')
                ->where('expires_at', '>', $now)
                ->exists();

            if ($hasActiveOffer) {
                continue;
            }

            $isExpired = match (true) {
                $booking->is_emergency => $booking->created_at !== null
                    && $booking->created_at->lessThanOrEqualTo($now->copy()->subMinutes($sosTtl)),
                $booking->scheduled_at !== null => $booking->scheduled_at->lessThanOrEqualTo($now),
                default => $booking->created_at !== null
                    && $booking->created_at->lessThanOrEqualTo($now->copy()->subMinutes($regularTtl)),
            };

            if ($isExpired) {
                try {
                    $stateMachine->transition(
                        booking: $booking,
                        toStatus: BookingStatus::Expired,
                        actorType: BookingActorType::System,
                        note: $booking->is_emergency
                            ? 'Pesanan SOS kedaluwarsa karena belum ada teknisi yang menerima.'
                            : 'Pesanan kedaluwarsa karena melewati batas waktu pencarian teknisi.',
                    );
                    $expiredBookings++;
                } catch (InvalidBookingTransitionException) {
                    // Sudah ditransisikan oleh proses lain.
                }

                continue;
            }

            if ($shouldRedispatch) {
                DispatchBookingOffersJob::dispatch(
                    bookingId: $booking->id,
                    maxOffers: $maxOffers,
                    offerTtlMinutes: $booking->is_emergency ? 3 : 5,
                )->onQueue($booking->is_emergency ? 'high' : 'default');
                $redispatched++;
            }
        }

        $this->info("Offers expired: {$expiredOffers} | Bookings expired: {$expiredBookings} | Redispatched: {$redispatched}");

        return self::SUCCESS;
    }
}