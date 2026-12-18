<?php

namespace App\Filament\Resources\Bookings\RelationManagers;

use App\Modules\Bookings\Enums\BookingStatus;
use Filament\Resources\RelationManagers\RelationManager;
use Filament\Tables\Columns\TextColumn;
use Filament\Tables\Table;

class StatusHistoriesRelationManager extends RelationManager
{
    protected static string $relationship = 'statusHistories';

    protected static ?string $title = 'Riwayat Status';

    public function isReadOnly(): bool
    {
        return true;
    }

    public function table(Table $table): Table
    {
        return $table
            ->defaultSort('id', 'asc')
            ->columns([
                TextColumn::make('created_at')
                    ->label('Waktu')
                    ->dateTime()
                    ->sortable(),
                TextColumn::make('from_status')
                    ->label('Dari')
                    ->badge()
                    ->formatStateUsing(fn (?string $state): string => $state !== null
                        ? (BookingStatus::tryFrom($state)?->label() ?? $state)
                        : 'Awal')
                    ->color(fn (?string $state): string => $state !== null
                        ? (BookingStatus::tryFrom($state)?->color() ?? 'gray')
                        : 'gray'),
                TextColumn::make('to_status')
                    ->label('Ke')
                    ->badge()
                    ->formatStateUsing(fn (string $state): string => BookingStatus::tryFrom($state)?->label() ?? $state)
                    ->color(fn (string $state): string => BookingStatus::tryFrom($state)?->color() ?? 'gray'),
                TextColumn::make('actor_type')
                    ->label('Aktor')
                    ->badge(),
                TextColumn::make('actor_id')
                    ->label('Aktor ID')
                    ->placeholder('-'),
                TextColumn::make('note')
                    ->label('Catatan')
                    ->placeholder('-')
                    ->wrap(),
            ])
            ->headerActions([])
            ->recordActions([])
            ->toolbarActions([]);
    }
}