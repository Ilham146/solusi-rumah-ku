<?php

namespace App\Filament\Resources\ServicePricingRules;

use App\Filament\Resources\ServicePricingRules\Pages\CreateServicePricingRule;
use App\Filament\Resources\ServicePricingRules\Pages\EditServicePricingRule;
use App\Filament\Resources\ServicePricingRules\Pages\ListServicePricingRules;
use App\Models\ServicePricingRule;
use BackedEnum;
use Filament\Actions\DeleteAction;
use Filament\Actions\EditAction;
use Filament\Forms\Components\DateTimePicker;
use Filament\Forms\Components\Select;
use Filament\Forms\Components\TextInput;
use Filament\Forms\Components\Toggle;
use Filament\Resources\Resource;
use Filament\Schemas\Schema;
use Filament\Support\Icons\Heroicon;
use Filament\Tables\Columns\IconColumn;
use Filament\Tables\Columns\TextColumn;
use Filament\Tables\Filters\SelectFilter;
use Filament\Tables\Filters\TernaryFilter;
use Filament\Tables\Table;
use Illuminate\Database\Eloquent\Builder;
use UnitEnum;

class ServicePricingRuleResource extends Resource
{
    protected static ?string $model = ServicePricingRule::class;

    protected static string|BackedEnum|null $navigationIcon = Heroicon::OutlinedAdjustmentsHorizontal;

    protected static string|UnitEnum|null $navigationGroup = 'Keuangan';

    protected static ?string $navigationLabel = 'Tarif Jarak';

    protected static ?string $modelLabel = 'Aturan Tarif Jarak';

    protected static ?string $pluralModelLabel = 'Aturan Tarif Jarak';

    public static function getEloquentQuery(): Builder
    {
        return parent::getEloquentQuery()
            ->with(['serviceCategory' => fn ($query) => $query->withTrashed()]);
    }

    public static function form(Schema $schema): Schema
    {
        return $schema
            ->columns(2)
            ->components([
                TextInput::make('region_code')
                    ->label('Kode Wilayah')
                    ->default('ID-SN-MKS')
                    ->required()
                    ->maxLength(16)
                    ->helperText('Contoh: ID-SN-MKS untuk Makassar.'),
                Select::make('service_category_id')
                    ->label('Kategori Layanan')
                    ->relationship('serviceCategory', 'name')
                    ->searchable()
                    ->preload()
                    ->nullable()
                    ->placeholder('Semua kategori (aturan default wilayah)')
                    ->helperText('Kosongkan agar berlaku sebagai tarif dasar wilayah.'),
                TextInput::make('base_visit_fee')
                    ->label('Biaya Kunjungan Dasar')
                    ->prefix('Rp')
                    ->numeric()
                    ->integer()
                    ->minValue(0)
                    ->default(20000)
                    ->required(),
                TextInput::make('max_visit_fee')
                    ->label('Batas Atas Biaya Kunjungan')
                    ->prefix('Rp')
                    ->numeric()
                    ->integer()
                    ->minValue(0)
                    ->gte('base_visit_fee')
                    ->default(100000)
                    ->required()
                    ->helperText('Minimal sama dengan biaya kunjungan dasar.'),
                TextInput::make('base_distance_m')
                    ->label('Jarak Dasar')
                    ->suffix('meter')
                    ->numeric()
                    ->integer()
                    ->minValue(0)
                    ->default(3000)
                    ->required()
                    ->helperText('Jarak yang sudah termasuk dalam biaya dasar.'),
                TextInput::make('per_km_fee')
                    ->label('Tarif Tambahan per Km')
                    ->prefix('Rp')
                    ->numeric()
                    ->integer()
                    ->minValue(0)
                    ->default(5000)
                    ->required(),
                TextInput::make('road_distance_factor')
                    ->label('Faktor Jarak Jalan')
                    ->numeric()
                    ->step('0.01')
                    ->minValue(1)
                    ->maxValue(2.5)
                    ->default(1.30)
                    ->required()
                    ->helperText('Rentang 1.00 - 2.50 untuk estimasi jarak jalan.'),
                TextInput::make('max_service_radius_m')
                    ->label('Radius Layanan Maksimal')
                    ->suffix('meter')
                    ->numeric()
                    ->integer()
                    ->minValue(1000)
                    ->default(20000)
                    ->required(),
                TextInput::make('rounding_step')
                    ->label('Kelipatan Pembulatan')
                    ->prefix('Rp')
                    ->numeric()
                    ->integer()
                    ->minValue(1)
                    ->default(1000)
                    ->required()
                    ->helperText('Pembulatan biaya kunjungan ke atas.'),
                DateTimePicker::make('effective_from')
                    ->label('Berlaku Mulai')
                    ->seconds(false)
                    ->default(fn () => now())
                    ->required(),
                Toggle::make('is_active')
                    ->label('Aktif')
                    ->default(true)
                    ->inline(false)
                    ->helperText('Hanya aturan aktif yang dipakai estimasi & dispatch.'),
            ]);
    }

    public static function table(Table $table): Table
    {
        return $table
            ->defaultSort('effective_from', 'desc')
            ->columns([
                TextColumn::make('region_code')
                    ->label('Wilayah')
                    ->badge()
                    ->searchable()
                    ->sortable(),
                TextColumn::make('serviceCategory.name')
                    ->label('Kategori')
                    ->default('Semua Kategori (Default)')
                    ->formatStateUsing(fn (?string $state, ServicePricingRule $record): string => $record->service_category_id === null
                        ? 'Semua Kategori (Default)'
                        : ($state ?? "Kategori #{$record->service_category_id}")),
                TextColumn::make('base_visit_fee')
                    ->label('Biaya Dasar')
                    ->formatStateUsing(fn (?int $state): string => $state !== null ? 'Rp'.number_format($state, 0, ',', '.') : '-')
                    ->description(fn (ServicePricingRule $record): string => 's.d. '.number_format((int) $record->base_distance_m, 0, ',', '.').' m')
                    ->sortable(),
                TextColumn::make('per_km_fee')
                    ->label('Per Km')
                    ->formatStateUsing(fn (?int $state): string => $state !== null ? 'Rp'.number_format($state, 0, ',', '.') : '-')
                    ->description(fn (ServicePricingRule $record): string => 'Maks Rp'.number_format((int) $record->max_visit_fee, 0, ',', '.'))
                    ->sortable(),
                TextColumn::make('road_distance_factor')
                    ->label('Faktor Jalan')
                    ->formatStateUsing(fn (mixed $state): string => $state !== null ? number_format((float) $state, 2, '.', '').'x' : '-'),
                TextColumn::make('max_service_radius_m')
                    ->label('Radius Maks')
                    ->formatStateUsing(fn (?int $state): string => $state !== null ? number_format($state / 1000, 1, ',', '.').' km' : '-')
                    ->sortable(),
                IconColumn::make('is_active')
                    ->label('Aktif')
                    ->boolean()
                    ->sortable(),
                TextColumn::make('effective_from')
                    ->label('Berlaku Mulai')
                    ->dateTime()
                    ->sortable(),
            ])
            ->filters([
                SelectFilter::make('region_code')
                    ->label('Wilayah')
                    ->options(fn (): array => ServicePricingRule::query()
                        ->distinct()
                        ->orderBy('region_code')
                        ->pluck('region_code', 'region_code')
                        ->all()),
                TernaryFilter::make('is_active')
                    ->label('Status Aktif')
                    ->trueLabel('Aktif')
                    ->falseLabel('Nonaktif'),
            ])
            ->recordActions([
                EditAction::make(),
                DeleteAction::make(),
            ]);
    }

    public static function getPages(): array
    {
        return [
            'index' => ListServicePricingRules::route('/'),
            'create' => CreateServicePricingRule::route('/create'),
            'edit' => EditServicePricingRule::route('/{record}/edit'),
        ];
    }
}