<?php

namespace App\Filament\Resources\TechnicianPayoutRequests\Pages;

use App\Filament\Resources\TechnicianPayoutRequests\TechnicianPayoutRequestResource;
use Filament\Resources\Pages\ListRecords;

class ListTechnicianPayoutRequests extends ListRecords
{
    protected static string $resource = TechnicianPayoutRequestResource::class;
}