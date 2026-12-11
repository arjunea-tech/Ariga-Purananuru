import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';

import '../../features/auth/models/user.dart';

/// Persists the login session in the platform keystore (Android Keystore / iOS Keychain).
///
/// Values are also cached in memory so the API interceptor does not hit
/// secure storage on every request.
class SessionStorage {
  SessionStorage([FlutterSecureStorage? storage])
      : _storage = storage ?? const FlutterSecureStorage();

  final FlutterSecureStorage _storage;

  static const _kToken = 'auth_token';
  static const _kTenant = 'tenant_code';
  static const _kUser = 'user';

  String? _token;
  String? _tenantCode;

  String? get token => _token;
  String? get tenantCode => _tenantCode;

  Future<void> save({
    required String token,
    required String? tenantCode,
    required AppUser user,
  }) async {
    _token = token;
    _tenantCode = tenantCode;
    await _storage.write(key: _kToken, value: token);
    if (tenantCode != null) {
      await _storage.write(key: _kTenant, value: tenantCode);
    } else {
      await _storage.delete(key: _kTenant);
    }
    await saveUser(user);
  }

  Future<void> saveUser(AppUser user) =>
      _storage.write(key: _kUser, value: jsonEncode(user.toJson()));

  /// Loads a previously saved session, or returns null when signed out.
  Future<AppUser?> restore() async {
    _token = await _storage.read(key: _kToken);
    _tenantCode = await _storage.read(key: _kTenant);
    final rawUser = await _storage.read(key: _kUser);
    if (_token == null || rawUser == null) return null;
    try {
      return AppUser.fromJson(jsonDecode(rawUser) as Map<String, dynamic>);
    } catch (_) {
      await clear();
      return null;
    }
  }

  Future<void> clear() async {
    _token = null;
    _tenantCode = null;
    await _storage.deleteAll();
  }
}

final sessionStorageProvider = Provider<SessionStorage>((ref) => SessionStorage());
