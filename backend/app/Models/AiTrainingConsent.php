<?php

namespace App\Models;

use App\Models\Concerns\HasPublicId;
use Illuminate\Database\Eloquent\Model;
use Illuminate\Database\Eloquent\Relations\BelongsTo;

class AiTrainingConsent extends Model
{
    use HasPublicId;

    public const SOURCE_BOOKING_PHOTO = 'booking_photo';

    public const CURRENT_VERSION = 'v1';

    protected $fillable = [
        'public_id',
        'user_id',
        'actor_role',
        'source_type',
        'source_id',
        'consent_version',
        'is_granted',
        'granted_at',
        'revoked_at',
        'ip_address',
    ];

    protected function casts(): array
    {
        return [
            'is_granted' => 'boolean',
            'granted_at' => 'immutable_datetime',
            'revoked_at' => 'immutable_datetime',
        ];
    }

    public function user(): BelongsTo
    {
        return $this->belongsTo(User::class);
    }
}