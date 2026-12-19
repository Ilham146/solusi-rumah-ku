<?php

namespace App\Filament\Resources\TechnicianProfiles\RelationManagers;

use Filament\Resources\RelationManagers\RelationManager;
use Filament\Tables\Columns\TextColumn;
use Filament\Tables\Filters\SelectFilter;
use Filament\Tables\Table;

class LedgerEntriesRelationManager extends RelationManager
{
    protected static string $relationship = 'ledgerEntries';

    protected static ?string $title = 'Ledger & Komisi';

    public function isReadOnly(): bool
    {
        return true;
    }

    public function table(Table $table): Table
    {
        return $table
            ->defaultSort('id', 'desc')
            ->columns([
                TextColumn::make('created_at')
                    ->label('Waktu')
                    ->dateTime()
                    ->sortable(),
                TextColumn::make('entry_type')
                    ->label('Tipe')
                    ->badge()
                    ->color(fn (string $state): string => match ($state) {
                        'earning_credit', 'payout_refund' => 'success',
                        'commission_debit', 'payout_reserve' => 'warning',
                        'refund_reversal' => 'danger',
                        default => 'gray',
                    }),
                TextColumn::make('direction')
                    ->label('Arah')
                    ->badge()
                    ->color(fn (string $state): string => $state === 'credit' ? 'success' : 'danger'),
                TextColumn::make('gross_amount')
                    ->label('Bruto')
                    ->formatStateUsing(fn (?int $state): string => $state !== null ? 'Rp'.number_format($state, 0, ',', '.') : '-'),
                TextColumn::make('commission_rate_bps')
                    ->label('Tarif')
                    ->formatStateUsing(fn (?int $state): string => $state !== null ? rtrim(rtrim(number_format($state / 100, 2, '.', ''), '0'), '.').'%' : '-'),
                TextColumn::make('commission_amount')
                    ->label('Komisi')
                    ->formatStateUsing(fn (?int $state): string => $state !== null ? 'Rp'.number_format($state, 0, ',', '.') : '-'),
                TextColumn::make('delta_amount')
                    ->label('Mutasi')
                    ->color(fn (?int $state): string => ($state ?? 0) >= 0 ? 'success' : 'danger')
                    ->formatStateUsing(fn (?int $state): string => $state === null
                        ? '-'
                        : ($state >= 0 ? '+Rp' : '-Rp').number_format(abs($state), 0, ',', '.')),
                TextColumn::make('balance_after')
                    ->label('Saldo Akhir')
                    ->formatStateUsing(fn (?int $state): string => $state === null
                        ? '-'
                        : ($state < 0 ? '-Rp' : 'Rp').number_format(abs($state), 0, ',', '.')),
                TextColumn::make('description')
                    ->label('Keterangan')
                    ->wrap(),
            ])
            ->filters([
                SelectFilter::make('entry_type')
                    ->label('Tipe Entri')
                    ->options([
                        'earning_credit' => 'Earning Credit',
                        'commission_debit' => 'Commission Debit',
                        'refund_reversal' => 'Refund Reversal',
                        'payout_reserve' => 'Payout Reserve',
                        'payout_refund' => 'Payout Refund',
                        'manual_adjustment' => 'Manual Adjustment',
                    ]),
            ])
            ->headerActions([])
            ->recordActions([])
            ->toolbarActions([]);
    }
}