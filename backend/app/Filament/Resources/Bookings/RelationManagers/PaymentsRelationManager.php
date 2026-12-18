<?php

namespace App\Filament\Resources\Bookings\RelationManagers;

use App\Models\BookingPayment;
use App\Modules\Payments\Services\BookingPaymentService;
use Filament\Actions\Action;
use Filament\Resources\RelationManagers\RelationManager;
use Filament\Tables\Columns\TextColumn;
use Filament\Tables\Table;

class PaymentsRelationManager extends RelationManager
{
    protected static string $relationship = 'payments';

    protected static ?string $title = 'Pembayaran';

    public function isReadOnly(): bool
    {
        return false;
    }

    public function table(Table $table): Table
    {
        return $table
            ->defaultSort('id', 'desc')
            ->columns([
                TextColumn::make('external_order_id')
                    ->label('Order ID')
                    ->copyable()
                    ->searchable(),
                TextColumn::make('method')
                    ->label('Metode')
                    ->badge(),
                TextColumn::make('provider')
                    ->label('Provider')
                    ->placeholder('-'),
                TextColumn::make('payment_channel')
                    ->label('Channel')
                    ->placeholder('-'),
                TextColumn::make('amount')
                    ->label('Nominal')
                    ->formatStateUsing(fn (?int $state): string => $state !== null ? 'Rp'.number_format($state, 0, ',', '.') : '-'),
                TextColumn::make('status')
                    ->label('Status')
                    ->badge()
                    ->color(fn (string $state): string => match ($state) {
                        'paid' => 'success',
                        'pending' => 'warning',
                        'failed', 'expired', 'cancelled', 'refunded' => 'danger',
                        default => 'gray',
                    }),
                TextColumn::make('paid_at')
                    ->label('Waktu Lunas')
                    ->dateTime()
                    ->placeholder('-'),
                TextColumn::make('confirmed_by_type')
                    ->label('Konfirmasi')
                    ->placeholder('-'),
            ])
            ->headerActions([])
            ->recordActions([
                Action::make('confirmCash')
                    ->label('Konfirmasi Lunas')
                    ->color('success')
                    ->requiresConfirmation()
                    ->visible(fn (BookingPayment $record): bool => $record->method === 'cash' && $record->status === 'pending')
                    ->action(function (BookingPayment $record): void {
                        app(BookingPaymentService::class)->confirmCashPayment(
                            payment: $record,
                            actorType: 'admin',
                            actorId: auth('admin')->id(),
                        );
                    })
                    ->successNotificationTitle('Pembayaran tunai dikonfirmasi lunas.'),
            ])
            ->toolbarActions([]);
    }
}