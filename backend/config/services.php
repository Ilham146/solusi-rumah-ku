<?php

return [

    /*
    |--------------------------------------------------------------------------
    | Third Party Services
    |--------------------------------------------------------------------------
    |
    | This file is for storing the credentials for third party services such
    | as Resend, Postmark, AWS, and more. This file provides the de facto
    | location for this type of information, allowing packages to have
    | a conventional file to locate the various service credentials.
    |
    */

    'postmark' => [
        'key' => env('POSTMARK_API_KEY'),
    ],

    'resend' => [
        'key' => env('RESEND_API_KEY'),
    ],

    'ses' => [
        'key' => env('AWS_ACCESS_KEY_ID'),
        'secret' => env('AWS_SECRET_ACCESS_KEY'),
        'region' => env('AWS_DEFAULT_REGION', 'us-east-1'),
    ],

    'slack' => [
        'notifications' => [
            'bot_user_oauth_token' => env('SLACK_BOT_USER_OAUTH_TOKEN'),
            'channel' => env('SLACK_BOT_USER_DEFAULT_CHANNEL'),
        ],
    ],

    'otp' => [
        'primary_channel' => env('OTP_PRIMARY_CHANNEL', 'whatsapp_webjs'),
        'fallback_channel' => env('OTP_FALLBACK_CHANNEL', 'email'),
        'ttl_minutes' => (int) env('OTP_TTL_MINUTES', 5),
        'max_attempts' => (int) env('OTP_MAX_ATTEMPTS', 5),
    ],

    'wa_gateway' => [
        'base_url' => rtrim((string) env('WA_GATEWAY_BASE_URL', 'http://wa-gateway:3001'), '/'),
        'internal_token' => (string) env('WA_GATEWAY_INTERNAL_TOKEN', ''),
        'timeout_seconds' => (int) env('WA_GATEWAY_TIMEOUT_SECONDS', 10),
        'notifications_enabled' => filter_var(env('WA_NOTIFICATIONS_ENABLED', false), FILTER_VALIDATE_BOOL),
    ],

    'ai_service' => [
        'enabled' => filter_var(env('AI_SERVICE_ENABLED', true), FILTER_VALIDATE_BOOL),
        'base_url' => rtrim((string) env('AI_SERVICE_BASE_URL', 'http://ai-service:8000'), '/'),
        'api_key' => (string) env('AI_SERVICE_API_KEY', ''),
        'timeout_seconds' => (int) env('AI_SERVICE_TIMEOUT_SECONDS', 5),
        'fallback_to_local' => filter_var(env('AI_SERVICE_FALLBACK_TO_LOCAL', true), FILTER_VALIDATE_BOOL),
    ],

];