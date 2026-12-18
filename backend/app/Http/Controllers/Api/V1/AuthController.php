<?php

namespace App\Http\Controllers\Api\V1;

use App\Http\Controllers\Controller;
use App\Models\User;
use App\Models\UserDevice;
use App\Models\UserProfile;
use App\Modules\Authentication\Services\OtpService;
use Illuminate\Http\JsonResponse;
use Illuminate\Http\Request;
use Illuminate\Support\Facades\DB;
use Illuminate\Support\Facades\Validator;
use Illuminate\Support\Str;
use Illuminate\Validation\Rule;

class AuthController extends Controller
{
    public function __construct(
        private readonly OtpService $otpService,
    ) {}

    public function register(Request $request): JsonResponse
    {
        $payload = $request->all();
        $payload['phone'] = $this->normalizePhoneInput($payload['phone'] ?? null);

        if (isset($payload['email']) && is_scalar($payload['email'])) {
            $payload['email'] = strtolower(trim((string) $payload['email']));
        }

        $validated = Validator::make($payload, [
            'name' => ['required', 'string', 'max:120'],
            'email' => ['required', 'email', 'max:150', Rule::unique('users', 'email')],
            'phone' => ['required', 'regex:/^628\d{7,13}$/', Rule::unique('users', 'phone')],
            'password' => ['required', 'string', 'min:8', 'confirmed'],
        ])->validate();

        $user = DB::transaction(function () use ($validated) {
            $user = User::create([
                'public_id' => (string) Str::uuid(),
                'name' => $validated['name'],
                'email' => $validated['email'],
                'phone' => $validated['phone'],
                'password' => $validated['password'],
                'status' => 'active',
            ]);

            UserProfile::create([
                'user_id' => $user->id,
                'locale' => 'id',
                'timezone' => 'Asia/Makassar',
            ]);

            return $user;
        });

        $result = $this->otpService->issueAndSend('phone_verification', $user);

        return response()->json([
            'message' => 'Registrasi berhasil. Kode OTP telah dikirim.',
            'channel' => $result['channel'],
            'ttl_minutes' => $result['ttl_minutes'],
            'user' => [
                'public_id' => $user->public_id,
                'name' => $user->name,
                'phone' => $user->phone,
                'phone_verified' => false,
            ],
        ], 201);
    }

    public function requestOtp(Request $request): JsonResponse
    {
        $payload = $request->all();
        $payload['phone'] = $this->normalizePhoneInput($payload['phone'] ?? null);

        $validated = Validator::make($payload, [
            'phone' => ['required', 'regex:/^628\d{7,13}$/'],
            'purpose' => ['sometimes', Rule::in(['login', 'phone_verification'])],
        ])->validate();

        $purpose = $validated['purpose'] ?? 'login';
        $user = User::where('phone', $validated['phone'])->first();
        $ttl = (int) config('services.otp.ttl_minutes', 5);

        if ($user && $user->status === 'active') {
            $result = $this->otpService->issueAndSend($purpose, $user);
            $ttl = $result['ttl_minutes'];
        }

        return response()->json([
            'message' => 'Jika nomor terdaftar dan aktif, kode OTP telah dikirim.',
            'ttl_minutes' => $ttl,
        ]);
    }

    public function verifyOtp(Request $request): JsonResponse
    {
        $payload = $request->all();
        $payload['phone'] = $this->normalizePhoneInput($payload['phone'] ?? null);

        $validated = Validator::make($payload, [
            'phone' => ['required', 'regex:/^628\d{7,13}$/'],
            'purpose' => ['sometimes', Rule::in(['login', 'phone_verification'])],
            'code' => ['required', 'digits:6'],
            'app_target' => ['sometimes', Rule::in(['customer', 'mitra'])],
            'platform' => ['sometimes', Rule::in(['android', 'ios', 'web'])],
            'fcm_token' => ['sometimes', 'string', 'max:255'],
            'device_label' => ['sometimes', 'string', 'max:120'],
        ])->validate();

        $purpose = $validated['purpose'] ?? 'login';
        $record = $this->otpService->verify($validated['phone'], $purpose, $validated['code']);

        if (! $record) {
            return response()->json([
                'message' => 'Kode OTP tidak valid atau sudah kedaluwarsa.',
            ], 422);
        }

        $user = $record->user_id
            ? User::find($record->user_id)
            : User::where('phone', $validated['phone'])->first();

        if (! $user || $user->status !== 'active') {
            return response()->json([
                'message' => 'Akun tidak ditemukan atau tidak aktif.',
            ], 422);
        }

        if ($user->phone_verified_at === null) {
            $user->forceFill(['phone_verified_at' => now()])->save();
        }

        if (isset($validated['fcm_token'], $validated['app_target'], $validated['platform'])) {
            UserDevice::updateOrCreate(
                ['fcm_token' => $validated['fcm_token']],
                [
                    'user_id' => $user->id,
                    'app_target' => $validated['app_target'],
                    'platform' => $validated['platform'],
                    'device_label' => $validated['device_label'] ?? null,
                    'last_seen_at' => now(),
                ]
            );
        }

        $ability = ($validated['app_target'] ?? 'customer') === 'mitra'
            ? 'mitra:access'
            : 'customer:access';
        $tokenName = $validated['device_label'] ?? ($validated['app_target'] ?? 'customer-mobile');
        $token = $user->createToken($tokenName, [$ability])->plainTextToken;

        return response()->json([
            'token' => $token,
            'token_type' => 'Bearer',
            'user' => [
                'public_id' => $user->public_id,
                'name' => $user->name,
                'email' => $user->email,
                'phone' => $user->phone,
                'phone_verified' => true,
            ],
        ]);
    }

    public function me(Request $request): JsonResponse
    {
        $user = $request->user()->load('profile');

        return response()->json([
            'user' => [
                'public_id' => $user->public_id,
                'name' => $user->name,
                'email' => $user->email,
                'phone' => $user->phone,
                'phone_verified' => $user->phone_verified_at !== null,
                'profile' => $user->profile,
            ],
        ]);
    }

    public function updateMe(Request $request): JsonResponse
    {
        $validated = $request->validate([
            'name' => ['sometimes', 'filled', 'string', 'max:120'],
            'locale' => ['sometimes', Rule::in(['id', 'en'])],
            'timezone' => ['sometimes', 'timezone:all', 'max:40'],
        ]);

        $user = $request->user();

        DB::transaction(function () use ($user, $validated): void {
            if (array_key_exists('name', $validated)) {
                $user->name = $validated['name'];
                $user->save();
            }

            $profileData = array_intersect_key($validated, array_flip(['locale', 'timezone']));
            if ($profileData !== []) {
                UserProfile::updateOrCreate(
                    ['user_id' => $user->id],
                    $profileData,
                );
            }
        });

        $user->refresh()->load('profile');

        return response()->json([
            'user' => [
                'public_id' => $user->public_id,
                'name' => $user->name,
                'email' => $user->email,
                'phone' => $user->phone,
                'phone_verified' => $user->phone_verified_at !== null,
                'profile' => $user->profile,
            ],
        ]);
    }

    public function logout(Request $request): JsonResponse
    {
        $request->user()->currentAccessToken()?->delete();

        return response()->json(['message' => 'Berhasil keluar.']);
    }

    private function normalizePhoneInput(mixed $value): string
    {
        return is_scalar($value)
            ? OtpService::normalizePhone((string) $value)
            : '';
    }
}
