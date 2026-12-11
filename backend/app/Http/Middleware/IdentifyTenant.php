<?php

namespace App\Http\Middleware;

use App\Models\Tenant;
use Closure;
use Illuminate\Http\Request;

class IdentifyTenant
{
    /**
     * Binds the school this request acts for. Everyone works in their own
     * school; only a super admin may pick one with the X-Tenant-Code header.
     */
    public function handle(Request $request, Closure $next)
    {
        $user = $request->user();

        if ($user && $user->role !== 'super_admin') {
            $tenant = $user->tenant;

            if ($user->tenant_id && !$tenant?->is_active) {
                // 401 makes the apps sign out.
                return response()->json(['message' => 'Your school account is inactive.'], 401);
            }
        } else {
            $code = $request->header('X-Tenant-Code');
            $tenant = $code ? Tenant::where('tenant_code', $code)->where('is_active', true)->first() : null;

            if ($code && !$tenant) {
                return response()->json(['error' => 'Invalid or inactive tenant.'], 403);
            }
        }

        if ($tenant) {
            app()->instance('active_tenant', $tenant);
        }

        return $next($request);
    }
}
