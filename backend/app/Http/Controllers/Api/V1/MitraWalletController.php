<?php

namespace App\Http\Controllers\Api\V1;

use App\Http\Controllers\Controller;
use App\Models\TechnicianLedgerEntry;
use App\Models\TechnicianPayoutRequest;
use App\Models\TechnicianProfile;
use App\Modules\Payments\Services\TechnicianLedgerService;
use Illuminate\Http\JsonResponse;
use Illuminate\Http\Request;

class MitraWalletController extends Controller
{
    public function __construct(
        private readonly TechnicianLedgerService $ledgerService,
    ) {}

    public function show(Request $request): JsonResponse
    {
        $profile = $this->resolveProfile($request);
        $perPage = max(5, min(50, (int) $request->integer('per_page', 20)));

        $entries = TechnicianLedgerEntry::query()
            ->where('technician_profile_id', $profile->id)
            ->orderByDesc('id')
            ->paginate($perPage);

        return response()->json([
            'data' => [
                'summary' => $this->ledgerService->getWalletSummary($profile),
                'entries' => collect($entries->items())
                    ->map(fn (TechnicianLedgerEntry $entry): array => $this->ledgerService->transformLedgerEntry($entry))
                    ->values()
                    ->all(),
            ],
            'meta' => [
                'current_page' => $entries->currentPage(),
                'last_page' => $entries->lastPage(),
                'per_page' => $entries->perPage(),
                'total' => $entries->total(),
            ],
        ]);
    }

    public function payouts(Request $request): JsonResponse
    {
        $profile = $this->resolveProfile($request);
        $perPage = max(5, min(50, (int) $request->integer('per_page', 20)));

        $payouts = TechnicianPayoutRequest::query()
            ->where('technician_profile_id', $profile->id)
            ->orderByDesc('id')
            ->paginate($perPage);

        return response()->json([
            'data' => collect($payouts->items())
                ->map(fn (TechnicianPayoutRequest $payout): array => $this->ledgerService->transformPayoutRequest($payout))
                ->values()
                ->all(),
            'meta' => [
                'current_page' => $payouts->currentPage(),
                'last_page' => $payouts->lastPage(),
                'per_page' => $payouts->perPage(),
                'total' => $payouts->total(),
            ],
        ]);
    }

    public function storePayout(Request $request): JsonResponse
    {
        $profile = $this->resolveProfile($request);

        $validated = $request->validate([
            'amount' => ['required', 'integer', 'min:1'],
            'bank_name' => ['required', 'string', 'max:60'],
            'account_number' => ['required', 'string', 'regex:/^[0-9A-Za-z\- ]{5,40}$/'],
            'account_holder_name' => ['required', 'string', 'max:120'],
            'notes' => ['nullable', 'string', 'max:500'],
        ]);

        $payout = $this->ledgerService->createPayoutRequest(
            profile: $profile,
            requestedByUserId: (int) $request->user()->id,
            input: $validated,
        );

        return response()->json([
            'data' => $this->ledgerService->transformPayoutRequest($payout),
            'wallet' => $this->ledgerService->getWalletSummary($profile),
        ], 201);
    }

    public function cancelPayout(Request $request, TechnicianPayoutRequest $payout): JsonResponse
    {
        $profile = $this->resolveProfile($request);
        abort_if((int) $payout->technician_profile_id !== (int) $profile->id, 404, 'Pengajuan penarikan tidak ditemukan.');

        $validated = $request->validate([
            'reason' => ['nullable', 'string', 'max:500'],
        ]);

        $cancelled = $this->ledgerService->cancelPayoutRequest(
            profile: $profile,
            payout: $payout,
            actorUserId: (int) $request->user()->id,
            reason: $validated['reason'] ?? null,
        );

        return response()->json([
            'data' => $this->ledgerService->transformPayoutRequest($cancelled),
            'wallet' => $this->ledgerService->getWalletSummary($profile),
        ]);
    }

    private function resolveProfile(Request $request): TechnicianProfile
    {
        $profile = TechnicianProfile::query()
            ->where('user_id', $request->user()->id)
            ->first();

        abort_if($profile === null, 404, 'Profil mitra belum terdaftar.');

        return $profile;
    }
}