<?php

use App\Http\Controllers\Api\V1\AuthController;
use App\Http\Controllers\Api\V1\BookingController;
use App\Http\Controllers\Api\V1\HomeController;
use App\Http\Controllers\Api\V1\MitraBookingController;
use App\Http\Controllers\Api\V1\MitraOfferController;
use App\Http\Controllers\Api\V1\MitraProfileController;
use App\Http\Controllers\Api\V1\ServiceCatalogController;
use App\Http\Controllers\Api\V1\TechnicianSearchController;
use App\Http\Middleware\EnsureMitraAccess;
use Illuminate\Http\Request;
use Illuminate\Support\Facades\Broadcast;
use Illuminate\Support\Facades\Route;

Route::prefix('v1')->group(function () {
    Route::prefix('auth')->group(function () {
        Route::post('register', [AuthController::class, 'register'])
            ->middleware('throttle:otp-request');
        Route::post('otp/request', [AuthController::class, 'requestOtp'])
            ->middleware('throttle:otp-request');
        Route::post('otp/verify', [AuthController::class, 'verifyOtp'])
            ->middleware('throttle:otp-verify');

        Route::middleware('auth:sanctum')->group(function () {
            Route::get('me', [AuthController::class, 'me']);
            Route::patch('me', [AuthController::class, 'updateMe']);
            Route::post('logout', [AuthController::class, 'logout']);
        });
    });

    // Publik: katalog layanan & kategori Makassar
    Route::get('service-categories', [ServiceCatalogController::class, 'categories']);
    Route::get('services', [ServiceCatalogController::class, 'services']);
    Route::get('services/{service:slug}', [ServiceCatalogController::class, 'show']);

    Route::post('broadcasting/auth', function (Request $request) {
        return Broadcast::auth($request);
    })->middleware('auth:sanctum');

    Route::middleware('auth:sanctum')->group(function () {
        Route::apiResource('homes', HomeController::class);
        Route::get('technicians/nearby', [TechnicianSearchController::class, 'nearby']);

        Route::get('bookings', [BookingController::class, 'index']);
        Route::post('bookings/estimate', [BookingController::class, 'estimate']);
        Route::post('bookings', [BookingController::class, 'store']);
        Route::get('bookings/{booking:public_id}', [BookingController::class, 'show'])
            ->whereUuid('booking');
        Route::post('bookings/{booking:public_id}/cancel', [BookingController::class, 'cancel'])
            ->whereUuid('booking');
    });

    Route::prefix('mitra')
        ->middleware(['auth:sanctum', EnsureMitraAccess::class])
        ->group(function () {
            Route::get('profile', [MitraProfileController::class, 'show']);
            Route::post('profile', [MitraProfileController::class, 'store']);
            Route::patch('profile', [MitraProfileController::class, 'update']);
            Route::put('skills', [MitraProfileController::class, 'syncSkills']);
            Route::put('availability', [MitraProfileController::class, 'syncAvailability']);
            Route::post('location', [MitraProfileController::class, 'updateLocation']);

            Route::get('offers', [MitraOfferController::class, 'index']);
            Route::post('offers/{offer:public_id}/accept', [MitraOfferController::class, 'accept'])
                ->whereUuid('offer');
            Route::post('offers/{offer:public_id}/reject', [MitraOfferController::class, 'reject'])
                ->whereUuid('offer');

            Route::get('bookings', [MitraBookingController::class, 'index']);
            Route::get('bookings/{booking:public_id}', [MitraBookingController::class, 'show'])
                ->whereUuid('booking');
            Route::post('bookings/{booking:public_id}/status', [MitraBookingController::class, 'updateStatus'])
                ->whereUuid('booking');
        });
});
