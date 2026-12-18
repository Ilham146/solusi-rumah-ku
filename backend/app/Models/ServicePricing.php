<?php

namespace App\Models;

use App\Models\Concerns\HasPublicId;
use Illuminate\Database\Eloquent\Model;
use Illuminate\Database\Eloquent\Relations\BelongsTo;

class ServicePricing extends Model
{
    use HasPublicId;

    protected $table = 'service_pricing';

    protected $fillable = [
        'public_id',
        'service_id',
        'region_code',
        'pricing_model',
        'base_price',
        'currency',
        'unit_label',
        'is_active',
        'effective_from',
    ];

    protected function casts(): array
    {
        return [
            'base_price' => 'integer',
            'is_active' => 'boolean',
            'effective_from' => 'immutable_datetime',
        ];
    }

    public function service(): BelongsTo
    {
        return $this->belongsTo(Service::class);
    }
}
