<?php

namespace App\Filament\Resources\TechnicianProfiles\Schemas;

use Filament\Forms\Components\DateTimePicker;
use Filament\Forms\Components\Select;
use Filament\Forms\Components\Textarea;
use Filament\Forms\Components\TextInput;
use Filament\Forms\Components\Toggle;
use Filament\Schemas\Schema;

class TechnicianProfileForm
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
                Select::make('user_id')
                    ->label('Akun Mitra')
                    ->relationship('user', 'name')
                    ->searchable()
                    ->preload()
                    ->required(),
                TextInput::make('business_name')
                    ->label('Nama Usaha / Tim')
                    ->maxLength(120),
                Textarea::make('bio')
                    ->label('Bio / Pengalaman')
                    ->columnSpanFull(),
                Select::make('verification_status')
                    ->label('Status Verifikasi')
                    ->options([
                        'pending' => 'Menunggu Verifikasi',
                        'verified' => 'Terverifikasi',
                        'rejected' => 'Ditolak',
                        'suspended' => 'Ditangguhkan',
                    ])
                    ->required()
                    ->default('pending'),
                Textarea::make('verification_notes')
                    ->label('Catatan Verifikasi')
                    ->columnSpanFull(),
                DateTimePicker::make('verified_at')
                    ->label('Waktu Verifikasi')
                    ->disabled()
                    ->dehydrated(false),
                TextInput::make('verified_by')
                    ->label('Admin Verifikator ID')
                    ->disabled()
                    ->dehydrated(false),
                Toggle::make('is_online')
                    ->label('Sedang Online')
                    ->default(false),
                Toggle::make('accepts_sos')
                    ->label('Terima Order SOS')
                    ->default(false),
                TextInput::make('service_radius_m')
                    ->label('Radius Layanan')
                    ->suffix('meter')
                    ->required()
                    ->numeric()
                    ->minValue(1000)
                    ->maxValue(50000)
                    ->default(10000),
                TextInput::make('region_code')
                    ->label('Kode Wilayah')
                    ->required()
                    ->default('ID-SN-MKS')
                    ->maxLength(16),
                TextInput::make('rating_avg')
                    ->label('Rata-rata Rating')
                    ->disabled()
                    ->dehydrated(false),
                TextInput::make('completed_jobs_count')
                    ->label('Order Selesai')
                    ->disabled()
                    ->dehydrated(false),
            ]);
    }
}
