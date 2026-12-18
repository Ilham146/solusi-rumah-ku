<?php

namespace App\Models;

use Illuminate\Database\Eloquent\Model;
use Illuminate\Database\Eloquent\Relations\BelongsTo;
use Illuminate\Database\Eloquent\Relations\HasMany;
use Illuminate\Database\Eloquent\SoftDeletes;
use Illuminate\Support\Str;

class Home extends Model
{
    use SoftDeletes;

    protected $fillable = ['public_id', 'name', 'region_code', 'timezone', 'created_by'];

    protected static function booted(): void
    {
        static::creating(function (Home $home) {
            $home->public_id ??= (string) Str::uuid();
        });
    }

    public function getRouteKeyName(): string
    {
        return 'public_id';
    }

    public function creator(): BelongsTo
    {
        return $this->belongsTo(User::class, 'created_by');
    }

    public function members(): HasMany
    {
        return $this->hasMany(HomeMember::class);
    }

    public function addresses(): HasMany
    {
        return $this->hasMany(HomeAddress::class);
    }
}