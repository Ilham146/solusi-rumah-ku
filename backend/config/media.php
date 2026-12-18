<?php

return [
    'disk' => env('MEDIA_DISK', 'local'),
    'admin_domain' => env('ADMIN_PANEL_DOMAIN', 'admin.localhost'),
    'booking_photo_max_kb' => (int) env('BOOKING_PHOTO_MAX_KB', 8192),
    'booking_photo_max_count' => (int) env('BOOKING_PHOTO_MAX_COUNT', 12),
    'technician_document_max_kb' => (int) env('TECHNICIAN_DOCUMENT_MAX_KB', 10240),
    'technician_document_max_count' => (int) env('TECHNICIAN_DOCUMENT_MAX_COUNT', 15),
];