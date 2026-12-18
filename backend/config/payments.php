<?php

return [
    'gateway_driver' => env('PAYMENT_GATEWAY_DRIVER', 'mock'),
    'default_expiry_minutes' => (int) env('PAYMENT_EXPIRY_MINUTES', 60),
    'midtrans' => [
        'server_key' => env('MIDTRANS_SERVER_KEY', ''),
        'client_key' => env('MIDTRANS_CLIENT_KEY', ''),
        'is_production' => (bool) env('MIDTRANS_IS_PRODUCTION', false),
        'snap_url' => env(
            'MIDTRANS_SNAP_URL',
            env('MIDTRANS_IS_PRODUCTION', false)
                ? 'https://app.midtrans.com/snap/v1/transactions'
                : 'https://app.sandbox.midtrans.com/snap/v1/transactions',
        ),
        'timeout_seconds' => (int) env('MIDTRANS_TIMEOUT_SECONDS', 15),
    ],
];