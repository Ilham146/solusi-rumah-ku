<?php

namespace App\Filament\Resources\Services\Schemas;

use Filament\Forms\Components\DateTimePicker;
use Filament\Forms\Components\Repeater;
use Filament\Forms\Components\Select;
use Filament\Forms\Components\Textarea;
use Filament\Forms\Components\TextInput;
use Filament\Forms\Components\Toggle;
use Filament\Schemas\Schema;

class ServiceForm
{
    public static function configure(Schema $schema): Schema
    {
        return $schema
            ->components([
                TextInput::make('public_id')
                    ->label('Public ID')
                    ->disabled()
                    ->dehydrated(false)
                    ->hiddenOn('create'),
                Select::make('service_category_id')
                    ->label('Kategori')
                    ->relationship('category', 'name')
                    ->searchable()
                    ->preload()
                    ->required(),
                TextInput::make('name')
                    ->label('Nama Layanan')
                    ->required()
                    ->maxLength(140),
                TextInput::make('slug')
                    ->label('Slug')
                    ->required()
                    ->maxLength(100)
                    ->unique(ignoreRecord: true)
                    ->helperText('Huruf kecil & tanda hubung, contoh: servis-ac.'),
                Textarea::make('description')
                    ->label('Deskripsi')
                    ->columnSpanFull(),
                Toggle::make('is_emergency')
                    ->label('Layanan Darurat (SOS Rumah)')
                    ->live()
                    ->default(false),
                Textarea::make('safety_disclaimer')
                    ->label('Disclaimer Keselamatan')
                    ->helperText('Wajib diisi jika Layanan Darurat (SOS Rumah) aktif.')
                    ->required(fn ($get): bool => (bool) $get('is_emergency'))
                    ->columnSpanFull(),
                TextInput::make('estimated_duration_min')
                    ->label('Estimasi Durasi')
                    ->suffix('menit')
                    ->required()
                    ->numeric()
                    ->minValue(15)
                    ->default(60),
                TextInput::make('sort_order')
                    ->label('Urutan Tampil')
                    ->required()
                    ->numeric()
                    ->minValue(0)
                    ->default(0),
                Toggle::make('is_active')
                    ->label('Aktif')
                    ->default(true),
                Repeater::make('pricings')
                    ->label('Tarif per Wilayah')
                    ->relationship('pricings')
                    ->schema([
                        TextInput::make('region_code')
                            ->label('Kode Wilayah')
                            ->default('ID-SN-MKS')
                            ->required()
                            ->maxLength(16),
                        Select::make('pricing_model')
                            ->label('Model Tarif')
                            ->options([
                                'fixed_base' => 'Tarif Dasar Tetap',
                                'starting_from' => 'Mulai Dari',
                                'hourly' => 'Per Jam',
                            ])
                            ->default('fixed_base')
                            ->required(),
                        TextInput::make('base_price')
                            ->label('Harga Dasar (IDR)')
                            ->prefix('Rp')
                            ->numeric()
                            ->minValue(0)
                            ->required(),
                        TextInput::make('currency')
                            ->label('Mata Uang')
                            ->default('IDR')
                            ->required()
                            ->maxLength(3),
                        TextInput::make('unit_label')
                            ->label('Label Satuan')
                            ->default('per kunjungan')
                            ->required()
                            ->maxLength(40),
                        DateTimePicker::make('effective_from')
                            ->label('Berlaku Sejak')
                            ->default(fn () => now('Asia/Makassar'))
                            ->required(),
                        Toggle::make('is_active')
                            ->label('Aktif')
                            ->default(true),
                    ])
                    ->columns(2)
                    ->defaultItems(0)
                    ->addActionLabel('Tambah Tarif Wilayah')
                    ->collapsible()
                    ->columnSpanFull(),
            ]);
    }
}
