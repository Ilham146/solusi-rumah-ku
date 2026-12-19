<?php

namespace App\Models;

use Illuminate\Database\Eloquent\Model;
use Illuminate\Database\Eloquent\Relations\BelongsTo;
use Illuminate\Support\Str;
use LogicException;

class TechnicianLedgerEntry extends Model
{
    public $timestamps = false;

    protected $fillable = [
        'public_id',
        'technician_profile_id',
        'booking_id',
        'booking_invoice_id',
        'booking_payment_id',
        'payout_request_id',
        'entry_type',
        'direction',
        'gross_amount',
        'commission_rate_bps',
        'commission_amount',
        'delta_amount',
        'balance_after',
        'currency',
        'idempotency_key',
        'description',
        'metadata',
        'created_by_type',
        'created_by_id',
        'created_at',
    ];

    protected function casts(): array
    {
        return [
            'gross_amount' => 'integer',
            'commission_rate_bps' => 'integer',
            'commission_amount' => 'integer',
            'delta_amount' => 'integer',
            'balance_after' => 'integer',
            'metadata' => 'array',
            'created_by_id' => 'integer',
            'created_at' => 'datetime',
        ];
    }

    protected static function booted(): void
    {
        static::creating(function (self $model): void {
            if (empty($model->public_id)) {
                $model->public_id = Str::uuid()->toString();
            }
            if ($model->created_at === null) {
                $model->created_at = now();
            }
        });

        static::updating(function (): never {
            throw new LogicException('Entri ledger bersifat append-only dan tidak dapat diubah.');
        });

        static::deleting(function (): never {
            throw new LogicException('Entri ledger bersifat append-only dan tidak dapat dihapus.');
        });
    }

    public function getRouteKeyName(): string
    {
        return 'public_id';
    }

    public function technicianProfile(): BelongsTo
    {
        return $this->belongsTo(TechnicianProfile::class);
    }

    public function booking(): BelongsTo
    {
        return $this->belongsTo(Booking::class);
    }

    public function invoice(): BelongsTo
    {
        return $this->belongsTo(BookingInvoice::class, 'booking_invoice_id');
    }

    public function payment(): BelongsTo
    {
        return $this->belongsTo(BookingPayment::class, 'booking_payment_id');
    }

    public function payoutRequest(): BelongsTo
    {
        return $this->belongsTo(TechnicianPayoutRequest::class, 'payout_request_id');
    }
}