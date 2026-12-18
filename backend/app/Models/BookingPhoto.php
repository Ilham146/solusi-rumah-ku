<?php

namespace App\Models;

use App\Models\Concerns\HasPublicId;
use Illuminate\Database\Eloquent\Model;
use Illuminate\Database\Eloquent\Relations\BelongsTo;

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

    public function uploader(): BelongsTo
    {
        return $this->belongsTo(User::class, 'uploaded_by');
    }
}
