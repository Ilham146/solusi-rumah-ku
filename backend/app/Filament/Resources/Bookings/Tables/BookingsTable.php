<?php

namespace App\Filament\Resources\Bookings\Tables;

use App\Models\Booking;
use App\Models\BookingOffer;
use App\Models\TechnicianProfile;
use App\Modules\Bookings\Enums\BookingActorType;
use App\Modules\Bookings\Enums\BookingStatus;
use App\Modules\Bookings\Exceptions\InvalidBookingTransitionException;
use App\Modules\Bookings\Services\BookingDispatchService;
use App\Modules\Bookings\Services\BookingStateMachine;
use Filament\Actions\Action;
use Filament\Actions\BulkActionGroup;
use Filament\Actions\DeleteBulkAction;
use Filament\Actions\EditAction;
use Filament\Actions\ForceDeleteBulkAction;
use Filament\Actions\RestoreBulkAction;
use Filament\Forms\Components\Select;
use Filament\Forms\Components\Textarea;
use Filament\Notifications\Notification;
use Filament\Tables\Columns\IconColumn;
use Filament\Tables\Columns\TextColumn;
use Filament\Tables\Filters\SelectFilter;
use Filament\Tables\Filters\TernaryFilter;
use Filament\Tables\Filters\TrashedFilter;
use Filament\Tables\Table;
use Illuminate\Database\Eloquent\Builder;
use Illuminate\Support\Facades\DB;

class BookingsTable
{
    public static function configure(Table $table): Table
    {
        return $table
            ->modifyQueryUsing(fn (Builder $query): Builder => $query
                ->with(['customer', 'service', 'technicianProfile.user', 'home'])
                ->withCount('offers'))
            ->defaultSort('id', 'desc')
            ->columns([
                TextColumn::make('booking_code')
                    ->label('Kode')
                    ->searchable()
                    ->sortable(),
                IconColumn::make('is_emergency')
                    ->label('SOS')
                    ->boolean(),
                TextColumn::make('status')
                    ->label('Status')
                    ->badge()
                    ->formatStateUsing(fn (BookingStatus|string|null $state): string => match (true) {
                        $state instanceof BookingStatus => $state->label(),
                        is_string($state) => BookingStatus::tryFrom($state)?->label() ?? $state,
                        default => '-',
                    })
                    ->color(fn (BookingStatus|string|null $state): string => match (true) {
                        $state instanceof BookingStatus => $state->color(),
                        is_string($state) => BookingStatus::tryFrom($state)?->color() ?? 'gray',
                        default => 'gray',
                    })
                    ->sortable(),
                TextColumn::make('customer.name')
                    ->label('Pelanggan')
                    ->searchable(),
                TextColumn::make('service.name')
                    ->label('Layanan')
                    ->searchable(),
                TextColumn::make('technicianProfile.user.name')
                    ->label('Teknisi')
                    ->placeholder('Belum ada'),
                TextColumn::make('offers_count')
                    ->label('Penawaran')
                    ->numeric()
                    ->sortable(),
                TextColumn::make('total_estimated_fee')
                    ->label('Estimasi')
                    ->formatStateUsing(fn (?int $state): string => $state !== null ? 'Rp'.number_format($state, 0, ',', '.') : '-')
                    ->sortable(),
                TextColumn::make('final_fee')
                    ->label('Biaya Akhir')
                    ->formatStateUsing(fn (?int $state): string => $state !== null ? 'Rp'.number_format($state, 0, ',', '.') : '-')
                    ->toggleable(isToggledHiddenByDefault: true),
                TextColumn::make('scheduled_at')
                    ->label('Jadwal')
                    ->dateTime()
                    ->placeholder('Langsung')
                    ->sortable(),
                TextColumn::make('created_at')
                    ->label('Dibuat')
                    ->dateTime()
                    ->sortable(),
                TextColumn::make('deleted_at')
                    ->dateTime()
                    ->sortable()
                    ->toggleable(isToggledHiddenByDefault: true),
            ])
            ->filters([
                SelectFilter::make('status')
                    ->label('Status')
                    ->options(
                        collect(BookingStatus::cases())
                            ->mapWithKeys(fn (BookingStatus $status): array => [$status->value => $status->label()])
                            ->all()
                    ),
                TernaryFilter::make('is_emergency')->label('SOS Rumah'),
                TrashedFilter::make(),
            ])
            ->recordActions([
                Action::make('dispatch_offers')
                    ->label('Dispatch Penawaran')
                    ->color('warning')
                    ->requiresConfirmation()
                    ->visible(
                        fn (Booking $record): bool => in_array($record->status, [BookingStatus::Pending, BookingStatus::Offering], true)
                            && $record->technician_profile_id === null
                    )
                    ->action(function (Booking $record): void {
                        try {
                            $offers = app(BookingDispatchService::class)->dispatchOffers(
                                booking: $record,
                                maxOffers: 5,
                                offerTtlMinutes: $record->is_emergency ? 3 : 5,
                            );

                            if ($offers->isEmpty()) {
                                Notification::make()
                                    ->title('Tidak ada teknisi online yang memenuhi kriteria di area ini.')
                                    ->warning()
                                    ->send();

                                return;
                            }

                            Notification::make()
                                ->title("Berhasil mengirim {$offers->count()} penawaran ke teknisi terdekat.")
                                ->success()
                                ->send();
                        } catch (InvalidBookingTransitionException $e) {
                            Notification::make()
                                ->title($e->getMessage())
                                ->danger()
                                ->send();
                        }
                    }),
                Action::make('assign_technician')
                    ->label('Tugaskan')
                    ->color('info')
                    ->visible(
                        fn (Booking $record): bool => in_array($record->status, [BookingStatus::Pending, BookingStatus::Offering], true)
                            && $record->technician_profile_id === null
                    )
                    ->schema([
                        Select::make('technician_profile_id')
                            ->label('Teknisi Terverifikasi')
                            ->options(fn (): array => TechnicianProfile::query()
                                ->with('user:id,name')
                                ->where('verification_status', 'verified')
                                ->orderBy('id')
                                ->get()
                                ->mapWithKeys(fn (TechnicianProfile $tech): array => [
                                    $tech->id => trim(
                                        ($tech->user?->name ?? 'Teknisi')
                                        .($tech->business_name ? " - {$tech->business_name}" : '')
                                    ),
                                ])
                                ->all())
                            ->searchable()
                            ->required(),
                        Textarea::make('note')
                            ->label('Catatan Penugasan')
                            ->maxLength(500),
                    ])
                    ->action(function (Booking $record, array $data): void {
                        try {
                            DB::transaction(function () use ($record, $data): void {
                                $accepted = app(BookingStateMachine::class)->transition(
                                    booking: $record,
                                    toStatus: BookingStatus::Accepted,
                                    actorType: BookingActorType::Admin,
                                    actorId: auth('admin')->id(),
                                    note: $data['note'] ?? 'Teknisi ditugaskan secara manual oleh admin.',
                                    technicianProfileId: (int) $data['technician_profile_id'],
                                );

                                $now = now();
                                BookingOffer::query()
                                    ->where('booking_id', $accepted->id)
                                    ->where('status', 'sent')
                                    ->update([
                                        'status' => 'cancelled',
                                        'responded_at' => $now,
                                        'rejection_reason' => 'Pesanan telah ditugaskan manual oleh admin.',
                                        'updated_at' => $now,
                                    ]);
                            });

                            Notification::make()
                                ->title('Teknisi berhasil ditugaskan.')
                                ->success()
                                ->send();
                        } catch (InvalidBookingTransitionException $e) {
                            Notification::make()
                                ->title($e->getMessage())
                                ->danger()
                                ->send();
                        }
                    }),
                Action::make('cancel')
                    ->label('Batalkan')
                    ->color('danger')
                    ->visible(fn (Booking $record): bool => $record->status->canTransitionTo(BookingStatus::Cancelled))
                    ->schema([
                        Textarea::make('reason')
                            ->label('Alasan Pembatalan')
                            ->required()
                            ->maxLength(500),
                    ])
                    ->action(function (Booking $record, array $data): void {
                        try {
                            app(BookingStateMachine::class)->transition(
                                booking: $record,
                                toStatus: BookingStatus::Cancelled,
                                actorType: BookingActorType::Admin,
                                actorId: auth('admin')->id(),
                                note: $data['reason'],
                            );

                            Notification::make()
                                ->title('Booking berhasil dibatalkan.')
                                ->success()
                                ->send();
                        } catch (InvalidBookingTransitionException $e) {
                            Notification::make()
                                ->title($e->getMessage())
                                ->danger()
                                ->send();
                        }
                    }),
                EditAction::make(),
            ])
            ->toolbarActions([
                BulkActionGroup::make([
                    DeleteBulkAction::make(),
                    ForceDeleteBulkAction::make(),
                    RestoreBulkAction::make(),
                ]),
            ]);
    }
}