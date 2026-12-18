<?php

namespace App\Filament\Resources\TechnicianProfiles\Pages;

use App\Filament\Resources\TechnicianProfiles\TechnicianProfileResource;
use Filament\Actions\CreateAction;
use Filament\Resources\Pages\ListRecords;

class ListTechnicianProfiles extends ListRecords
{
    protected static string $resource = TechnicianProfileResource::class;

    protected function getHeaderActions(): array
    {
        return [
            CreateAction::make(),
        ];
    }
}
