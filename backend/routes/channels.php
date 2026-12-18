<?php

use App\Models\Booking;
use App\Models\TechnicianProfile;
use App\Models\User;
use Illuminate\Support\Facades\Broadcast;
use Illuminate\Support\Str;

Broadcast::channel('App.Models.User.{id}', function (User $user, string $id): bool {
    return (string) $user->id === (string) $id;
});

Broadcast::channel('mitra.{publicId}', function (User $user, string $publicId): bool {
    if (! Str::isUuid($publicId)) {
        return false;
    }

    return TechnicianProfile::query()
        ->where('public_id', $publicId)
        ->where('user_id', $user->id)
        ->exists();
});

Broadcast::channel('booking.{publicId}', function (User $user, string $publicId): bool {
    if (! Str::isUuid($publicId)) {
        return false;
    }

    return Booking::query()
        ->where('public_id', $publicId)
        ->where(function ($query) use ($user): void {
            $query->where('customer_id', $user->id)
                ->orWhereHas('technicianProfile', function ($techQuery) use ($user): void {
                    $techQuery->where('user_id', $user->id);
                });
        })
        ->exists();
});