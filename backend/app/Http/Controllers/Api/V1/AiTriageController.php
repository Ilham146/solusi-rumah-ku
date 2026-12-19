<?php

namespace App\Http\Controllers\Api\V1;

use App\Http\Controllers\Controller;
use App\Modules\Ai\Services\AiTriageService;
use Illuminate\Http\JsonResponse;
use Illuminate\Http\Request;
use RuntimeException;

class AiTriageController extends Controller
{
    public function __construct(private readonly AiTriageService $aiTriageService) {}

    public function status(): JsonResponse
    {
        return response()->json(['data' => $this->aiTriageService->status()]);
    }

    public function triage(Request $request): JsonResponse
    {
        $v = $request->validate([
            'description' => ['required', 'string', 'min:3', 'max:2000'],
            'is_emergency_hint' => ['sometimes', 'boolean'],
            'has_photos' => ['sometimes', 'boolean'],
            'photo_count' => ['sometimes', 'integer', 'min:0', 'max:10'],
        ]);

        try {
            $res = $this->aiTriageService->triage(
                trim((string) $v['description']),
                (bool) ($v['is_emergency_hint'] ?? false),
                (bool) ($v['has_photos'] ?? false),
                (int) ($v['photo_count'] ?? 0),
            );
        } catch (RuntimeException $e) {
            return response()->json(['message' => $e->getMessage()], 503);
        }

        return response()->json(['data' => $res]);
    }
}