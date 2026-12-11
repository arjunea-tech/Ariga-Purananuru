/// Build-time configuration.
///
/// Release builds use the live server. Debug builds use the Laravel server on
/// this machine.
/// For the Android emulator, override with:
///   flutter run --dart-define=API_BASE_URL=http://10.0.2.2:8000/api
class Env {
  Env._();

  /// Feature flag to enable/disable the Store & course purchasing flow.
  static const bool enableStore = false;

  static const apiBaseUrl = String.fromEnvironment(
    'API_BASE_URL',
    defaultValue: bool.fromEnvironment('dart.vm.product') ? 'https://azhagutamil.com/api' : 'http://127.0.0.1:8000/api',
  );

  /// The site root (`environment.baseUrl` in the Angular app): the API URL without `/api`.
  static String get baseUrl => apiBaseUrl.replaceFirst(RegExp(r'/api/?$'), '');

  /// Makes a file URL stored by the backend absolute, as the Ionic pages do:
  /// `http://localhost/...` and relative paths are moved onto [baseUrl].
  static String resolveFileUrl(String url) {
    var u = url.trim();
    if (u.isEmpty) return u;
    if (u.startsWith('http://localhost/') && !u.contains(':8000')) {
      return u.replaceFirst('http://localhost/', '$baseUrl/');
    }
    if (u.startsWith('http://localhost:8000') || u.startsWith('http://127.0.0.1:8000')) {
      return u.replaceFirst(RegExp(r'^http://(localhost|127\.0\.0\.1):8000'), baseUrl);
    }
    if (!u.startsWith('http') && !u.startsWith('data:')) {
      u = '$baseUrl${u.startsWith('/') ? '' : '/'}$u';
    }
    return u;
  }
}
