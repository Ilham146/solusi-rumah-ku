<?php

namespace App\Modules\Bookings\Services;

use App\Events\BookingOfferCreated;
use App\Events\BookingOfferUpdated;
use App\Events\BookingStatusChanged;
use App\Events\TechnicianLocationUpdated;
use App\Jobs\SendWhatsAppMessageJob;
use App\Models\Booking;
use App\Models\BookingOffer;
use App\Models\TechnicianProfile;
use App\Models\User;
use App\Modules\Bookings\Enums\BookingActorType;
use App\Modules\Bookings\Enums\BookingStatus;

class BookingNotificationDispatcher
{
    /** @param array<int, int> $offerIds */
    public function offersCreatedByIds(array $offerIds): void
    {
        if ($offerIds === []) {
            return;
        }

        $offers = BookingOffer::query()
            ->with(['booking.service', 'technicianProfile:id,public_id,user_id'])
            ->whereIn('id', $offerIds)
            ->get();

        $waEnabled = (bool) config('services.wa_gateway.notifications_enabled', false);

        foreach ($offers as $offer) {
            $booking = $offer->booking;
            $tech = $offer->technicianProfile;

            if ($booking === null || $tech === null) {
                continue;
            }

            event(new BookingOfferCreated(
                technicianPublicId: (string) $tech->public_id,
                offerPublicId: (string) $offer->public_id,
                bookingPublicId: (string) $booking->public_id,
                bookingCode: (string) $booking->booking_code,
                serviceName: $booking->service?->name,
                isEmergency: (bool) $booking->is_emergency,
                distanceMeters: $offer->distance_meters !== null ? (int) $offer->distance_meters : null,
                offeredVisitFee: (int) $offer->offered_visit_fee,
                status: (string) $offer->status,
                expiresAt: $offer->expires_at->toIso8601String(),
            ));

            if ($waEnabled) {
                $techPhone = User::query()->whereKey($tech->user_id)->value('phone');
                if (is_string($techPhone) && $techPhone !== '') {
                    $serviceLabel = $booking->service?->name ?? 'Layanan';
                    $prefix = $booking->is_emergency ? '[SOS] ' : '';
                    $distanceText = $offer->distance_meters !== null
                        ? sprintf(' (jarak ~%.1f km)', $offer->distance_meters / 1000)
                        : '';

                    SendWhatsAppMessageJob::dispatch(
                        phone: $techPhone,
                        message: "{$prefix}Penawaran pesanan baru {$booking->booking_code} untuk {$serviceLabel}{$distanceText}. Buka aplikasi Mitra Solusi Rumah Ku untuk merespons sebelum kedaluwarsa.",
                        context: 'offer_created',
                    );
                }
            }
        }
    }

    /** @param array<int, int> $offerIds */
    public function offersUpdatedByIds(array $offerIds): void
    {
        if ($offerIds === []) {
            return;
        }

        $offers = BookingOffer::query()
            ->with(['booking:id,public_id', 'technicianProfile:id,public_id'])
            ->whereIn('id', $offerIds)
            ->get();

        foreach ($offers as $offer) {
            $bookingPublicId = (string) ($offer->booking?->public_id ?? '');
            $techPublicId = (string) ($offer->technicianProfile?->public_id ?? '');

            if ($bookingPublicId === '' || $techPublicId === '') {
                continue;
            }

            event(new BookingOfferUpdated(
                technicianPublicId: $techPublicId,
                offerPublicId: (string) $offer->public_id,
                bookingPublicId: $bookingPublicId,
                status: (string) $offer->status,
                reason: $offer->rejection_reason,
                updatedAt: ($offer->responded_at ?? $offer->updated_at ?? now())->toIso8601String(),
            ));
        }
    }

    public function statusChanged(
        Booking $booking,
        ?BookingStatus $fromStatus,
        BookingActorType $actorType,
        ?string $note = null,
    ): void {
        $toStatus = $booking->status;
        $tech = $booking->technician_profile_id !== null
            ? TechnicianProfile::query()
                ->select(['id', 'public_id', 'user_id'])
                ->find($booking->technician_profile_id)
            : null;

        event(new BookingStatusChanged(
            bookingPublicId: (string) $booking->public_id,
            bookingCode: (string) $booking->booking_code,
            fromStatus: $fromStatus?->value,
            toStatus: $toStatus->value,
            statusLabel: $toStatus->label(),
            actorType: $actorType->value,
            technicianProfilePublicId: $tech !== null ? (string) $tech->public_id : null,
            totalEstimatedFee: (int) $booking->total_estimated_fee,
            finalFee: $booking->final_fee !== null ? (int) $booking->final_fee : null,
            note: $note,
            occurredAt: now()->toIso8601String(),
        ));

        if (! (bool) config('services.wa_gateway.notifications_enabled', false)) {
            return;
        }

        $customerMessage = $this->customerStatusMessage($booking->booking_code, $toStatus, $note);
        if ($customerMessage !== null) {
            $customerPhone = User::query()->whereKey($booking->customer_id)->value('phone');
            if (is_string($customerPhone) && $customerPhone !== '') {
                SendWhatsAppMessageJob::dispatch(
                    phone: $customerPhone,
                    message: $customerMessage,
                    context: "booking_{$toStatus->value}",
                );
            }
        }

        if ($toStatus === BookingStatus::Cancelled && $actorType === BookingActorType::Customer && $tech !== null) {
            $techPhone = User::query()->whereKey($tech->user_id)->value('phone');
            if (is_string($techPhone) && $techPhone !== '') {
                $noteText = $note ? " Alasan: {$note}" : '';
                SendWhatsAppMessageJob::dispatch(
                    phone: $techPhone,
                    message: "Pesanan {$booking->booking_code} telah dibatalkan oleh pelanggan.{$noteText}",
                    context: 'booking_cancelled_technician',
                );
            }
        }
    }

    public function technicianLocationUpdated(
        TechnicianProfile $profile,
        float $latitude,
        float $longitude,
        ?float $accuracyM,
        string $recordedAt,
    ): void {
        $activeBookingPublicIds = Booking::query()
            ->where('technician_profile_id', $profile->id)
            ->whereIn('status', [
                BookingStatus::Accepted->value,
                BookingStatus::EnRoute->value,
                BookingStatus::Arrived->value,
                BookingStatus::InProgress->value,
            ])
            ->pluck('public_id');

        foreach ($activeBookingPublicIds as $bookingPublicId) {
            event(new TechnicianLocationUpdated(
                bookingPublicId: (string) $bookingPublicId,
                technicianProfilePublicId: (string) $profile->public_id,
                latitude: $latitude,
                longitude: $longitude,
                accuracyM: $accuracyM,
                recordedAt: $recordedAt,
            ));
        }
    }

    private function customerStatusMessage(string $code, BookingStatus $status, ?string $note): ?string
    {
        return match ($status) {
            BookingStatus::Accepted => "Teknisi telah menerima pesanan {$code}. Pantau status kedatangan di aplikasi Solusi Rumah Ku.",
            BookingStatus::EnRoute => "Teknisi sedang menuju lokasi untuk pesanan {$code}.",
            BookingStatus::Arrived => "Teknisi sudah tiba di lokasi untuk pesanan {$code}.",
            BookingStatus::InProgress => "Pengerjaan pesanan {$code} telah dimulai.",
            BookingStatus::Completed => "Pesanan {$code} telah selesai. Terima kasih telah menggunakan Solusi Rumah Ku.",
            BookingStatus::Cancelled => "Pesanan {$code} telah dibatalkan.".($note ? " Catatan: {$note}" : ''),
            BookingStatus::Expired => "Pesanan {$code} kedaluwarsa karena belum ada teknisi tersedia. Silakan buat pesanan ulang.",
            default => null,
        };
    }
}