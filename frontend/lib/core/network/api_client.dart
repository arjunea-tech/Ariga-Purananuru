import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../features/auth/state/auth_controller.dart';
import '../config/env.dart';
import '../storage/session_storage.dart';

/// Shared HTTP client for the Laravel API.
///
/// Mirrors the Angular `auth.interceptor.ts`: every request carries
/// `Authorization: Bearer <token>` and `X-Tenant-Code`, and a 401 signs the user out.
Dio createApiClient({
  required SessionStorage session,
  required void Function() onUnauthorized,
}) {
  final dio = Dio(
    BaseOptions(
      baseUrl: Env.apiBaseUrl,
      connectTimeout: const Duration(seconds: 15),
      receiveTimeout: const Duration(seconds: 30),
      headers: {'Accept': 'application/json'},
    ),
  );

  dio.interceptors.add(
    InterceptorsWrapper(
      onRequest: (options, handler) {
        final token = session.token;
        final tenant = session.tenantCode;
        if (token != null) options.headers['Authorization'] = 'Bearer $token';
        if (tenant != null) options.headers['X-Tenant-Code'] = tenant;
        handler.next(options);
      },
      onError: (error, handler) {
        final hadToken = error.requestOptions.headers.containsKey('Authorization');
        if (error.response?.statusCode == 401 && hadToken) {
          onUnauthorized();
        }
        handler.next(error);
      },
    ),
  );

  return dio;
}

final apiClientProvider = Provider<Dio>((ref) {
  return createApiClient(
    session: ref.watch(sessionStorageProvider),
    // Read lazily: the auth controller itself depends on this client.
    onUnauthorized: () => ref.read(authControllerProvider.notifier).onSessionExpired(),
  );
});
