<?php

namespace App\Filament\Resources\TechnicianPayoutRequests;

use App\Filament\Resources\TechnicianPayoutRequests\Pages\ListTechnicianPayoutRequests;
use App\Models\TechnicianPayoutRequest;
use App\Modules\Payments\Services\TechnicianLedgerService;
use BackedEnum;
use Filament\Actions\Action;
use Filament\Forms\Components\Textarea;
use Filament\Forms\Components\TextInput;
use Filament\Notifications\Notification;
use Filament\Resources\Resource;
use Filament\Support\Icons\Heroicon;
use Filament\Tables\Columns\TextColumn;
use Filament\Tables\Filters\SelectFilter;
use Filament\Tables\Table;
use Illuminate\Database\Eloquent\Builder;
use Illuminate\Database\Eloquent\Model;
use Illuminate\Validation\ValidationException;
use UnitEnum;

class TechnicianPayoutRequestResource extends Resource
{
    protected static ?string $model = TechnicianPayoutRequest::class;

    protected static string|BackedEnum|null $navigationIcon = Heroicon::OutlinedBanknotes;

    protected static string|UnitEnum|null $navigationGroup = 'Keuangan';

    protected static ?string $navigationLabel = 'Payout Mitra';

    protected static ?string $modelLabel = 'Pengajuan Payout';

    protected static ?string $pluralModelLabel = 'Pengajuan Payout';

    public static function canCreate(): bool
    {
        return false;
    }

    public static function canEdit(Model $record): bool
    {
        return false;
    }

    public static function canDelete(Model $record): bool
    {
        return false;
    }

    public static function getEloquentQuery(): Builder
    {
        return parent::getEloquentQuery()
            ->with(['technicianProfile.user']);
    }

    public static function table(Table $table): Table
    {
        return $table
            ->defaultSort('id', 'desc')
            ->columns([
                TextColumn::make('payout_number')
                    ->label('No. Payout')
                    ->copyable()
                    ->searchable()
                    ->sortable(),
                TextColumn::make('technicianProfile.user.name')
                    ->label('Mitra')
                    ->description(fn (TechnicianPayoutRequest $record): string => (string) ($record->technicianProfile?->business_name ?? ''))
                    ->searchable(),
                TextColumn::make('amount')
                    ->label('Nominal')
                    ->formatStateUsing(fn (?int $state): string => $state !== null ? 'Rp'.number_format($state, 0, ',', '.') : '-')
                    ->sortable(),
                TextColumn::make('bank_name')
                    ->label('Bank / E-Wallet')
                    ->description(fn (TechnicianPayoutRequest $record): string => $record->account_number.' — '.$record->account_holder_name)
                    ->searchable(),
                TextColumn::make('status')
                    ->label('Status')
                    ->badge()
                    ->color(fn (string $state): string => match ($state) {
                        'paid' => 'success',
                        'approved' => 'info',
                        'pending' => 'warning',
                        'rejected', 'cancelled' => 'danger',
                        default => 'gray',
                    }),
                TextColumn::make('transfer_reference')
                    ->label('Ref. Transfer')
                    ->copyable()
                    ->placeholder('-'),
                TextColumn::make('created_at')
                    ->label('Diajukan')
                    ->dateTime()
                    ->sortable(),
            ])
            ->filters([
                SelectFilter::make('status')
                    ->label('Status')
                    ->options([
                        'pending' => 'Pending',
                        'approved' => 'Approved',
                        'paid' => 'Paid',
                        'rejected' => 'Rejected',
                        'cancelled' => 'Cancelled',
                    ]),
            ])
            ->headerActions([])
            ->recordActions([
                Action::make('approve')
                    ->label('Setujui')
                    ->color('info')
                    ->visible(fn (TechnicianPayoutRequest $record): bool => $record->status === 'pending')
                    ->schema([
                        Textarea::make('admin_notes')
                            ->label('Catatan Admin (opsional)')
                            ->maxLength(500),
                    ])
                    ->action(function (TechnicianPayoutRequest $record, array $data): void {
                        try {
                            app(TechnicianLedgerService::class)->approvePayoutRequest(
                                payout: $record,
                                adminId: (int) auth('admin')->id(),
                                adminNotes: $data['admin_notes'] ?? null,
                            );

                            Notification::make()
                                ->title('Pengajuan payout disetujui.')
                                ->success()
                                ->send();
                        } catch (ValidationException $e) {
                            Notification::make()
                                ->title(collect($e->errors())->flatten()->first() ?? 'Gagal menyetujui payout.')
                                ->danger()
                                ->send();
                        }
                    }),
                Action::make('markPaid')
                    ->label('Tandai Dibayar')
                    ->color('success')
                    ->visible(fn (TechnicianPayoutRequest $record): bool => in_array($record->status, ['pending', 'approved'], true))
                    ->schema([
                        TextInput::make('transfer_reference')
                            ->label('Nomor Referensi Transfer')
                            ->required()
                            ->maxLength(100),
                        Textarea::make('admin_notes')
                            ->label('Catatan Admin (opsional)')
                            ->maxLength(500),
                    ])
                    ->action(function (TechnicianPayoutRequest $record, array $data): void {
                        try {
                            app(TechnicianLedgerService::class)->markPayoutPaid(
                                payout: $record,
                                adminId: (int) auth('admin')->id(),
                                transferReference: (string) $data['transfer_reference'],
                                adminNotes: $data['admin_notes'] ?? null,
                            );

                            Notification::make()
                                ->title('Payout ditandai sudah dibayar.')
                                ->success()
                                ->send();
                        } catch (ValidationException $e) {
                            Notification::make()
                                ->title(collect($e->errors())->flatten()->first() ?? 'Gagal menandai payout.')
                                ->danger()
                                ->send();
                        }
                    }),
                Action::make('reject')
                    ->label('Tolak')
                    ->color('danger')
                    ->requiresConfirmation()
                    ->visible(fn (TechnicianPayoutRequest $record): bool => in_array($record->status, ['pending', 'approved'], true))
                    ->schema([
                        Textarea::make('admin_notes')
                            ->label('Alasan Penolakan')
                            ->required()
                            ->maxLength(500),
                    ])
                    ->action(function (TechnicianPayoutRequest $record, array $data): void {
                        try {
                            app(TechnicianLedgerService::class)->rejectPayoutRequest(
                                payout: $record,
                                adminId: (int) auth('admin')->id(),
                                adminNotes: (string) $data['admin_notes'],
                            );

                            Notification::make()
                                ->title('Pengajuan payout ditolak dan saldo dikembalikan.')
                                ->success()
                                ->send();
                        } catch (ValidationException $e) {
                            Notification::make()
                                ->title(collect($e->errors())->flatten()->first() ?? 'Gagal menolak payout.')
                                ->danger()
                                ->send();
                        }
                    }),
            ])
            ->toolbarActions([]);
    }

    public static function getPages(): array
    {
        return [
            'index' => ListTechnicianPayoutRequests::route('/'),
        ];
    }
}