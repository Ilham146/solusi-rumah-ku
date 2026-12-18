<?php

namespace App\Filament\Resources\Bookings\RelationManagers;

use App\Models\BookingPhoto;
use App\Modules\Media\Services\PrivateMediaService;
use Filament\Actions\Action;
use Filament\Resources\RelationManagers\RelationManager;
use Filament\Tables\Columns\TextColumn;
use Filament\Tables\Table;

class PhotosRelationManager extends RelationManager
{
    protected static string $relationship = 'photos';

    protected static ?string $title = 'Foto Bukti Kerja';

    public function isReadOnly(): bool
    {
        return true;
    }

    public function table(Table $table): Table
    {
        return $table
            ->defaultSort('id', 'desc')
            ->columns([
                TextColumn::make('photo_type')
                    ->label('Tipe')
                    ->badge()
                    ->formatStateUsing(fn (string $state): string => PrivateMediaService::PHOTO_TYPE_LABELS[$state] ?? $state)
                    ->color(fn (string $state): string => match ($state) {
                        'problem' => 'warning',
                        'before' => 'gray',
                        'progress' => 'info',
                        'after' => 'success',
                        default => 'gray',
                    }),
                TextColumn::make('uploader.name')
                    ->label('Diunggah Oleh')
                    ->placeholder('-'),
                TextColumn::make('mime_type')
                    ->label('Format')
                    ->placeholder('-'),
                TextColumn::make('file_size_bytes')
                    ->label('Ukuran')
                    ->formatStateUsing(fn (?int $state): string => $state !== null ? number_format($state / 1024, 1, ',', '.').' KB' : '-'),
                TextColumn::make('caption')
                    ->label('Catatan')
                    ->placeholder('-')
                    ->limit(50),
                TextColumn::make('created_at')
                    ->label('Waktu Unggah')
                    ->dateTime()
                    ->sortable(),
            ])
            ->headerActions([])
            ->recordActions([
                Action::make('preview')
                    ->label('Lihat Foto')
                    ->url(
                        fn (BookingPhoto $record): string => route('admin.media.booking-photos.show', ['photo' => $record->public_id], absolute: false),
                        shouldOpenInNewTab: true,
                    ),
            ])
            ->toolbarActions([]);
    }
}