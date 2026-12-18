<?php

namespace App\Filament\Resources\TechnicianProfiles\Tables;

use App\Models\TechnicianProfile;
use Filament\Actions\Action;
use Filament\Actions\BulkActionGroup;
use Filament\Actions\DeleteBulkAction;
use Filament\Actions\EditAction;
use Filament\Actions\ForceDeleteBulkAction;
use Filament\Actions\RestoreBulkAction;
use Filament\Forms\Components\Textarea;
use Filament\Tables\Columns\IconColumn;
use Filament\Tables\Columns\TextColumn;
use Filament\Tables\Filters\SelectFilter;
use Filament\Tables\Filters\TernaryFilter;
use Filament\Tables\Filters\TrashedFilter;
use Filament\Tables\Table;

class TechnicianProfilesTable
{
    public static function configure(Table $table): Table
    {
        return $table
            ->columns([
                TextColumn::make('user.name')
                    ->label('Nama Teknisi')
                    ->searchable()
                    ->sortable(),
                TextColumn::make('business_name')
                    ->label('Usaha')
                    ->searchable(),
                TextColumn::make('verification_status')
                    ->label('Verifikasi')
                    ->badge()
                    ->color(fn (string $state): string => match ($state) {
                        'verified' => 'success',
                        'pending' => 'warning',
                        'rejected', 'suspended' => 'danger',
                        default => 'gray',
                    }),
                IconColumn::make('is_online')
                    ->label('Online')
                    ->boolean(),
                IconColumn::make('accepts_sos')
                    ->label('SOS')
                    ->boolean(),
                TextColumn::make('service_radius_m')
                    ->label('Radius')
                    ->suffix(' m')
                    ->numeric()
                    ->sortable(),
                TextColumn::make('rating_avg')
                    ->label('Rating')
                    ->numeric(decimalPlaces: 2)
                    ->sortable(),
                TextColumn::make('completed_jobs_count')
                    ->label('Selesai')
                    ->numeric()
                    ->sortable(),
                TextColumn::make('region_code')
                    ->label('Wilayah')
                    ->toggleable(isToggledHiddenByDefault: true),
                TextColumn::make('verified_at')
                    ->dateTime()
                    ->sortable()
                    ->toggleable(isToggledHiddenByDefault: true),
                TextColumn::make('deleted_at')
                    ->dateTime()
                    ->sortable()
                    ->toggleable(isToggledHiddenByDefault: true),
            ])
            ->filters([
                SelectFilter::make('verification_status')
                    ->label('Status Verifikasi')
                    ->options([
                        'pending' => 'Menunggu Verifikasi',
                        'verified' => 'Terverifikasi',
                        'rejected' => 'Ditolak',
                        'suspended' => 'Ditangguhkan',
                    ]),
                TernaryFilter::make('is_online')->label('Online'),
                TernaryFilter::make('accepts_sos')->label('Terima SOS'),
                TrashedFilter::make(),
            ])
            ->recordActions([
                Action::make('approve')
                    ->label('Setujui')
                    ->color('success')
                    ->requiresConfirmation()
                    ->visible(fn (TechnicianProfile $record): bool => $record->verification_status !== 'verified')
                    ->action(function (TechnicianProfile $record): void {
                        $record->forceFill([
                            'verification_status' => 'verified',
                            'verified_at' => now(),
                            'verified_by' => auth('admin')->id(),
                        ])->save();
                    })
                    ->successNotificationTitle('Teknisi berhasil diverifikasi.'),
                Action::make('reject')
                    ->label('Tolak')
                    ->color('danger')
                    ->visible(fn (TechnicianProfile $record): bool => $record->verification_status !== 'rejected')
                    ->schema([
                        Textarea::make('verification_notes')
                            ->label('Alasan Penolakan')
                            ->required()
                            ->maxLength(1000),
                    ])
                    ->action(function (TechnicianProfile $record, array $data): void {
                        $record->forceFill([
                            'verification_status' => 'rejected',
                            'verification_notes' => $data['verification_notes'],
                            'verified_at' => null,
                            'verified_by' => auth('admin')->id(),
                            'is_online' => false,
                        ])->save();
                    })
                    ->successNotificationTitle('Verifikasi teknisi ditolak.'),
                Action::make('suspend')
                    ->label('Tangguhkan')
                    ->color('warning')
                    ->visible(fn (TechnicianProfile $record): bool => $record->verification_status === 'verified')
                    ->schema([
                        Textarea::make('verification_notes')
                            ->label('Alasan Penangguhan')
                            ->required()
                            ->maxLength(1000),
                    ])
                    ->action(function (TechnicianProfile $record, array $data): void {
                        $record->forceFill([
                            'verification_status' => 'suspended',
                            'verification_notes' => $data['verification_notes'],
                            'verified_by' => auth('admin')->id(),
                            'is_online' => false,
                        ])->save();
                    })
                    ->successNotificationTitle('Akun teknisi ditangguhkan.'),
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
