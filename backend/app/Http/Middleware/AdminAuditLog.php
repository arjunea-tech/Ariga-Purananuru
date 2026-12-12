<?php

namespace App\Http\Middleware;

use Closure;
use Illuminate\Http\Request;
use Illuminate\Support\Facades\Log;
use Symfony\Component\HttpFoundation\Response;

/** Records every change made by staff and admins in storage/logs/audit-*.log. */
class AdminAuditLog
{
    private const ROLES = ['super_admin', 'admin', 'staff'];

    public function handle(Request $request, Closure $next): Response
    {
        $response = $next($request);
        $user = $request->user();

        if ($user && in_array($user->role, self::ROLES, true) && !$request->isMethodSafe()) {
            // A logging problem must not fail a change that was already made.
            rescue(fn () => Log::channel('audit')->info('change', [
                'user_id' => $user->id,
                'username' => $user->username,
                'role' => $user->role,
                'tenant_id' => $user->tenant_id,
                'method' => $request->method(),
                'path' => $request->path(),
                'status' => $response->getStatusCode(),
                // What it was about; never passwords or other contents.
                'target' => array_filter($request->only(['name', 'username', 'title', 'login']), 'is_string'),
                'ip' => $request->ip(),
            ]), report: false);
        }

        return $response;
    }
}
