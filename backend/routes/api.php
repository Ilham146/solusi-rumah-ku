<?php

use App\Http\Controllers\Api\V1\AiConsentController;
use App\Http\Controllers\Api\V1\AiTriageController;
use App\Http\Controllers\Api\V1\AuthController;
use App\Http\Controllers\Api\V1\BookingController;
use App\Http\Controllers\Api\V1\BookingPaymentController;
use App\Http\Controllers\Api\V1\BookingPhotoController;
use App\Http\Controllers\Api\V1\BookingReviewController;
use App\Http\Controllers\Api\V1\HomeController;
use App\Http\Controllers\Api\V1\MitraBookingController;
use App\Http\Controllers\Api\V1\MitraBookingPhotoController;
use App\Http\Controllers\Api\V1\MitraDocumentController;
use App\Http\Controllers\Api\V1\MitraPaymentController;
use App\Http\Controllers\Api\V1\MitraReviewController;
use App\Http\Controllers\Api\V1\MitraWalletController;
use App\Http\Controllers\Api\V1\PaymentWebhookController;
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
        Route::get('ai/status', [AiTriageController::class, 'status']);
        Route::post('ai/triage', [AiTriageController::class, 'triage'])
            ->middleware('throttle:30,1');
        Route::get('ai/consents', [AiConsentController::class, 'index']);

        Route::get('bookings', [BookingController::class, 'index']);
        Route::post('bookings/estimate', [BookingController::class, 'estimate']);
        Route::post('bookings', [BookingController::class, 'store']);
        Route::get('bookings/{booking:public_id}', [BookingController::class, 'show'])
            ->whereUuid('booking');
        Route::post('bookings/{booking:public_id}/cancel', [BookingController::class, 'cancel'])
            ->whereUuid('booking');
        Route::get('bookings/{booking:public_id}/photos', [BookingPhotoController::class, 'index'])
            ->whereUuid('booking');
        Route::post('bookings/{booking:public_id}/photos', [BookingPhotoController::class, 'store'])
            ->whereUuid('booking');
        Route::get('bookings/{booking:public_id}/photos/{photo:public_id}/content', [BookingPhotoController::class, 'content'])
            ->whereUuid(['booking', 'photo']);
        Route::delete('bookings/{booking:public_id}/photos/{photo:public_id}', [BookingPhotoController::class, 'destroy'])
            ->whereUuid(['booking', 'photo']);
        Route::put('bookings/{booking:public_id}/photos/{photo:public_id}/ai-consent', [AiConsentController::class, 'updateCustomerPhotoConsent'])
            ->whereUuid(['booking', 'photo']);
        Route::get('bookings/{booking:public_id}/invoice', [BookingPaymentController::class, 'showInvoice'])
            ->whereUuid('booking');
        Route::post('bookings/{booking:public_id}/payments', [BookingPaymentController::class, 'store'])
            ->whereUuid('booking');
        Route::get('bookings/{booking:public_id}/review', [BookingReviewController::class, 'show'])
            ->whereUuid('booking');
        Route::post('bookings/{booking:public_id}/review', [BookingReviewController::class, 'store'])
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

            Route::get('documents', [MitraDocumentController::class, 'index']);
            Route::post('documents', [MitraDocumentController::class, 'store']);
            Route::get('documents/{document:public_id}/content', [MitraDocumentController::class, 'content'])
                ->whereUuid('document');
            Route::delete('documents/{document:public_id}', [MitraDocumentController::class, 'destroy'])
                ->whereUuid('document');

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
            Route::get('bookings/{booking:public_id}/photos', [MitraBookingPhotoController::class, 'index'])
                ->whereUuid('booking');
            Route::post('bookings/{booking:public_id}/photos', [MitraBookingPhotoController::class, 'store'])
                ->whereUuid('booking');
            Route::get('bookings/{booking:public_id}/photos/{photo:public_id}/content', [MitraBookingPhotoController::class, 'content'])
                ->whereUuid(['booking', 'photo']);
            Route::delete('bookings/{booking:public_id}/photos/{photo:public_id}', [MitraBookingPhotoController::class, 'destroy'])
                ->whereUuid(['booking', 'photo']);
            Route::put('bookings/{booking:public_id}/photos/{photo:public_id}/ai-consent', [AiConsentController::class, 'updateMitraPhotoConsent'])
                ->whereUuid(['booking', 'photo']);
            Route::get('bookings/{booking:public_id}/invoice', [MitraPaymentController::class, 'showInvoice'])
                ->whereUuid('booking');
            Route::post('bookings/{booking:public_id}/payments/{payment:public_id}/confirm-cash', [MitraPaymentController::class, 'confirmCash'])
                ->whereUuid(['booking', 'payment']);
            Route::get('reviews', [MitraReviewController::class, 'index']);
            Route::get('wallet', [MitraWalletController::class, 'show']);
            Route::get('payouts', [MitraWalletController::class, 'payouts']);
            Route::post('payouts', [MitraWalletController::class, 'storePayout']);
            Route::post('payouts/{payout:public_id}/cancel', [MitraWalletController::class, 'cancelPayout'])
                ->whereUuid('payout');
        });
});

Route::post('v1/webhooks/payments/midtrans', [PaymentWebhookController::class, 'midtrans'])
    ->middleware('throttle:60,1');
