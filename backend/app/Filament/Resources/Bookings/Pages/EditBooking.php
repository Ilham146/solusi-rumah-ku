<?php

namespace App\Filament\Resources\Bookings\Pages;

use App\Filament\Resources\Bookings\BookingResource;
use App\Models\BookingOffer;
use App\Models\TechnicianProfile;
use App\Modules\Bookings\Enums\BookingActorType;
use App\Modules\Bookings\Enums\BookingStatus;
use App\Modules\Bookings\Exceptions\InvalidBookingTransitionException;
use App\Modules\Bookings\Services\BookingDispatchService;
use App\Modules\Bookings\Services\BookingStateMachine;
use Filament\Actions\Action;
use Filament\Actions\DeleteAction;
use Filament\Actions\ForceDeleteAction;
use Filament\Actions\RestoreAction;
use Filament\Forms\Components\Select;
use Filament\Forms\Components\Textarea;
use Filament\Notifications\Notification;
use Filament\Resources\Pages\EditRecord;
use Illuminate\Support\Facades\DB;

class EditBooking extends EditRecord
{
    protected static string $resource = BookingResource::class;

    protected function getHeaderActions(): array
    {
        return [
            Action::make('dispatch_offers')
                ->label('Dispatch Penawaran')
                ->color('warning')
                ->requiresConfirmation()
                ->visible(
                    fn (): bool => in_array($this->record->status, [BookingStatus::Pending, BookingStatus::Offering], true)
                        && $this->record->technician_profile_id === null
                )
                ->action(function (): void {
                    try {
                        $offers = app(BookingDispatchService::class)->dispatchOffers(
                            booking: $this->record,
                            maxOffers: 5,
                            offerTtlMinutes: $this->record->is_emergency ? 3 : 5,
                        );

                        if ($offers->isEmpty()) {
                            Notification::make()
                                ->title('Tidak ada teknisi online yang memenuhi kriteria di area ini.')
                                ->warning()
                                ->send();

                            return;
                        }

                        $this->refreshFormData(['status']);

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
                ->label('Tugaskan Teknisi')
                ->color('info')
                ->visible(
                    fn (): bool => in_array($this->record->status, [BookingStatus::Pending, BookingStatus::Offering], true)
                        && $this->record->technician_profile_id === null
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
                ->action(function (array $data): void {
                    try {
                        DB::transaction(function () use ($data): void {
                            $accepted = app(BookingStateMachine::class)->transition(
                                booking: $this->record,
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

                        $this->refreshFormData(['status', 'technician_profile_id', 'accepted_at']);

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
                ->label('Batalkan Booking')
                ->color('danger')
                ->visible(fn (): bool => $this->record->status->canTransitionTo(BookingStatus::Cancelled))
                ->schema([
                    Textarea::make('reason')
                        ->label('Alasan Pembatalan')
                        ->required()
                        ->maxLength(500),
                ])
                ->action(function (array $data): void {
                    try {
                        app(BookingStateMachine::class)->transition(
                            booking: $this->record,
                            toStatus: BookingStatus::Cancelled,
                            actorType: BookingActorType::Admin,
                            actorId: auth('admin')->id(),
                            note: $data['reason'],
                        );

                        $this->refreshFormData(['status', 'cancelled_at', 'cancelled_by_type', 'cancellation_reason']);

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
            DeleteAction::make(),
            ForceDeleteAction::make(),
            RestoreAction::make(),
        ];
    }
}