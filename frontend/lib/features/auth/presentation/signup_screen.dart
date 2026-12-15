import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/network/api_exception.dart';
import '../../../core/theme/app_theme.dart';
import '../state/auth_controller.dart';

/// Student self-registration, matching the clean card design of [LoginScreen].
class SignupScreen extends ConsumerStatefulWidget {
  const SignupScreen({super.key});

  @override
  ConsumerState<SignupScreen> createState() => _SignupScreenState();
}

class _SignupScreenState extends ConsumerState<SignupScreen> {
  final _name = TextEditingController();
  final _login = TextEditingController();
  final _password = TextEditingController();
  final _confirm = TextEditingController();
  late final _focus = List.generate(4, (_) => FocusNode());

  // "touched" in Angular terms: the field lost focus once, or submit was tried.
  final _touched = List.filled(4, false);

  bool _loading = false;
  bool _showPassword = false;
  String? _errorMessage;
  String? _successMessage;

  @override
  void initState() {
    super.initState();
    for (final c in [_name, _login, _password, _confirm]) {
      c.addListener(() => setState(() {}));
    }
    for (var i = 0; i < 4; i++) {
      _focus[i].addListener(() {
        if (!_focus[i].hasFocus) setState(() => _touched[i] = true);
      });
    }
  }

  @override
  void dispose() {
    for (final c in [_name, _login, _password, _confirm]) {
      c.dispose();
    }
    for (final f in _focus) {
      f.dispose();
    }
    super.dispose();
  }

  // Validators from signup.ts.
  bool get _nameValid => _name.text.length >= 3;
  bool get _loginValid => _login.text.length >= 3;
  bool get _passwordValid => _password.text.length >= 6;
  bool get _confirmFilled => _confirm.text.isNotEmpty;
  bool get _mismatch => _password.text != _confirm.text;
  bool get _formValid => _nameValid && _loginValid && _passwordValid && _confirmFilled && !_mismatch;

  Future<void> _submit() async {
    if (!_formValid) {
      setState(() => _touched.fillRange(0, 4, true));
      return;
    }
    FocusScope.of(context).unfocus();
    setState(() {
      _loading = true;
      _errorMessage = null;
      _successMessage = null;
    });
    try {
      await ref.read(authControllerProvider.notifier).register(
            name: _name.text,
            login: _login.text,
            password: _password.text,
          );
      if (mounted) setState(() => _successMessage = 'Registration successful!');
      // The router moves to /home once the user is signed in.
    } on ApiException catch (e) {
      if (!mounted) return;
      setState(() {
        _errorMessage = e.fieldErrors.isNotEmpty
            ? e.fieldErrors.values.first
            : (e.message.isNotEmpty ? e.message : 'An error occurred during registration.');
      });
    } catch (_) {
      if (mounted) setState(() => _errorMessage = 'An error occurred during registration.');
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
                          'Join Azhagu Tamil',
                          textAlign: TextAlign.center,
                          style: Theme.of(context).textTheme.headlineSmall?.copyWith(fontWeight: FontWeight.w700),
                        ),
                        const SizedBox(height: 6),
                        Text(
                          'Start your learning journey.',
                          textAlign: TextAlign.center,
                          style: Theme.of(context).textTheme.bodyMedium?.copyWith(color: Colors.black54),
                        ),
                        if (_errorMessage != null) ...[
                          const SizedBox(height: 20),
                          _Banner(message: _errorMessage!, success: false),
                        ],
                        if (_successMessage != null) ...[
                          const SizedBox(height: 20),
                          _Banner(message: _successMessage!, success: true),
                        ],
                        const SizedBox(height: 24),
                        TextField(
                          controller: _name,
                          focusNode: _focus[0],
                          textInputAction: TextInputAction.next,
                          autofillHints: const [AutofillHints.name],
                          onSubmitted: (_) => _focus[1].requestFocus(),
                          decoration: InputDecoration(
                            labelText: 'Full Name',
                            prefixIcon: const Icon(Icons.badge_outlined),
                            errorText: _touched[0] && !_nameValid ? 'Name is required (min 3 chars).' : null,
                          ),
                        ),
                        const SizedBox(height: 16),
                        TextField(
                          controller: _login,
                          focusNode: _focus[1],
                          keyboardType: TextInputType.emailAddress,
                          textInputAction: TextInputAction.next,
                          autofillHints: const [AutofillHints.username],
                          onSubmitted: (_) => _focus[2].requestFocus(),
                          decoration: InputDecoration(
                            labelText: 'Username or Email',
                            prefixIcon: const Icon(Icons.person_outline),
                            errorText: _touched[1] && !_loginValid
                                ? 'Username or Email is required (min 3 chars).'
                                : null,
                          ),
                        ),
                        const SizedBox(height: 16),
                        TextField(
                          controller: _password,
                          focusNode: _focus[2],
                          obscureText: !_showPassword,
                          textInputAction: TextInputAction.next,
                          autofillHints: const [AutofillHints.newPassword],
                          onSubmitted: (_) => _focus[3].requestFocus(),
                          decoration: InputDecoration(
                            labelText: 'Password',
                            prefixIcon: const Icon(Icons.lock_outline),
                            errorText: _touched[2] && !_passwordValid
                                ? 'Password is required (min 6 chars).'
                                : null,
                            suffixIcon: IconButton(
                              tooltip: _showPassword ? 'Hide password' : 'Show password',
                              onPressed: () => setState(() => _showPassword = !_showPassword),
                              icon: Icon(_showPassword ? Icons.visibility_off : Icons.visibility),
                            ),
                          ),
                        ),
                        const SizedBox(height: 16),
                        TextField(
                          controller: _confirm,
                          focusNode: _focus[3],
                          obscureText: !_showPassword,
                          textInputAction: TextInputAction.done,
                          autofillHints: const [AutofillHints.newPassword],
                          onSubmitted: (_) => _submit(),
                          decoration: InputDecoration(
                            labelText: 'Confirm Password',
                            prefixIcon: const Icon(Icons.lock_outline),
                            errorText: _touched[3] && !_confirmFilled
                                ? 'Please confirm your password.'
                                : (_touched[3] && _mismatch ? 'Passwords do not match.' : null),
                            suffixIcon: IconButton(
                              tooltip: _showPassword ? 'Hide password' : 'Show password',
                              onPressed: () => setState(() => _showPassword = !_showPassword),
                              icon: Icon(_showPassword ? Icons.visibility_off : Icons.visibility),
                            ),
                          ),
                        ),
                        const SizedBox(height: 24),
                        FilledButton(
                          onPressed: _formValid && !_loading ? _submit : null,
                          child: Text(_loading ? 'Creating account...' : 'Sign up'),
                        ),
                        const SizedBox(height: 16),
                        Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            const Text('Already have an account?'),
                            TextButton(
                              onPressed: () => context.go('/login'),
                              child: const Text('Sign in'),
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

class _Banner extends StatelessWidget {
  const _Banner({required this.message, required this.success});

  final String message;
  final bool success;

  @override
  Widget build(BuildContext context) {
    final bg = success ? const Color(0xFFECFDF3) : const Color(0xFFFFF1F0);
    final border = success ? const Color(0xFFABEFC6) : const Color(0xFFF2B8B5);
    final fg = success ? const Color(0xFF067647) : const Color(0xFF912018);
    final iconColor = success ? const Color(0xFF079455) : const Color(0xFFB42318);

    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: bg,
        border: Border.all(color: border),
        borderRadius: BorderRadius.circular(10),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(success ? Icons.check_circle_outline : Icons.error_outline, color: iconColor, size: 20),
          const SizedBox(width: 8),
          Expanded(child: Text(message, style: TextStyle(color: fg))),
        ],
      ),
    );
  }
}
