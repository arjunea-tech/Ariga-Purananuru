<?php

namespace App\Providers;

use Illuminate\Cache\RateLimiting\Limit;
use Illuminate\Http\Request;
use Illuminate\Support\Facades\RateLimiter;
use Illuminate\Support\ServiceProvider;
use Illuminate\Support\Str;
use Illuminate\Support\Facades\URL;

class AppServiceProvider extends ServiceProvider
{
    /**
     * Register any application services.
     */
    public function register(): void
    {
        //
    }

    /**
     * Bootstrap any application services.
     */
    public function boot(): void
    {
        // Students in one classroom share an IP address, so the tight limit is per account.
        RateLimiter::for('login', fn (Request $request) => [
            Limit::perMinute(5)->by(Str::lower($request->string('login')) . '|' . $request->ip()),
            Limit::perMinute(100)->by('login-ip|' . $request->ip()),
        ]);
        RateLimiter::for('accounts', fn (Request $request) => [
            Limit::perMinute(5)->by($request->path() . '|' . Str::lower($request->string('login')) . '|' . $request->ip()),
            Limit::perMinute(30)->by('accounts-ip|' . $request->ip()),
        ]);

        // Force HTTPS on production (Hostinger VPS is behind a reverse proxy)
        if (config('app.env') === 'production') {
            URL::forceScheme('https');
        }
    }
}
