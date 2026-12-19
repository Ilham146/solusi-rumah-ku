<?php

namespace App\Modules\Media\Services;

use App\Models\Booking;
use App\Models\BookingPhoto;
use App\Models\TechnicianDocument;
use Illuminate\Http\UploadedFile;
use Illuminate\Support\Facades\Storage;
use Illuminate\Support\Str;
use Illuminate\Validation\ValidationException;
use RuntimeException;
use Symfony\Component\HttpFoundation\StreamedResponse;

class PrivateMediaService
{
    /** @var array<string, string> */
    public const IMAGE_MIME_MAP = [
        'image/jpeg' => 'jpg',
        'image/png' => 'png',
        'image/webp' => 'webp',
    ];

    /** @var array<string, string> */
    public const DOCUMENT_MIME_MAP = [
        'image/jpeg' => 'jpg',
        'image/png' => 'png',
        'image/webp' => 'webp',
        'application/pdf' => 'pdf',
    ];

    /** @var array<string, string> */
    public const PHOTO_TYPE_LABELS = [
        'problem' => 'Kerusakan',
        'before' => 'Sebelum',
        'progress' => 'Proses',
        'after' => 'Sesudah',
    ];

    /** @var array<string, string> */
    public const DOCUMENT_TYPE_LABELS = [
        'ktp' => 'KTP',
        'selfie_ktp' => 'Selfie + KTP',
        'certificate' => 'Sertifikat Keahlian',
        'skck' => 'SKCK',
        'npwp' => 'NPWP',
        'other' => 'Lainnya',
    ];

    public function disk(): string
    {
        return (string) config('media.disk', 'local');
    }

    /**
     * @param  array<string, string>  $allowedMimeMap
     * @return array{object_key: string, mime_type: string, file_size_bytes: int, extension: string}
     */
    public function storeUploadedFile(
        UploadedFile $file,
        string $directoryPrefix,
        string $ownerPublicId,
        array $allowedMimeMap,
        string $fieldName = 'file',
    ): array {
        $realPath = $file->getRealPath();
        if ($realPath === false || ! is_file($realPath)) {
            throw ValidationException::withMessages([
                $fieldName => ['File tidak valid atau gagal dibaca.'],
            ]);
        }

        // Deteksi MIME langsung dari byte file (tidak hanya mengandalkan ekstensi atau mock Testing\File).
        $finfo = new \finfo(FILEINFO_MIME_TYPE);
        $mime = (string) ($finfo->file($realPath) ?: '');
        $extension = $allowedMimeMap[$mime] ?? null;

        if ($extension === null) {
            throw ValidationException::withMessages([
                $fieldName => ['Format file tidak sesuai dengan isi sebenarnya.'],
            ]);
        }

        if (str_starts_with($mime, 'image/')) {
            $imageInfo = @getimagesize($realPath);
            if ($imageInfo === false || ($imageInfo['mime'] ?? '') !== $mime) {
                throw ValidationException::withMessages([
                    $fieldName => ['File gambar tidak valid atau rusak.'],
                ]);
            }
        } elseif ($mime === 'application/pdf') {
            $handle = @fopen($realPath, 'rb');
            $header = $handle !== false ? (string) fread($handle, 5) : '';
            if (is_resource($handle)) {
                fclose($handle);
            }
            if ($header !== '%PDF-') {
                throw ValidationException::withMessages([
                    $fieldName => ['File PDF tidak valid.'],
                ]);
            }
        }

        $folder = trim($directoryPrefix, '/').'/'.$ownerPublicId;
        $filename = Str::uuid()->toString().'.'.$extension;
        $storedPath = Storage::disk($this->disk())->putFileAs($folder, $file, $filename);

        if ($storedPath === false) {
            throw new RuntimeException('Gagal menyimpan file ke penyimpanan privat.');
        }

        return [
            'object_key' => $storedPath,
            'mime_type' => $mime,
            'file_size_bytes' => max(0, (int) ($file->getSize() ?? 0)),
            'extension' => $extension,
        ];
    }

    public function deleteQuietly(string $objectKey): void
    {
        if ($objectKey === '') {
            return;
        }

        Storage::disk($this->disk())->delete($objectKey);
    }

    /**
     * @return array{mime_type: ?string, file_size_bytes: ?int}
     */
    public function inspectStoredFile(string $objectKey): array
    {
        $disk = Storage::disk($this->disk());
        if ($objectKey === '' || ! $disk->exists($objectKey)) {
            return [
                'mime_type' => null,
                'file_size_bytes' => null,
            ];
        }

        return [
            'mime_type' => $disk->mimeType($objectKey) ?: null,
            'file_size_bytes' => (int) $disk->size($objectKey),
        ];
    }

    public function streamStoredFile(
        string $objectKey,
        string $downloadBaseName,
        ?string $knownMimeType = null,
        bool $sensitiveDocument = false,
    ): StreamedResponse {
        $disk = Storage::disk($this->disk());
        if ($objectKey === '' || ! $disk->exists($objectKey)) {
            abort(404, 'File tidak ditemukan.');
        }

        $detectedMime = $knownMimeType ?: (string) ($disk->mimeType($objectKey) ?? '');
        $extension = self::DOCUMENT_MIME_MAP[$detectedMime] ?? null;

        if ($extension === null) {
            $contentType = 'application/octet-stream';
            $disposition = 'attachment; filename="'.$downloadBaseName.'.bin"';
        } else {
            $contentType = $detectedMime;
            $disposition = 'inline; filename="'.$downloadBaseName.'.'.$extension.'"';
        }

        $stream = $disk->readStream($objectKey);
        if ($stream === false) {
            abort(404, 'File tidak dapat dibaca.');
        }

        $cacheControl = $sensitiveDocument ? 'private, no-store, max-age=0' : 'private, max-age=300';

        return response()->stream(
            static function () use ($stream): void {
                try {
                    fpassthru($stream);
                } finally {
                    if (is_resource($stream)) {
                        fclose($stream);
                    }
                }
            },
            200,
            [
                'Content-Type' => $contentType,
                'Content-Disposition' => $disposition,
                'X-Content-Type-Options' => 'nosniff',
                'Cache-Control' => $cacheControl,
            ],
        );
    }

    /**
     * @return array<string, mixed>
     */
    public function transformBookingPhoto(
        BookingPhoto $photo,
        Booking $booking,
        string $scopePrefix = 'bookings',
    ): array {
        $normalizedPrefix = trim($scopePrefix, '/');

        return array_merge([
            'public_id' => $photo->public_id,
            'photo_type' => $photo->photo_type,
            'mime_type' => $photo->mime_type,
            'file_size_bytes' => $photo->file_size_bytes !== null ? (int) $photo->file_size_bytes : null,
            'caption' => $photo->caption,
            'uploaded_by_name' => $photo->uploader?->name,
            'uploaded_by_role' => (int) $photo->uploaded_by === (int) $booking->customer_id
                ? 'customer'
                : 'technician',
            'content_path' => "/{$normalizedPrefix}/{$booking->public_id}/photos/{$photo->public_id}/content",
            'created_at' => $photo->created_at?->toIso8601String(),
        ], app(\App\Modules\Ai\Services\AiTrainingConsentService::class)->serializeFields($photo));
    }

    /**
     * @return array<string, mixed>
     */
    public function transformTechnicianDocument(TechnicianDocument $document): array
    {
        $meta = $this->inspectStoredFile($document->object_key);

        return [
            'public_id' => $document->public_id,
            'document_type' => $document->document_type,
            'status' => $document->status,
            'rejection_reason' => $document->rejection_reason,
            'mime_type' => $meta['mime_type'],
            'file_size_bytes' => $meta['file_size_bytes'],
            'content_path' => "/mitra/documents/{$document->public_id}/content",
            'reviewed_at' => $document->reviewed_at?->toIso8601String(),
            'expires_at' => $document->expires_at?->toIso8601String(),
            'created_at' => $document->created_at?->toIso8601String(),
        ];
    }
}