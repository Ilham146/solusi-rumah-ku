<?php

namespace App\Http\Controllers\Api\V1;

use App\Http\Controllers\Controller;
use App\Models\TechnicianDocument;
use App\Models\TechnicianProfile;
use App\Modules\Media\Services\PrivateMediaService;
use Illuminate\Http\JsonResponse;
use Illuminate\Http\Request;
use Illuminate\Validation\Rule;
use Symfony\Component\HttpFoundation\StreamedResponse;
use Throwable;

class MitraDocumentController extends Controller
{
    public function __construct(
        private readonly PrivateMediaService $mediaService,
    ) {}

    public function index(Request $request): JsonResponse
    {
        $profile = $this->resolveProfileOrFail($request);

        $documents = $profile->documents()
            ->orderByDesc('id')
            ->get()
            ->map(fn (TechnicianDocument $document): array => $this->mediaService->transformTechnicianDocument($document))
            ->values();

        return response()->json(['data' => $documents]);
    }

    public function store(Request $request): JsonResponse
    {
        $profile = $this->resolveProfileOrFail($request);

        $maxCount = (int) config('media.technician_document_max_count', 15);
        if ($profile->documents()->count() >= $maxCount) {
            return response()->json([
                'message' => "Maksimal {$maxCount} dokumen per profil teknisi.",
            ], 422);
        }

        $maxKb = (int) config('media.technician_document_max_kb', 10240);
        $validated = $request->validate([
            'document_type' => ['required', 'string', Rule::in(array_keys(PrivateMediaService::DOCUMENT_TYPE_LABELS))],
            'file' => [
                'required',
                'file',
                "max:{$maxKb}",
                'mimes:jpg,jpeg,png,webp,pdf',
                'mimetypes:image/jpeg,image/png,image/webp,application/pdf',
            ],
            'expires_at' => ['nullable', 'date', 'after:today'],
        ]);

        $stored = $this->mediaService->storeUploadedFile(
            file: $request->file('file'),
            directoryPrefix: 'technician-documents',
            ownerPublicId: (string) $profile->public_id,
            allowedMimeMap: PrivateMediaService::DOCUMENT_MIME_MAP,
            fieldName: 'file',
        );

        try {
            $document = TechnicianDocument::create([
                'technician_profile_id' => $profile->id,
                'document_type' => $validated['document_type'],
                'object_key' => $stored['object_key'],
                'status' => 'pending',
                'expires_at' => $validated['expires_at'] ?? null,
            ]);
        } catch (Throwable $e) {
            $this->mediaService->deleteQuietly($stored['object_key']);
            throw $e;
        }

        return response()->json([
            'data' => $this->mediaService->transformTechnicianDocument($document),
        ], 201);
    }

    public function content(Request $request, TechnicianDocument $document): StreamedResponse
    {
        $profile = $this->resolveProfileOrFail($request);
        abort_if((int) $document->technician_profile_id !== (int) $profile->id, 403, 'Anda tidak memiliki akses ke dokumen ini.');

        return $this->mediaService->streamStoredFile(
            objectKey: $document->object_key,
            downloadBaseName: (string) $document->public_id,
            knownMimeType: null,
            sensitiveDocument: true,
        );
    }

    public function destroy(Request $request, TechnicianDocument $document): JsonResponse
    {
        $profile = $this->resolveProfileOrFail($request);
        abort_if((int) $document->technician_profile_id !== (int) $profile->id, 403, 'Anda tidak memiliki akses ke dokumen ini.');

        if ($document->status === 'approved') {
            return response()->json([
                'message' => 'Dokumen yang sudah disetujui tidak dapat dihapus.',
            ], 422);
        }

        $objectKey = $document->object_key;
        $document->delete();
        $this->mediaService->deleteQuietly($objectKey);

        return response()->json([
            'message' => 'Dokumen berhasil dihapus.',
        ]);
    }

    private function resolveProfileOrFail(Request $request): TechnicianProfile
    {
        $profile = TechnicianProfile::query()
            ->where('user_id', $request->user()->id)
            ->first();

        abort_if($profile === null, 404, 'Profil mitra belum terdaftar.');

        return $profile;
    }
}