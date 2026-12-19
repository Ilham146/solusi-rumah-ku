<?php

namespace App\Filament\Resources\TechnicianProfiles;

use App\Filament\Resources\TechnicianProfiles\Pages\CreateTechnicianProfile;
use App\Filament\Resources\TechnicianProfiles\Pages\EditTechnicianProfile;
use App\Filament\Resources\TechnicianProfiles\Pages\ListTechnicianProfiles;
use App\Filament\Resources\TechnicianProfiles\Schemas\TechnicianProfileForm;
use App\Filament\Resources\TechnicianProfiles\Tables\TechnicianProfilesTable;
use App\Filament\Resources\TechnicianProfiles\RelationManagers\DocumentsRelationManager;
use App\Filament\Resources\TechnicianProfiles\RelationManagers\LedgerEntriesRelationManager;
use App\Filament\Resources\TechnicianProfiles\RelationManagers\ReviewsRelationManager;
use App\Models\TechnicianProfile;
use BackedEnum;
use Filament\Resources\Resource;
use Filament\Schemas\Schema;
use Filament\Support\Icons\Heroicon;
use Filament\Tables\Table;
use Illuminate\Database\Eloquent\Builder;
use Illuminate\Database\Eloquent\SoftDeletingScope;
use UnitEnum;

class TechnicianProfileResource extends Resource
{
    protected static ?string $model = TechnicianProfile::class;

    protected static string|BackedEnum|null $navigationIcon = Heroicon::OutlinedRectangleStack;

    protected static string|UnitEnum|null $navigationGroup = 'Operasional';

    protected static ?string $navigationLabel = 'Mitra Teknisi';

    protected static ?string $modelLabel = 'Mitra Teknisi';

    protected static ?string $pluralModelLabel = 'Mitra Teknisi';

    public static function form(Schema $schema): Schema
    {
        return TechnicianProfileForm::configure($schema);
    }

    public static function table(Table $table): Table
    {
        return TechnicianProfilesTable::configure($table);
    }

    public static function getRelations(): array
    {
        return [
            DocumentsRelationManager::class,
            ReviewsRelationManager::class,
            LedgerEntriesRelationManager::class,
        ];
    }

    public static function getPages(): array
    {
        return [
            'index' => ListTechnicianProfiles::route('/'),
            'create' => CreateTechnicianProfile::route('/create'),
            'edit' => EditTechnicianProfile::route('/{record}/edit'),
        ];
    }

    public static function getRecordRouteBindingEloquentQuery(): Builder
    {
        return parent::getRecordRouteBindingEloquentQuery()
            ->withoutGlobalScopes([
                SoftDeletingScope::class,
            ]);
    }
}