<?php

namespace App\Filament\Resources\Bookings\Schemas;

use App\Models\TechnicianProfile;
use App\Modules\Bookings\Enums\BookingStatus;
use Filament\Forms\Components\DateTimePicker;
use Filament\Forms\Components\Select;
use Filament\Forms\Components\Textarea;
use Filament\Forms\Components\TextInput;
use Filament\Forms\Components\Toggle;
use Filament\Schemas\Schema;

class BookingForm
{
    public static function configure(Schema $schema): Schema
    {
        return $schema
            ->components([
                TextInput::make('booking_code')
                    ->label('Kode Booking')
                    ->disabled()
                    ->dehydrated(false),
                TextInput::make('public_id')
                    ->label('Public ID')
                    ->disabled()
                    ->dehydrated(false),
                Select::make('status')
                    ->label('Status')
                    ->options(
                        collect(BookingStatus::cases())
                            ->mapWithKeys(fn (BookingStatus $status): array => [$status->value => $status->label()])
                            ->all()
                    )
                    ->disabled()
                    ->dehydrated(false),
                Toggle::make('is_emergency')
                    ->label('Pesanan SOS Rumah')
                    ->disabled()
                    ->dehydrated(false),
                Select::make('customer_id')
                    ->label('Pelanggan')
                    ->relationship('customer', 'name')
                    ->disabled()
                    ->dehydrated(false),
                Select::make('service_id')
                    ->label('Layanan')
                    ->relationship('service', 'name')
                    ->disabled()
                    ->dehydrated(false),
                Select::make('home_id')
                    ->label('Rumah')
                    ->relationship('home', 'name')
                    ->disabled()
                    ->dehydrated(false),
                Select::make('home_address_id')
                    ->label('Alamat')
                    ->relationship('homeAddress', 'label')
                    ->disabled()
                    ->dehydrated(false),
                Select::make('technician_profile_id')
                    ->label('Teknisi Ditugaskan')
                    ->relationship('technicianProfile', 'business_name')
                    ->getOptionLabelFromRecordUsing(
                        fn (TechnicianProfile $record): string => trim(
                            ($record->user?->name ?? 'Teknisi')
                            .($record->business_name ? " - {$record->business_name}" : '')
                        )
                    )
                    ->disabled()
                    ->dehydrated(false),
                TextInput::make('timezone')
                    ->label('Zona Waktu')
                    ->disabled()
                    ->dehydrated(false),
                DateTimePicker::make('scheduled_at')
                    ->label('Jadwal Kunjungan'),
                Textarea::make('problem_description')
                    ->label('Deskripsi Masalah')
                    ->required()
                    ->maxLength(2000)
                    ->columnSpanFull(),
                TextInput::make('base_service_fee')
                    ->label('Tarif Layanan Dasar')
                    ->prefix('Rp')
                    ->numeric()
                    ->disabled()
                    ->dehydrated(false),
                TextInput::make('visit_fee')
                    ->label('Biaya Kunjungan')
                    ->prefix('Rp')
                    ->numeric()
                    ->disabled()
                    ->dehydrated(false),
                TextInput::make('distance_meters')
                    ->label('Jarak Lurus')
                    ->suffix('meter')
                    ->numeric()
                    ->disabled()
                    ->dehydrated(false),
                TextInput::make('total_estimated_fee')
                    ->label('Estimasi Total')
                    ->prefix('Rp')
                    ->numeric()
                    ->disabled()
                    ->dehydrated(false),
                TextInput::make('final_fee')
                    ->label('Biaya Akhir')
                    ->prefix('Rp')
                    ->numeric()
                    ->minValue(0),
                TextInput::make('currency')
                    ->label('Mata Uang')
                    ->disabled()
                    ->dehydrated(false),
                DateTimePicker::make('safety_disclaimer_accepted_at')
                    ->label('Persetujuan Disclaimer SOS')
                    ->disabled()
                    ->dehydrated(false),
                DateTimePicker::make('accepted_at')
                    ->label('Diterima Pada')
                    ->disabled()
                    ->dehydrated(false),
                DateTimePicker::make('started_at')
                    ->label('Mulai Dikerjakan')
                    ->disabled()
                    ->dehydrated(false),
                DateTimePicker::make('completed_at')
                    ->label('Selesai Pada')
                    ->disabled()
                    ->dehydrated(false),
                DateTimePicker::make('cancelled_at')
                    ->label('Dibatalkan Pada')
                    ->disabled()
                    ->dehydrated(false),
                TextInput::make('cancelled_by_type')
                    ->label('Dibatalkan Oleh')
                    ->disabled()
                    ->dehydrated(false),
                Textarea::make('cancellation_reason')
                    ->label('Alasan Pembatalan')
                    ->disabled()
                    ->dehydrated(false)
                    ->columnSpanFull(),
            ]);
    }
}