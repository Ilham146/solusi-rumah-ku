<?php

namespace App\Http\Middleware;

use Closure;
use Illuminate\Http\Request;
use Symfony\Component\HttpFoundation\Response;

class EnsureMitraAccess
{
    public function handle(Request $request, Closure $next): Response
    {
        $user = $request->user();

        if (! $user || ! $user->tokenCan('mitra:access')) {
            return response()->json([
                'message' => 'Akses ditolak. Endpoint ini khusus aplikasi Mitra.',
            ], 403);
        }

        return $next($request);
    }
}