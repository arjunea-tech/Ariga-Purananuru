import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/network/api_client.dart';
import '../../../core/network/api_exception.dart';
import '../models/user.dart';

/// Calls the Laravel auth endpoints in `backend/routes/api.php`.
class AuthRepository {
  AuthRepository(this._dio);

  final Dio _dio;

  /// `login` is an email or a username, as on the web.
  Future<AuthSession> login({required String login, required String password}) async {
    try {
      final res = await _dio.post<Map<String, dynamic>>(
        '/login',
        data: {'login': login, 'password': password},
      );
      return AuthSession.fromJson(res.data!);
    } on DioException catch (e) {
      throw ApiException.fromDio(e);
    }
  }

  Future<AuthSession> register({
    required String name,
    required String login,
    required String password,
  }) async {
    try {
      final res = await _dio.post<Map<String, dynamic>>(
        '/register',
        data: {
          'name': name,
          'login': login,
          'password': password,
          'password_confirmation': password,
          'role': 'student',
        },
      );
      return AuthSession.fromJson(res.data!);
    } on DioException catch (e) {
      throw ApiException.fromDio(e);
    }
  }

  Future<AppUser> me() async {
    try {
      final res = await _dio.get<Map<String, dynamic>>('/me');
      return AppUser.fromJson(res.data!);
    } on DioException catch (e) {
      throw ApiException.fromDio(e);
    }
  }

  /// Asks for a password reset code by email. Returns the message to show.
  Future<String> forgotPassword(String login) async {
    try {
      final res = await _dio.post<Map<String, dynamic>>('/forgot-password', data: {'login': login});
      return '${res.data?['message'] ?? ''}';
    } on DioException catch (e) {
      throw ApiException.fromDio(e);
    }
  }

  Future<void> resetPassword({required String login, required String code, required String password}) async {
    try {
      await _dio.post<void>(
        '/reset-password',
        data: {'login': login, 'code': code, 'password': password, 'password_confirmation': password},
      );
    } on DioException catch (e) {
      throw ApiException.fromDio(e);
    }
  }

  Future<void> changePassword({required String current, required String password}) async {
    try {
      await _dio.put<void>(
        '/password',
        data: {'current_password': current, 'password': password, 'password_confirmation': password},
      );
    } on DioException catch (e) {
      throw ApiException.fromDio(e);
    }
  }

  Future<void> deleteAccount(String password) async {
    try {
      await _dio.delete<void>('/account', data: {'password': password});
    } on DioException catch (e) {
      throw ApiException.fromDio(e);
    }
  }

  /// Revokes a token on the server. [token] overrides the stored one, for a
  /// session that was never saved (e.g. a non-student who tried to log in).
  Future<void> logout({String? token}) async {
    try {
      await _dio.post<void>(
        '/logout',
        options: token == null ? null : Options(headers: {'Authorization': 'Bearer $token'}),
      );
    } on DioException {
      // The local session is cleared regardless; a failed revoke is not shown to the user.
    }
  }
}

final authRepositoryProvider = Provider<AuthRepository>(
  (ref) => AuthRepository(ref.watch(apiClientProvider)),
);
