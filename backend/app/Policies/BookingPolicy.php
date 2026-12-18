<?php

namespace App\Policies;

use App\Models\Booking;
use App\Models\User;

class BookingPolicy
{
    public function view(User $user, Booking $booking): bool
    {
        if ($booking->customer_id === $user->id) {
            return true;
        }

        if ($booking->technicianProfile?->user_id === $user->id) {
            return true;
        }

        return $booking->home()
            ->whereHas('members', fn ($q) => $q->where('user_id', $user->id))
            ->exists();
    }

    public function cancel(User $user, Booking $booking): bool
    {
        return $booking->customer_id === $user->id;
    }
}