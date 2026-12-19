<?php

namespace App\Modules\Ai\Services;

use App\Models\AiTrainingConsent;
use App\Models\BookingPhoto;
use App\Models\User;
use InvalidArgumentException;

class AiTrainingConsentService
{
    public function recordForBookingPhoto(
        BookingPhoto $photo,
        User $user,
        string $actorRole,
        bool $isGranted,
        ?string $ipAddress = null,
        string $version = AiTrainingConsent::CURRENT_VERSION,
    ): AiTrainingConsent {
        if (! in_array($actorRole, ['customer', 'technician'], true)) {
            throw new InvalidArgumentException("Role tidak valid untuk consent AI: {$actorRole}");
        }

        $consent = AiTrainingConsent::query()->firstOrNew([
            'source_type' => AiTrainingConsent::SOURCE_BOOKING_PHOTO,
            'source_id' => $photo->id,
            'user_id' => $user->id,
        ]);

        $now = now();
        $consent->actor_role = $actorRole;
        $consent->consent_version = $version;
        $consent->is_granted = $isGranted;
        $consent->ip_address = $ipAddress;

        if ($isGranted) {
            $consent->granted_at = $now;
            $consent->revoked_at = null;
        } else {
            // Pertahankan granted_at sebelumnya sebagai jejak audit saat izin dicabut.
            $consent->revoked_at = $now;
        }

        $consent->save();

        return $consent;
    }

    public function deleteForBookingPhoto(BookingPhoto $photo): void
    {
        AiTrainingConsent::query()
            ->where('source_type', AiTrainingConsent::SOURCE_BOOKING_PHOTO)
            ->where('source_id', $photo->id)
            ->delete();
    }

    public function resolveForBookingPhoto(BookingPhoto $photo): ?AiTrainingConsent
    {
        if ($photo->relationLoaded('aiTrainingConsents')) {
            return $photo->aiTrainingConsents->first(
                fn (AiTrainingConsent $c): bool => $c->source_type === AiTrainingConsent::SOURCE_BOOKING_PHOTO
                    && (int) $c->user_id === (int) $photo->uploaded_by
            );
        }

        return AiTrainingConsent::query()
            ->where('source_type', AiTrainingConsent::SOURCE_BOOKING_PHOTO)
            ->where('source_id', $photo->id)
            ->where('user_id', $photo->uploaded_by)
            ->first();
    }

    /**
     * @return array<string, mixed>
     */
    public function serializeFields(BookingPhoto $photo): array
    {
        $consent = $this->resolveForBookingPhoto($photo);

        return [
            'ai_training_consent_granted' => (bool) ($consent?->is_granted ?? false),
            'ai_training_consent_version' => $consent?->consent_version,
            'ai_training_consent_updated_at' => $consent?->is_granted
                ? $consent->granted_at?->toIso8601String()
                : $consent?->revoked_at?->toIso8601String(),
        ];
    }
}