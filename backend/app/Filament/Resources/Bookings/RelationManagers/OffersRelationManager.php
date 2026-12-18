<?php

namespace App\Filament\Resources\Bookings\RelationManagers;

use Filament\Resources\RelationManagers\RelationManager;
use Filament\Tables\Columns\TextColumn;
use Filament\Tables\Table;

class OffersRelationManager extends RelationManager
{
    protected static string $relationship = 'offers';

    protected static ?string $title = 'Penawaran Teknisi';

    public function isReadOnly(): bool
    {
        return true;
    }

    public function table(Table $table): Table
    {
        return $table
            ->defaultSort('id', 'desc')
            ->columns([
                TextColumn::make('technicianProfile.user.name')
                    ->label('Teknisi')
                    ->placeholder('-'),
                TextColumn::make('technicianProfile.business_name')
                    ->label('Usaha')
                    ->placeholder('-'),
                TextColumn::make('status')
                    ->label('Status')
                    ->badge()
                    ->color(fn (string $state): string => match ($state) {
                        'accepted' => 'success',
                        'sent' => 'warning',
                        'rejected', 'expired', 'cancelled' => 'danger',
                        default => 'gray',
                    }),
                TextColumn::make('distance_meters')
                    ->label('Jarak')
                    ->suffix(' m')
                    ->numeric(),
                TextColumn::make('offered_visit_fee')
                    ->label('Biaya Kunjungan')
                    ->formatStateUsing(fn (?int $state): string => $state !== null ? 'Rp'.number_format($state, 0, ',', '.') : '-'),
                TextColumn::make('expires_at')
                    ->label('Kedaluwarsa')
                    ->dateTime()
                    ->sortable(),
                TextColumn::make('responded_at')
                    ->label('Direspons')
                    ->dateTime()
                    ->placeholder('-'),
                TextColumn::make('rejection_reason')
                    ->label('Catatan')
                    ->placeholder('-')
                    ->limit(60),
            ])
            ->headerActions([])
            ->recordActions([])
            ->toolbarActions([]);
    }
}