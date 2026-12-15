import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/network/api_exception.dart';
import '../../../core/storage/session_storage.dart';
import '../data/auth_repository.dart';
import '../models/user.dart';

sealed class AuthState {
  const AuthState();
}

/// Saved session not read yet (splash screen).
class AuthLoading extends AuthState {
  const AuthLoading();
}

class SignedOut extends AuthState {
  const SignedOut();
}

class SignedIn extends AuthState {
  const SignedIn(this.user);
  final AppUser user;
}

class AuthController extends Notifier<AuthState> {
  SessionStorage get _session => ref.read(sessionStorageProvider);
  AuthRepository get _repo => ref.read(authRepositoryProvider);

  @override
  AuthState build() {
    Future.microtask(_restore);
    return const AuthLoading();
  }

  Future<void> _restore() async {
    final user = await _session.restore();
    state = user == null ? const SignedOut() : SignedIn(user);
    if (user != null) _refreshProfile();
  }

  /// Picks up profile changes made elsewhere; a 401 here signs out via the interceptor.
  Future<void> _refreshProfile() async {
    try {
      final user = await _repo.me();
      if (state is! SignedIn) return;
      await _session.saveUser(user);
      state = SignedIn(user);
    } on ApiException {
      // Offline or server error: keep the cached user.
    }
  }

  /// Throws [ApiException] with a message to show on the form.
  Future<void> login(String login, String password) async {
    final session = await _repo.login(login: login.trim(), password: password);
    await _accept(session);
  }

  Future<void> register({
    required String name,
    required String login,
    required String password,
  }) async {
    final session = await _repo.register(name: name.trim(), login: login.trim(), password: password);
    await _accept(session);
  }

  Future<void> _accept(AuthSession session) async {
    // Same rule as the web student login: this app is for students only.
    if (!session.user.isStudent) {
      await _repo.logout(token: session.token);
      // Same message as the Ionic student login.
      throw ApiException('Student credentials required for this path.');
    }
    await _session.save(token: session.token, tenantCode: session.tenantCode, user: session.user);
    state = SignedIn(session.user);
  }

  /// Saves a changed profile (`PUT /profile` response) locally.
  Future<void> updateUser(AppUser user) async {
    if (state is! SignedIn) return;
    await _session.saveUser(user);
    state = SignedIn(user);
  }

  Future<void> logout() async {
    await _repo.logout();
    await _session.clear();
    state = const SignedOut();
  }

  /// Deletes the account on the server and signs out.
  Future<void> deleteAccount(String password) async {
    await _repo.deleteAccount(password);
    await _session.clear();
    state = const SignedOut();
  }

  /// Called by the API client on a 401: the token expired or was revoked.
  Future<void> onSessionExpired() async {
    if (state is! SignedIn) return;
    await _session.clear();
    state = const SignedOut();
  }
}

final authControllerProvider = NotifierProvider<AuthController, AuthState>(AuthController.new);
