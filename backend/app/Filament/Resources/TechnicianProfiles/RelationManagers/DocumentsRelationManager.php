<?php

namespace App\Filament\Resources\TechnicianProfiles\RelationManagers;

use App\Models\TechnicianDocument;
use App\Modules\Media\Services\PrivateMediaService;
use Filament\Actions\Action;
use Filament\Forms\Components\Textarea;
use Filament\Resources\RelationManagers\RelationManager;
use Filament\Tables\Columns\TextColumn;
use Filament\Tables\Table;

class DocumentsRelationManager extends RelationManager
{
    protected static string $relationship = 'documents';

    protected static ?string $title = 'Dokumen KYC';

    public function isReadOnly(): bool
    {
        return false;
    }

    public function table(Table $table): Table
    {
        return $table
            ->defaultSort('id', 'desc')
            ->columns([
                TextColumn::make('document_type')
                    ->label('Jenis Dokumen')
                    ->formatStateUsing(fn (string $state): string => PrivateMediaService::DOCUMENT_TYPE_LABELS[$state] ?? $state),
                TextColumn::make('status')
                    ->label('Status')
                    ->badge()
                    ->color(fn (string $state): string => match ($state) {
                        'approved' => 'success',
                        'pending' => 'warning',
                        'rejected' => 'danger',
                        default => 'gray',
                    }),
                TextColumn::make('expires_at')
                    ->label('Berlaku Hingga')
                    ->date()
                    ->placeholder('-'),
                TextColumn::make('reviewer.name')
                    ->label('Reviewer')
                    ->placeholder('-'),
                TextColumn::make('reviewed_at')
                    ->label('Waktu Review')
                    ->dateTime()
                    ->placeholder('-'),
                TextColumn::make('rejection_reason')
                    ->label('Alasan Penolakan')
                    ->placeholder('-')
                    ->limit(50),
                TextColumn::make('created_at')
                    ->label('Diunggah')
                    ->dateTime()
                    ->sortable(),
            ])
            ->headerActions([])
            ->recordActions([
                Action::make('preview')
                    ->label('Lihat File')
                    ->url(
                        fn (TechnicianDocument $record): string => route('admin.media.technician-documents.show', ['document' => $record->public_id], absolute: false),
                        shouldOpenInNewTab: true,
                    ),
                Action::make('approve')
                    ->label('Setujui')
                    ->color('success')
                    ->requiresConfirmation()
                    ->visible(fn (TechnicianDocument $record): bool => $record->status !== 'approved')
                    ->action(function (TechnicianDocument $record): void {
                        $record->forceFill([
                            'status' => 'approved',
                            'rejection_reason' => null,
                            'reviewed_by' => auth('admin')->id(),
                            'reviewed_at' => now(),
                        ])->save();
                    })
                    ->successNotificationTitle('Dokumen KYC disetujui.'),
                Action::make('reject')
                    ->label('Tolak')
                    ->color('danger')
                    ->visible(fn (TechnicianDocument $record): bool => $record->status !== 'rejected')
                    ->schema([
                        Textarea::make('rejection_reason')
                            ->label('Alasan Penolakan')
                            ->required()
                            ->maxLength(1000),
                    ])
                    ->action(function (TechnicianDocument $record, array $data): void {
                        $record->forceFill([
                            'status' => 'rejected',
                            'rejection_reason' => $data['rejection_reason'],
                            'reviewed_by' => auth('admin')->id(),
                            'reviewed_at' => now(),
                        ])->save();
                    })
                    ->successNotificationTitle('Dokumen KYC ditolak.'),
            ])
            ->toolbarActions([]);
    }
}