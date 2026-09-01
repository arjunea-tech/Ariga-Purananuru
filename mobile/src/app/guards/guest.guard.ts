import { inject } from '@angular/core';
import { CanActivateFn, Router } from '@angular/router';
import { AuthService } from '../services/auth';
import { Capacitor } from '@capacitor/core';

export const guestGuard: CanActivateFn = (route, state) => {
  const authService = inject(AuthService);
  const router = inject(Router);

  const path = state.url.split('?')[0];

  // 🚫 Website (Web Browser) restriction: Block student /login and /signup on web, redirect to /download-app
  if (!Capacitor.isNativePlatform() && (path === '/login' || path === '/signup')) {
    authService.clearSession();
    return router.createUrlTree(['/download-app']);
  }

  // If explicitly navigating to a login page or signup, clear active session
  if (path === '/login' || path === '/admin/login' || path === '/superadmin/login' || path === '/signup') {
    authService.clearSession();
    return true;
  }

  if (authService.isLoggedIn()) {
    const role = authService.getUserRole();
    if (role === 'student') {
      return router.createUrlTree(['/learn']);
    } else if (role === 'super_admin') {
      return router.createUrlTree(['/tenants']);
    } else {
      return router.createUrlTree(['/admin-dashboard']);
    }
  }

  return true;
};

