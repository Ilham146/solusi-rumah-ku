<?php

namespace App\Modules\Bookings\Enums;

enum BookingStatus: string
{
    case Pending = 'pending';
    case Offering = 'offering';
    case Accepted = 'accepted';
    case EnRoute = 'en_route';
    case Arrived = 'arrived';
    case InProgress = 'in_progress';
    case Completed = 'completed';
    case Cancelled = 'cancelled';
    case Expired = 'expired';

    /** @return list<self> */
    public function allowedTransitions(): array
    {
        return match ($this) {
            self::Pending => [self::Offering, self::Accepted, self::Cancelled, self::Expired],
            self::Offering => [self::Accepted, self::Cancelled, self::Expired],
            self::Accepted => [self::EnRoute, self::Cancelled],
            self::EnRoute => [self::Arrived, self::Cancelled],
            self::Arrived => [self::InProgress, self::Cancelled],
            self::InProgress => [self::Completed, self::Cancelled],
            self::Completed, self::Cancelled, self::Expired => [],
        };
    }

    public function canTransitionTo(self $next): bool
    {
        return in_array($next, $this->allowedTransitions(), true);
    }

    public function isTerminal(): bool
    {
        return $this->allowedTransitions() === [];
    }

    public function label(): string
    {
        return match ($this) {
            self::Pending => 'Menunggu',
            self::Offering => 'Menawarkan Teknisi',
            self::Accepted => 'Diterima',
            self::EnRoute => 'Dalam Perjalanan',
            self::Arrived => 'Tiba di Lokasi',
            self::InProgress => 'Sedang Dikerjakan',
            self::Completed => 'Selesai',
            self::Cancelled => 'Dibatalkan',
            self::Expired => 'Kedaluwarsa',
        };
    }

    public function color(): string
    {
        return match ($this) {
            self::Pending => 'gray',
            self::Offering => 'warning',
            self::Accepted, self::EnRoute, self::Arrived => 'info',
            self::InProgress => 'primary',
            self::Completed => 'success',
            self::Cancelled, self::Expired => 'danger',
        };
    }
}