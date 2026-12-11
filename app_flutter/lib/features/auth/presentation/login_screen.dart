import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/network/api_exception.dart';
import '../../../core/theme/app_theme.dart';
import '../state/auth_controller.dart';
import 'forgot_password_dialog.dart';

/// Student login, ported from the Ionic `login` component (manuscript scroll design).
class LoginScreen extends ConsumerStatefulWidget {
  const LoginScreen({super.key});

  @override
  ConsumerState<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends ConsumerState<LoginScreen> {
  final _login = TextEditingController();
  final _password = TextEditingController();
  final _loginFocus = FocusNode();
  final _passwordFocus = FocusNode();

  bool _loading = false;
  bool _showPassword = false;
  String? _errorMessage;

  // "touched" in Angular terms: the field lost focus once, or submit was tried.
  bool _loginTouched = false;
  bool _passwordTouched = false;

  // Errors returned by the API for a field (Angular `serverError`).
  String? _loginServerError;
  String? _passwordServerError;

  @override
  void initState() {
    super.initState();
    _login.addListener(() => setState(() => _loginServerError = null));
    _password.addListener(() => setState(() => _passwordServerError = null));
    _loginFocus.addListener(() {
      if (!_loginFocus.hasFocus) setState(() => _loginTouched = true);
    });
    _passwordFocus.addListener(() {
      if (!_passwordFocus.hasFocus) setState(() => _passwordTouched = true);
    });
  }

  @override
  void dispose() {
    _login.dispose();
    _password.dispose();
    _loginFocus.dispose();
    _passwordFocus.dispose();
    super.dispose();
  }

  // Validators.required + minLength, as in login.ts.
  bool get _loginValid => _login.text.length >= 3;
  bool get _passwordValid => _password.text.length >= 4;
  bool get _formValid => _loginValid && _passwordValid;

  String? get _loginError => _loginServerError ??
      (_loginTouched && !_loginValid ? 'Username or Email is required (min 3 chars).' : null);

  String? get _passwordError => _passwordServerError ??
      (_passwordTouched && !_passwordValid ? 'Password is required (min 4 chars).' : null);

  Future<void> _submit() async {
    if (!_formValid) {
      setState(() => _loginTouched = _passwordTouched = true);
      return;
    }
    FocusScope.of(context).unfocus();
    setState(() {
      _loading = true;
      _errorMessage = null;
    });

    try {
      await ref.read(authControllerProvider.notifier).login(_login.text, _password.text);
      // The router moves to /home once the user is signed in.
    } on ApiException catch (e) {
      if (!mounted) return;
      setState(() {
        _loginServerError = e.fieldErrors['login'];
        _passwordServerError = e.fieldErrors['password'];
        final shownOnField = _loginServerError != null || _passwordServerError != null;
        if (!shownOnField) {
          _errorMessage = e.fieldErrors.isNotEmpty ? 'Authentication failed. Please verify credentials.' : e.message;
        }
      });
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF5F7FA),
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(24),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 420),
              child: AutofillGroup(
                child: Card(
                  margin: EdgeInsets.zero,
                  elevation: 1,
                  color: Colors.white,
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                  child: Padding(
                    padding: const EdgeInsets.all(28),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Icon(Icons.school_outlined, size: 42, color: AppColors.primary),
                        const SizedBox(height: 12),
                        Text(
                          'Sign in to Azhagu Tamil',
                          textAlign: TextAlign.center,
                          style: Theme.of(context).textTheme.headlineSmall?.copyWith(fontWeight: FontWeight.w700),
                        ),
                        const SizedBox(height: 6),
                        Text(
                          'Continue your learning journey.',
                          textAlign: TextAlign.center,
                          style: Theme.of(context).textTheme.bodyMedium?.copyWith(color: Colors.black54),
                        ),
                        if (_errorMessage != null) ...[
                          const SizedBox(height: 20),
                          Container(
                            padding: const EdgeInsets.all(12),
                            decoration: BoxDecoration(
                              color: const Color(0xFFFFF1F0),
                              border: Border.all(color: const Color(0xFFF2B8B5)),
                              borderRadius: BorderRadius.circular(10),
                            ),
                            child: Row(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                const Icon(Icons.error_outline, color: Color(0xFFB42318), size: 20),
                                const SizedBox(width: 8),
                                Expanded(
                                  child: Text(
                                    _errorMessage!,
                                    style: const TextStyle(color: Color(0xFF912018)),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                        const SizedBox(height: 24),
                        TextField(
                          controller: _login,
                          focusNode: _loginFocus,
                          keyboardType: TextInputType.emailAddress,
                          textInputAction: TextInputAction.next,
                          autofillHints: const [AutofillHints.username],
                          onSubmitted: (_) => _passwordFocus.requestFocus(),
                          decoration: InputDecoration(
                            labelText: 'Username or Email',
                            prefixIcon: const Icon(Icons.person_outline),
                            errorText: _loginError,
                          ),
                        ),
                        const SizedBox(height: 16),
                        TextField(
                          controller: _password,
                          focusNode: _passwordFocus,
                          obscureText: !_showPassword,
                          textInputAction: TextInputAction.done,
                          autofillHints: const [AutofillHints.password],
                          onSubmitted: (_) => _submit(),
                          decoration: InputDecoration(
                            labelText: 'Password',
                            prefixIcon: const Icon(Icons.lock_outline),
                            errorText: _passwordError,
                            suffixIcon: IconButton(
                              tooltip: _showPassword ? 'Hide password' : 'Show password',
                              onPressed: () => setState(() => _showPassword = !_showPassword),
                              icon: Icon(_showPassword ? Icons.visibility_off : Icons.visibility),
                            ),
                          ),
                        ),
                        Align(
                          alignment: Alignment.centerRight,
                          child: TextButton(
                            onPressed: () => showDialog<void>(
                              context: context,
                              builder: (_) => ForgotPasswordDialog(login: _login.text.trim()),
                            ),
                            child: const Text('Forgot password?'),
                          ),
                        ),
                        const SizedBox(height: 8),
                        FilledButton(
                          onPressed: _formValid && !_loading ? _submit : null,
                          child: Text(_loading ? 'Signing in...' : 'Sign in'),
                        ),
                        const SizedBox(height: 16),
                        Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            const Text("Don't have an account?"),
                            TextButton(
                              onPressed: () => context.go('/signup'),
                              child: const Text('Sign up'),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
