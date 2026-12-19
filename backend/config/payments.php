<?php

return [
    'gateway_driver' => env('PAYMENT_GATEWAY_DRIVER', 'mock'),
    'default_expiry_minutes' => (int) env('PAYMENT_EXPIRY_MINUTES', 60),
    'midtrans' => [
        'server_key' => env('MIDTRANS_SERVER_KEY', ''),
        'client_key' => env('MIDTRANS_CLIENT_KEY', ''),
        'signature_secret_key' => env('MIDTRANS_SIGNATURE_SECRET_KEY', ''),
        'signature_secret_key_previous' => env('MIDTRANS_SIGNATURE_SECRET_KEY_PREVIOUS', ''),
        'is_production' => (bool) env('MIDTRANS_IS_PRODUCTION', false),
        'snap_url' => env(
            'MIDTRANS_SNAP_URL',
            env('MIDTRANS_IS_PRODUCTION', false)
                ? 'https://app.midtrans.com/snap/v1/transactions'
                : 'https://app.sandbox.midtrans.com/snap/v1/transactions',
        ),
        'timeout_seconds' => (int) env('MIDTRANS_TIMEOUT_SECONDS', 15),
    ],
    'commission' => [
        'rate_bps' => (int) env('PLATFORM_COMMISSION_RATE_BPS', 1500),
        'base' => env('PLATFORM_COMMISSION_BASE', 'invoice_total'),
    ],
    'payout' => [
        'min_amount' => (int) env('PAYOUT_MIN_AMOUNT', 50000),
        'currency' => 'IDR',
    ],
];