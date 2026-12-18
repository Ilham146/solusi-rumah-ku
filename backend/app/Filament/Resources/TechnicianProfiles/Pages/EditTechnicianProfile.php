<?php

namespace App\Filament\Resources\TechnicianProfiles\Pages;

use App\Filament\Resources\TechnicianProfiles\TechnicianProfileResource;
use App\Models\TechnicianProfile;
use Filament\Actions\Action;
use Filament\Actions\DeleteAction;
use Filament\Actions\ForceDeleteAction;
use Filament\Actions\RestoreAction;
use Filament\Forms\Components\Textarea;
use Filament\Resources\Pages\EditRecord;

class EditTechnicianProfile extends EditRecord
{
    protected static string $resource = TechnicianProfileResource::class;

    protected function mutateFormDataBeforeSave(array $data): array
    {
        /** @var TechnicianProfile $record */
        $record = $this->record;
        $nextStatus = $data['verification_status'] ?? $record->verification_status;

        if ($nextStatus !== $record->verification_status) {
            $data['verified_by'] = auth('admin')->id();

            if ($nextStatus === 'verified') {
                $data['verified_at'] = now();
            } elseif ($nextStatus === 'rejected') {
                $data['verified_at'] = null;
                $data['is_online'] = false;
            } elseif ($nextStatus === 'suspended') {
                $data['is_online'] = false;
            }
        }

        return $data;
    }

    protected function getHeaderActions(): array
    {
        return [
            Action::make('approve')
                ->label('Setujui')
                ->color('success')
                ->requiresConfirmation()
                ->visible(fn (): bool => $this->record->verification_status !== 'verified')
                ->action(function (): void {
                    $this->record->forceFill([
                        'verification_status' => 'verified',
                        'verified_at' => now(),
                        'verified_by' => auth('admin')->id(),
                    ])->save();
                    $this->refreshFormData(['verification_status', 'verified_at', 'verified_by']);
                })
                ->successNotificationTitle('Teknisi berhasil diverifikasi.'),
            Action::make('reject')
                ->label('Tolak')
                ->color('danger')
                ->visible(fn (): bool => $this->record->verification_status !== 'rejected')
                ->schema([
                    Textarea::make('verification_notes')
                        ->label('Alasan Penolakan')
                        ->required()
                        ->maxLength(1000),
                ])
                ->action(function (array $data): void {
                    $this->record->forceFill([
                        'verification_status' => 'rejected',
                        'verification_notes' => $data['verification_notes'],
                        'verified_at' => null,
                        'verified_by' => auth('admin')->id(),
                        'is_online' => false,
                    ])->save();
                    $this->refreshFormData(['verification_status', 'verification_notes', 'verified_at', 'verified_by', 'is_online']);
                })
                ->successNotificationTitle('Verifikasi teknisi ditolak.'),
            Action::make('suspend')
                ->label('Tangguhkan')
                ->color('warning')
                ->visible(fn (): bool => $this->record->verification_status === 'verified')
                ->schema([
                    Textarea::make('verification_notes')
                        ->label('Alasan Penangguhan')
                        ->required()
                        ->maxLength(1000),
                ])
                ->action(function (array $data): void {
                    $this->record->forceFill([
                        'verification_status' => 'suspended',
                        'verification_notes' => $data['verification_notes'],
                        'verified_by' => auth('admin')->id(),
                        'is_online' => false,
                    ])->save();
                    $this->refreshFormData(['verification_status', 'verification_notes', 'verified_by', 'is_online']);
                })
                ->successNotificationTitle('Akun teknisi ditangguhkan.'),
            DeleteAction::make(),
            ForceDeleteAction::make(),
            RestoreAction::make(),
        ];
    }
}