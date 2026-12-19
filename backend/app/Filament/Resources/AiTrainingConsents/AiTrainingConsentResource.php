<?php

namespace App\Filament\Resources\AiTrainingConsents;

use App\Filament\Resources\AiTrainingConsents\Pages\ListAiTrainingConsents;
use App\Models\AiTrainingConsent;
use BackedEnum;
use Filament\Resources\Resource;
use Filament\Support\Icons\Heroicon;
use Filament\Tables\Columns\TextColumn;
use Filament\Tables\Filters\SelectFilter;
use Filament\Tables\Filters\TernaryFilter;
use Filament\Tables\Table;
use Illuminate\Database\Eloquent\Builder;
use Illuminate\Database\Eloquent\Model;
use UnitEnum;

class AiTrainingConsentResource extends Resource
{
    protected static ?string $model = AiTrainingConsent::class;

    protected static string|BackedEnum|null $navigationIcon = Heroicon::OutlinedShieldCheck;

    protected static string|UnitEnum|null $navigationGroup = 'AI & Privasi';

    protected static ?string $navigationLabel = 'Izin Pelatihan AI';

    protected static ?string $modelLabel = 'Izin Pelatihan AI';

    protected static ?string $pluralModelLabel = 'Izin Pelatihan AI';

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
            ->with(['user:id,name']);
    }

    public static function table(Table $table): Table
    {
        return $table
            ->defaultSort('updated_at', 'desc')
            ->columns([
                TextColumn::make('user.name')
                    ->label('Pengguna')
                    ->description(fn (AiTrainingConsent $record): string => $record->source_type.' #'.$record->source_id)
                    ->searchable(),
                TextColumn::make('actor_role')
                    ->label('Peran')
                    ->badge()
                    ->formatStateUsing(fn (string $state): string => match ($state) {
                        'customer' => 'Pelanggan',
                        'technician' => 'Mitra Teknisi',
                        default => $state,
                    })
                    ->color(fn (string $state): string => match ($state) {
                        'customer' => 'info',
                        'technician' => 'warning',
                        default => 'gray',
                    }),
                TextColumn::make('consent_version')
                    ->label('Versi')
                    ->badge()
                    ->color('gray'),
                TextColumn::make('is_granted')
                    ->label('Status Izin')
                    ->badge()
                    ->formatStateUsing(fn (bool $state): string => $state ? 'Aktif' : 'Dicabut')
                    ->color(fn (bool $state): string => $state ? 'success' : 'danger'),
                TextColumn::make('granted_at')
                    ->label('Disetujui')
                    ->dateTime()
                    ->placeholder('-')
                    ->sortable(),
                TextColumn::make('revoked_at')
                    ->label('Dicabut')
                    ->dateTime()
                    ->placeholder('-')
                    ->sortable(),
                TextColumn::make('ip_address')
                    ->label('IP')
                    ->placeholder('-')
                    ->toggleable(isToggledHiddenByDefault: true),
                TextColumn::make('updated_at')
                    ->label('Diperbarui')
                    ->dateTime()
                    ->sortable(),
            ])
            ->filters([
                TernaryFilter::make('is_granted')
                    ->label('Status Izin')
                    ->trueLabel('Aktif')
                    ->falseLabel('Dicabut'),
                SelectFilter::make('actor_role')
                    ->label('Peran')
                    ->options([
                        'customer' => 'Pelanggan',
                        'technician' => 'Mitra Teknisi',
                    ]),
                SelectFilter::make('consent_version')
                    ->label('Versi Consent')
                    ->options([
                        AiTrainingConsent::CURRENT_VERSION => AiTrainingConsent::CURRENT_VERSION,
                    ]),
            ])
            ->headerActions([])
            ->recordActions([])
            ->toolbarActions([]);
    }

    public static function getPages(): array
    {
        return [
            'index' => ListAiTrainingConsents::route('/'),
        ];
    }
}