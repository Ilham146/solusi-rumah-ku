<?php

namespace App\Filament\Resources\TechnicianProfiles\RelationManagers;

use App\Models\BookingReview;
use App\Modules\Reviews\Services\BookingReviewService;
use Filament\Actions\Action;
use Filament\Forms\Components\Textarea;
use Filament\Resources\RelationManagers\RelationManager;
use Filament\Tables\Columns\IconColumn;
use Filament\Tables\Columns\TextColumn;
use Filament\Tables\Table;

class ReviewsRelationManager extends RelationManager
{
    protected static string $relationship = 'reviews';

    protected static ?string $title = 'Ulasan Pelanggan';

    public function isReadOnly(): bool
    {
        return false;
    }

    public function table(Table $table): Table
    {
        return $table
            ->defaultSort('id', 'desc')
            ->columns([
                TextColumn::make('booking.booking_code')
                    ->label('Booking')
                    ->placeholder('-'),
                TextColumn::make('customer.name')
                    ->label('Pelanggan')
                    ->placeholder('-'),
                TextColumn::make('rating')
                    ->label('Rating')
                    ->badge()
                    ->formatStateUsing(fn (int $state): string => "{$state} / 5")
                    ->color(fn (int $state): string => match (true) {
                        $state >= 4 => 'success',
                        $state === 3 => 'warning',
                        default => 'danger',
                    }),
                TextColumn::make('comment')
                    ->label('Komentar')
                    ->placeholder('-')
                    ->limit(60),
                IconColumn::make('is_visible')
                    ->label('Tampil')
                    ->boolean(),
                TextColumn::make('moderation_note')
                    ->label('Catatan Moderasi')
                    ->placeholder('-')
                    ->limit(40),
                TextColumn::make('created_at')
                    ->label('Tanggal')
                    ->dateTime()
                    ->sortable(),
            ])
            ->headerActions([])
            ->recordActions([
                Action::make('hide')
                    ->label('Sembunyikan')
                    ->color('danger')
                    ->visible(fn (BookingReview $record): bool => $record->is_visible)
                    ->schema([
                        Textarea::make('moderation_note')
                            ->label('Alasan Moderasi')
                            ->required()
                            ->maxLength(500),
                    ])
                    ->action(function (BookingReview $record, array $data): void {
                        app(BookingReviewService::class)->setVisibility(
                            review: $record,
                            visible: false,
                            adminId: auth('admin')->id(),
                            note: $data['moderation_note'],
                        );
                    })
                    ->successNotificationTitle('Ulasan disembunyikan dan rating diperbarui.'),
                Action::make('show')
                    ->label('Tampilkan')
                    ->color('success')
                    ->requiresConfirmation()
                    ->visible(fn (BookingReview $record): bool => ! $record->is_visible)
                    ->action(function (BookingReview $record): void {
                        app(BookingReviewService::class)->setVisibility(
                            review: $record,
                            visible: true,
                            adminId: auth('admin')->id(),
                            note: null,
                        );
                    })
                    ->successNotificationTitle('Ulasan ditampilkan kembali dan rating diperbarui.'),
            ])
            ->toolbarActions([]);
    }
}