<?php

namespace App\Models;

use App\Models\Concerns\HasPublicId;
use Illuminate\Database\Eloquent\Model;
use Illuminate\Database\Eloquent\Relations\BelongsTo;
use Illuminate\Database\Eloquent\Relations\HasMany;

class BookingPhoto extends Model
{
    use HasPublicId;

    protected $fillable = [
        'public_id',
        'booking_id',
        'uploaded_by',
        'photo_type',
        'object_key',
        'mime_type',
        'file_size_bytes',
        'caption',
    ];

    public function booking(): BelongsTo
    {
        return $this->belongsTo(Booking::class);
    }

    protected static function booted(): void
    {
        static::deleted(function (BookingPhoto $photo): void {
            AiTrainingConsent::query()
                ->where('source_type', AiTrainingConsent::SOURCE_BOOKING_PHOTO)
                ->where('source_id', $photo->id)
                ->delete();
        });
    }

    public function uploader(): BelongsTo
    {
        return $this->belongsTo(User::class, 'uploaded_by');
    }

    public function aiTrainingConsents(): HasMany
    {
        return $this->hasMany(AiTrainingConsent::class, 'source_id')
            ->where('source_type', AiTrainingConsent::SOURCE_BOOKING_PHOTO);
    }
}
