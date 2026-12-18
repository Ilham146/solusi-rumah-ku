<?php

namespace App\Http\Controllers\Admin;

use App\Http\Controllers\Controller;
use App\Models\BookingPhoto;
use App\Models\TechnicianDocument;
use App\Modules\Media\Services\PrivateMediaService;
use Symfony\Component\HttpFoundation\StreamedResponse;

class AdminMediaController extends Controller
{
    public function __construct(
        private readonly PrivateMediaService $mediaService,
    ) {}

    public function bookingPhoto(BookingPhoto $photo): StreamedResponse
    {
        return $this->mediaService->streamStoredFile(
            objectKey: $photo->object_key,
            downloadBaseName: (string) $photo->public_id,
            knownMimeType: $photo->mime_type,
            sensitiveDocument: false,
        );
    }

    public function technicianDocument(TechnicianDocument $document): StreamedResponse
    {
        return $this->mediaService->streamStoredFile(
            objectKey: $document->object_key,
            downloadBaseName: (string) $document->public_id,
            knownMimeType: null,
            sensitiveDocument: true,
        );
    }
}