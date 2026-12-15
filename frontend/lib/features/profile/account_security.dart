import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/network/api_exception.dart';
import '../../shared/ui/bs.dart';
import '../auth/data/auth_repository.dart';
import '../auth/state/auth_controller.dart';

/// Profile panel: change the password or delete the account.
class AccountSecurity extends ConsumerStatefulWidget {
  const AccountSecurity({super.key});

  @override
  ConsumerState<AccountSecurity> createState() => _AccountSecurityState();
}

class _AccountSecurityState extends ConsumerState<AccountSecurity> {
  final _current = TextEditingController();
  final _new = TextEditingController();
  final _deletePassword = TextEditingController();
  bool _busy = false;
  String? _message;
  bool _failed = false;

  @override
  void dispose() {
    _current.dispose();
    _new.dispose();
    _deletePassword.dispose();
    super.dispose();
  }

  Future<void> _run(Future<String?> Function() action) async {
    setState(() {
      _busy = true;
      _message = null;
    });
    try {
      final message = await action();
      if (mounted) {
        setState(() {
          _failed = false;
          _message = message;
        });
      }
    } on ApiException catch (e) {
      if (mounted) {
        setState(() {
          _failed = true;
          _message = e.fieldErrors.values.firstOrNull ?? e.message;
        });
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _changePassword() => _run(() async {
        await ref.read(authRepositoryProvider).changePassword(current: _current.text, password: _new.text);
        _current.clear();
        _new.clear();
        return 'Password changed successfully.';
      });

  Future<void> _deleteAccount() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Delete account?'),
        content: const Text('Your account, progress and purchases will be removed forever.'),
        actions: [
          TextButton(onPressed: () => Navigator.of(ctx).pop(false), child: const Text('Cancel')),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: Bs.danger),
            onPressed: () => Navigator.of(ctx).pop(true),
            child: const Text('Delete'),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;
    final navigator = Navigator.of(context);
    await _run(() async {
      await ref.read(authControllerProvider.notifier).deleteAccount(_deletePassword.text);
      if (navigator.mounted && navigator.canPop()) navigator.pop();
      return null;
    });
  }

  Widget _passwordField(TextEditingController controller, String label) => Padding(
        padding: const EdgeInsets.only(bottom: 12),
        child: TextField(
          controller: controller,
          obscureText: true,
          decoration: InputDecoration(labelText: label, border: const OutlineInputBorder()),
        ),
      );

  @override
  Widget build(BuildContext context) {
    const heading = TextStyle(fontWeight: FontWeight.w700, fontSize: 16, color: Bs.dark);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (_message != null)
          Padding(
            padding: const EdgeInsets.only(bottom: 16),
            child: Text(_message!, style: TextStyle(fontWeight: FontWeight.w600, color: _failed ? Bs.danger : Bs.success)),
          ),
        const Text('Change password', style: heading),
        const SizedBox(height: 12),
        _passwordField(_current, 'Current password'),
        _passwordField(_new, 'New password (at least 6 characters)'),
        FilledButton(onPressed: _busy ? null : _changePassword, child: const Text('Change password')),
        const SizedBox(height: 32),
        const Text('Delete account', style: heading),
        const SizedBox(height: 8),
        const Text('This cannot be undone. Enter your password to continue.'),
        const SizedBox(height: 12),
        _passwordField(_deletePassword, 'Password'),
        OutlinedButton(
          style: OutlinedButton.styleFrom(foregroundColor: Bs.danger),
          onPressed: _busy ? null : _deleteAccount,
          child: const Text('Delete my account'),
        ),
      ],
    );
  }
}
