<?php

namespace App\Models;

use Illuminate\Database\Eloquent\Model;
use Illuminate\Database\Eloquent\Relations\BelongsTo;

class UserProfile extends Model
{
    protected $fillable = ['user_id', 'avatar_object_key', 'locale', 'timezone'];

    public function user(): BelongsTo
    {
        return $this->belongsTo(User::class);
    }
}