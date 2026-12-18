<?php

use App\Http\Controllers\Admin\AdminMediaController;
use Illuminate\Support\Facades\Route;

Route::get('/', function () {
    return view('welcome');
});

Route::domain((string) config('media.admin_domain', 'admin.localhost'))
    ->middleware(['web', 'auth:admin'])
    ->prefix('media')
    ->name('admin.media.')
    ->group(function (): void {
        Route::get('booking-photos/{photo:public_id}', [AdminMediaController::class, 'bookingPhoto'])
            ->whereUuid('photo')
            ->name('booking-photos.show');
        Route::get('technician-documents/{document:public_id}', [AdminMediaController::class, 'technicianDocument'])
            ->whereUuid('document')
            ->name('technician-documents.show');
    });
