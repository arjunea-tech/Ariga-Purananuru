import 'dart:async';
import 'dart:convert';
import 'dart:ui' as ui;

import 'package:flutter/rendering.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image_picker/image_picker.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:printing/printing.dart';

import '../../core/network/api_exception.dart';
import '../../core/utils/json.dart';
import '../../shared/ui/avatar.dart';
import '../../shared/ui/bs.dart';
import '../../shared/ui/common.dart';
import '../auth/models/user.dart';
import '../auth/state/auth_controller.dart';
import '../learning/data/learning_repository.dart';
import 'account_security.dart';
import 'profile_data.dart';
import 'profile_screen.dart' show EditDot, pinkDark;

enum ProfileSheet { personalInfo, certificates, stats, security, help }

/// Opens one of the profile menu panels as a bottom sheet (the Ionic modals).
Future<void> openProfileSheet(BuildContext context, ProfileSheet sheet) {
  final (title, icon, color) = switch (sheet) {
    ProfileSheet.personalInfo => ('Personal Info', Icons.badge_outlined, Bs.primary),
    ProfileSheet.certificates => ('My Certificates', Icons.workspace_premium_outlined, Bs.warning),
    ProfileSheet.stats => ('My Statistics', Icons.trending_up, Bs.success),
    ProfileSheet.security => ('Password & Account', Icons.lock_outline, Bs.primary),
    ProfileSheet.help => ('Help & Support', Icons.help_outline, Bs.info),
  };
  return showModalBottomSheet(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    useRootNavigator: true,
    backgroundColor: Colors.white,
    barrierColor: const Color(0x66000000),
    constraints: BoxConstraints(maxWidth: 500, maxHeight: MediaQuery.sizeOf(context).height * 0.9),
    shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(16))),
    builder: (ctx) => Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(ctx).bottom),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            padding: const EdgeInsets.fromLTRB(16, 12, 12, 12),
            decoration: const BoxDecoration(border: Border(bottom: BorderSide(color: Bs.border))),
            child: Row(
              children: [
                Icon(icon, color: color, size: 22),
                const SizedBox(width: 8),
                Expanded(child: Text(title, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 18, color: Bs.dark))),
                Material(
                  color: Bs.light,
                  shape: const CircleBorder(),
                  child: InkWell(
                    customBorder: const CircleBorder(),
                    onTap: () => Navigator.of(ctx).pop(),
                    child: const SizedBox.square(dimension: 36, child: Icon(Icons.close, size: 18)),
                  ),
                ),
              ],
            ),
          ),
          Flexible(
            child: SingleChildScrollView(
              padding: EdgeInsets.fromLTRB(24, 24, 24, 24 + MediaQuery.paddingOf(ctx).bottom),
              child: switch (sheet) {
                ProfileSheet.personalInfo => const _PersonalInfo(),
                ProfileSheet.certificates => const _Certificates(),
                ProfileSheet.stats => const _Stats(),
                ProfileSheet.security => const AccountSecurity(),
                ProfileSheet.help => const _Help(),
              },
            ),
          ),
        ],
      ),
    ),
  );
}

Widget _alert(String text, {required bool success}) => Container(
      width: double.infinity,
      margin: const EdgeInsets.only(bottom: 16),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: success ? Bs.successSubtle : Bs.dangerSubtle,
        borderRadius: BorderRadius.circular(16),
        boxShadow: shadowSm,
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(success ? Icons.check_circle : Icons.warning_rounded, size: 18, color: success ? const Color(0xFF0A3622) : const Color(0xFF58151C)),
          const SizedBox(width: 6),
          Flexible(
            child: Text(text,
                textAlign: TextAlign.center,
                style: TextStyle(fontWeight: FontWeight.w700, fontSize: 13, color: success ? const Color(0xFF0A3622) : const Color(0xFF58151C))),
          ),
        ],
      ),
    );

ButtonStyle _pillStyle(Color bg, {Color fg = Colors.white}) => FilledButton.styleFrom(
      backgroundColor: bg,
      foregroundColor: fg,
      shape: const StadiumBorder(),
      padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 20),
      textStyle: const TextStyle(fontWeight: FontWeight.w700, fontSize: 15),
    );

// ---------------------------------------------------------------- personal info

class _PersonalInfo extends ConsumerStatefulWidget {
  const _PersonalInfo();

  @override
  ConsumerState<_PersonalInfo> createState() => _PersonalInfoState();
}

class _PersonalInfoState extends ConsumerState<_PersonalInfo> {
  static const _presets = [
    ('🦉 Owl Mascot', 'assets/images/mascot.png'),
    ('👦 Student Boy', 'assets/images/welcome_hero.png'),
    ('👧 Student Girl', 'assets/images/login_hero.png'),
    ('🎓 Scholar Logo', 'assets/images/logo.png'),
  ];

  // Opening "Personal Info" from the menu starts in edit mode, as in Ionic.
  bool _editing = true;
  bool _saving = false;
  String _success = '';
  String _error = '';
  String? _editAvatar;
  final _name = TextEditingController();
  final _email = TextEditingController();
  Timer? _successTimer;

  AppUser? get _user => switch (ref.read(authControllerProvider)) {
        SignedIn(:final user) => user,
        _ => null,
      };

  @override
  void initState() {
    super.initState();
    _startEdit();
  }

  @override
  void dispose() {
    _successTimer?.cancel();
    _name.dispose();
    _email.dispose();
    super.dispose();
  }

  void _startEdit() {
    final u = _user;
    _name.text = u?.name ?? '';
    _email.text = u?.email ?? '';
    _editAvatar = u?.avatar;
    _error = '';
  }

  Future<void> _pickPhoto() async {
    final file = await ImagePicker().pickImage(source: ImageSource.gallery, maxWidth: 800, imageQuality: 85);
    if (file == null) return;
    final bytes = await file.readAsBytes();
    if (bytes.length > 2 * 1024 * 1024) {
      setState(() => _error = 'Image size should be less than 2MB.');
      return;
    }
    final ext = file.name.split('.').last.toLowerCase();
    final mime = switch (ext) {
      'png' => 'image/png',
      'gif' => 'image/gif',
      'webp' => 'image/webp',
      _ => 'image/jpeg',
    };
    setState(() => _editAvatar = 'data:$mime;base64,${base64Encode(bytes)}');
  }

  Future<void> _save() async {
    final name = _name.text.trim();
    final email = _email.text.trim();
    if (name.isEmpty) {
      setState(() => _error = 'Full Name is required.');
      return;
    }
    setState(() {
      _saving = true;
      _error = '';
    });
    try {
      final res = await ref.read(learningRepositoryProvider).updateProfile(name: name, email: email, avatar: _editAvatar);
      final updated = asMap(res['user']);
      final user = _user;
      if (user != null) {
        await ref.read(authControllerProvider.notifier).updateUser(user.copyWith(
              name: firstStr([updated['name'], name]),
              email: firstStr([updated['email'], email]),
              avatar: firstStr([updated['avatar'], _editAvatar]),
            ));
      }
      if (!mounted) return;
      setState(() {
        _saving = false;
        _editing = false;
        _success = 'Profile updated successfully! ✨';
      });
      _successTimer?.cancel();
      _successTimer = Timer(const Duration(seconds: 4), () {
        if (mounted) setState(() => _success = '');
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _saving = false;
        _error = e is ApiException && e.message.isNotEmpty ? e.message : 'Failed to update profile.';
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final auth = ref.watch(authControllerProvider);
    final user = auth is SignedIn ? auth.user : null;
    final name = user?.name ?? '';
    final org = user?.tenantName ?? '';
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (_success.isNotEmpty) _alert(_success, success: true),
        if (_error.isNotEmpty) _alert(_error, success: false),
        if (!_editing) ...[
          Center(
            child: Stack(
              children: [
                UserAvatar(avatar: user?.avatar, name: name, size: 95, borderColor: Colors.white, borderWidth: 4, letterColor: pinkDark),
                Positioned(right: 0, bottom: 0, child: EditDot(size: 30, onTap: () => setState(() {
                      _startEdit();
                      _editing = true;
                    }))),
              ],
            ),
          ),
          const SizedBox(height: 24),
          _readField('Full Name', name.isEmpty ? '—' : name, Icons.person_outline),
          _readField('Email Address', (user?.email ?? '').isEmpty ? '—' : user!.email!, Icons.mail_outline),
          if (org.isNotEmpty) _readField('Organization / School', org, Icons.apartment),
          const SizedBox(height: 8),
          Row(
            children: [
              Expanded(
                child: FilledButton.icon(
                  onPressed: () => setState(() {
                    _startEdit();
                    _editing = true;
                  }),
                  icon: const Icon(Icons.edit_note, size: 20),
                  label: const Text('Edit Profile'),
                  style: _pillStyle(Bs.primary),
                ),
              ),
              const SizedBox(width: 8),
              OutlinedButton(
                onPressed: () => Navigator.of(context).pop(),
                style: OutlinedButton.styleFrom(
                  foregroundColor: Bs.secondary,
                  side: const BorderSide(color: Bs.secondary),
                  shape: const StadiumBorder(),
                  padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 24),
                ),
                child: const Text('Close', style: TextStyle(fontWeight: FontWeight.w700)),
              ),
            ],
          ),
        ] else ...[
          Center(
            child: Stack(
              children: [
                UserAvatar(
                  avatar: _editAvatar,
                  name: _name.text.isNotEmpty ? _name.text : name,
                  size: 95,
                  borderColor: Bs.primary,
                  borderWidth: 4,
                  letterColor: pinkDark,
                ),
                Positioned(right: 0, bottom: 0, child: EditDot(size: 32, icon: Icons.photo_camera, color: Bs.dark, onTap: _pickPhoto)),
              ],
            ),
          ),
          const SizedBox(height: 8),
          Center(
            child: OutlinedButton.icon(
              onPressed: _pickPhoto,
              icon: const Icon(Icons.upload, size: 16),
              label: const Text('Upload Custom Photo', style: TextStyle(fontWeight: FontWeight.w600, fontSize: 13)),
              style: OutlinedButton.styleFrom(
                foregroundColor: Bs.primary,
                side: const BorderSide(color: Bs.primary),
                shape: const StadiumBorder(),
                visualDensity: VisualDensity.compact,
              ),
            ),
          ),
          const SizedBox(height: 16),
          Container(
            padding: const EdgeInsets.all(8),
            decoration: BoxDecoration(color: Bs.light, borderRadius: BorderRadius.circular(8), border: Border.all(color: Bs.border)),
            child: Column(
              children: [
                const Text('Or Choose a Student Avatar', style: TextStyle(fontSize: 13, color: Bs.muted, fontWeight: FontWeight.w700)),
                const SizedBox(height: 8),
                Wrap(
                  alignment: WrapAlignment.center,
                  spacing: 8,
                  children: [
                    for (final (label, url) in _presets)
                      Tooltip(
                        message: label,
                        child: GestureDetector(
                          onTap: () => setState(() => _editAvatar = url),
                          child: AnimatedScale(
                            scale: _editAvatar == url ? 1.1 : 1,
                            duration: const Duration(milliseconds: 200),
                            child: Container(
                              padding: const EdgeInsets.all(4),
                              decoration: BoxDecoration(
                                shape: BoxShape.circle,
                                color: Colors.white,
                                border: Border.all(color: _editAvatar == url ? Bs.primary : Colors.transparent, width: 2),
                                boxShadow: shadowSm,
                              ),
                              child: ClipOval(child: Image.asset(url, width: 42, height: 42, fit: BoxFit.contain)),
                            ),
                          ),
                        ),
                      ),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),
          _label('Full Name', required: true),
          _input(_name, 'Enter full name', onChanged: (_) => setState(() {})),
          const SizedBox(height: 16),
          _label('Email Address'),
          _input(_email, 'Enter email address', keyboard: TextInputType.emailAddress),
          if (org.isNotEmpty) ...[
            const SizedBox(height: 16),
            _label('Organization / School'),
            _input(TextEditingController(text: org), '', enabled: false),
          ],
          const SizedBox(height: 24),
          FilledButton(
            onPressed: _saving ? null : _save,
            style: _pillStyle(Bs.primary),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                if (_saving) ...[
                  const SizedBox.square(dimension: 16, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white)),
                  const SizedBox(width: 8),
                ],
                Text(_saving ? 'Saving Changes...' : 'Save Changes'),
              ],
            ),
          ),
          const SizedBox(height: 8),
          FilledButton(
            onPressed: () => setState(() {
              _editing = false;
              _error = '';
            }),
            style: _pillStyle(Bs.light, fg: Bs.muted),
            child: const Text('Cancel'),
          ),
        ],
      ],
    );
  }

  Widget _label(String text, {bool required = false}) => Padding(
        padding: const EdgeInsets.only(left: 4, bottom: 4),
        child: Text.rich(TextSpan(
          text: text,
          style: const TextStyle(fontSize: 13, color: Bs.muted, fontWeight: FontWeight.w700),
          children: [if (required) const TextSpan(text: ' *', style: TextStyle(color: Bs.danger))],
        )),
      );

  Widget _readField(String label, String value, IconData icon) => Padding(
        padding: const EdgeInsets.only(bottom: 16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _label(label),
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(color: Bs.light, borderRadius: BorderRadius.circular(8), border: Border.all(color: Bs.border)),
              child: Row(
                children: [
                  Expanded(child: Text(value, style: const TextStyle(fontWeight: FontWeight.w600, color: Bs.dark))),
                  Icon(icon, size: 18, color: Bs.secondary),
                ],
              ),
            ),
          ],
        ),
      );

  Widget _input(TextEditingController c, String hint, {bool enabled = true, TextInputType? keyboard, ValueChanged<String>? onChanged}) {
    OutlineInputBorder border(Color color) => OutlineInputBorder(borderRadius: BorderRadius.circular(8), borderSide: BorderSide(color: color));
    return TextField(
      controller: c,
      enabled: enabled,
      keyboardType: keyboard,
      onChanged: onChanged,
      style: TextStyle(fontWeight: FontWeight.w600, color: enabled ? Bs.dark : Bs.muted),
      decoration: InputDecoration(
        hintText: hint,
        filled: !enabled,
        fillColor: Bs.light,
        contentPadding: const EdgeInsets.all(16),
        border: border(Bs.border),
        enabledBorder: border(Bs.border),
        disabledBorder: border(Bs.border),
        focusedBorder: border(const Color(0xFF86B7FE)),
      ),
    );
  }
}

// ---------------------------------------------------------------- certificates

class _Certificates extends ConsumerStatefulWidget {
  const _Certificates();

  @override
  ConsumerState<_Certificates> createState() => _CertificatesState();
}

class _CertificatesState extends ConsumerState<_Certificates> {
  String? _selectedId;
  bool _preview = false;
  final _certKey = GlobalKey();

  static const _cardBgs = [
    [Color(0xFFF0FDF4), Color(0xFFDCFCE7)],
    [Color(0xFFEFF6FF), Color(0xFFDBEAFE)],
    [Color(0xFFFFF0F3), Color(0xFFFFE4E6)],
  ];

  Future<void> _download(EnrolledCourse cert, String userName) async {
    if (cert.completion < 100) {
      await showAppAlert(
        context,
        title: 'Certificate Locked',
        message: '🔒 Certificate Download is Locked! Complete 100% of the course to download your official certificate.',
        kind: AlertKind.warning,
      );
      return;
    }
    try {
      // Tamil needs proper text shaping, which the pdf package lacks, so the
      // rendered certificate is captured as an image and placed on the page.
      final boundary = _certKey.currentContext!.findRenderObject()! as RenderRepaintBoundary;
      final image = await boundary.toImage(pixelRatio: 3);
      final png = (await image.toByteData(format: ui.ImageByteFormat.png))!.buffer.asUint8List();
      final doc = pw.Document()
        ..addPage(pw.Page(
          pageFormat: PdfPageFormat.a4.landscape,
          margin: const pw.EdgeInsets.all(24),
          build: (_) => pw.Center(child: pw.Image(pw.MemoryImage(png), fit: pw.BoxFit.contain)),
        ));
      final bytes = await doc.save();
      await Printing.layoutPdf(
        name: 'Certificate_${(userName.isEmpty ? 'Student' : userName).replaceAll(RegExp(r'\s+'), '_')}',
        format: PdfPageFormat.a4.landscape,
        onLayout: (_) async => bytes,
      );
    } catch (_) {
      if (mounted) showToast(context, 'Could not create the certificate PDF.', error: true);
    }
  }

  @override
  Widget build(BuildContext context) {
    final data = ref.watch(profileDataProvider).value ?? const ProfileData();
    final auth = ref.watch(authControllerProvider);
    final user = auth is SignedIn ? auth.user : null;
    final userName = user?.name ?? '';
    final org = user?.tenantName ?? '';

    if (_selectedId == null) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const Text('My Certificates', style: TextStyle(fontWeight: FontWeight.w700, fontSize: 16, color: Bs.dark)),
          const SizedBox(height: 16),
          if (data.courses.isEmpty)
            Container(
              padding: const EdgeInsets.symmetric(vertical: 48, horizontal: 16),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: Bs.light),
                boxShadow: shadowSm,
              ),
              child: const Column(
                children: [
                  Icon(Icons.workspace_premium_outlined, size: 40, color: Color(0x666C757D)),
                  SizedBox(height: 8),
                  Text('சான்றிதழ்கள் எதுவும் இல்லை', style: TextStyle(fontWeight: FontWeight.w700, color: Bs.secondary, fontSize: 16)),
                  SizedBox(height: 4),
                  Text('உங்களுக்குப் பாடங்கள் எதுவும் ஒதுக்கப்படவில்லை என்பதால் சான்றிதழ்கள் தற்சமயம் கிடைக்கவில்லை.',
                      textAlign: TextAlign.center, style: TextStyle(fontSize: 13, color: Bs.muted)),
                ],
              ),
            )
          else
            for (var i = 0; i < data.courses.length; i++) _courseCard(data.courses[i], i),
        ],
      );
    }

    final cert = data.courses.where((c) => c.id == _selectedId).firstOrNull;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Align(
          alignment: Alignment.centerLeft,
          child: OutlinedButton.icon(
            onPressed: () => setState(() => _selectedId = null),
            icon: const Icon(Icons.arrow_back, size: 16),
            label: const Text('பின்செல் (Back)', style: TextStyle(fontWeight: FontWeight.w600)),
            style: OutlinedButton.styleFrom(
              foregroundColor: Bs.dark,
              backgroundColor: Bs.light,
              side: const BorderSide(color: Bs.border),
              shape: const StadiumBorder(),
              visualDensity: VisualDensity.compact,
            ),
          ),
        ),
        const SizedBox(height: 16),
        if (cert != null) ...[
          if (cert.completion < 100 && !_preview) _locked(cert),
          if (cert.completion >= 100 || _preview) ...[
            if (_preview && cert.completion < 100)
              Container(
                margin: const EdgeInsets.only(bottom: 16),
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                decoration: BoxDecoration(color: Bs.warningSubtle, borderRadius: BorderRadius.circular(16)),
                child: Row(
                  children: [
                    const Icon(Icons.info, size: 16, color: Bs.warningEmphasis),
                    const SizedBox(width: 4),
                    const Expanded(
                      child: Text('Format Preview Only (Download Locked)',
                          style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700, color: Bs.warningEmphasis)),
                    ),
                    FilledButton(
                      onPressed: () => setState(() => _preview = false),
                      style: FilledButton.styleFrom(
                        backgroundColor: Bs.dark,
                        shape: const StadiumBorder(),
                        visualDensity: VisualDensity.compact,
                        padding: const EdgeInsets.symmetric(horizontal: 10),
                      ),
                      child: const Text('Back', style: TextStyle(fontSize: 12)),
                    ),
                  ],
                ),
              ),
            RepaintBoundary(key: _certKey, child: CertificateCard(cert: cert, userName: userName, org: org)),
            const SizedBox(height: 16),
            FilledButton.icon(
              onPressed: () => _download(cert, userName),
              icon: Icon(cert.completion >= 100 ? Icons.picture_as_pdf : Icons.lock, size: 20),
              label: Text(cert.completion >= 100 ? 'Download PDF Certificate' : 'Download Locked (Complete 100%)'),
              style: _pillStyle(cert.completion >= 100 ? Bs.primary : Bs.secondary.withValues(alpha: 0.75)),
            ),
          ],
        ],
      ],
    );
  }

  Widget _courseCard(EnrolledCourse c, int idx) {
    final done = c.completion == 100;
    return Padding(
      padding: const EdgeInsets.only(bottom: 16),
      child: Pressable(
        onTap: () => setState(() {
          _selectedId = c.id;
          _preview = false;
        }),
        child: Container(
          padding: const EdgeInsets.all(24),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(16),
            gradient: LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight, colors: _cardBgs[idx % 3]),
            boxShadow: const [BoxShadow(color: Color(0x0F000000), blurRadius: 20, offset: Offset(0, 8))],
          ),
          child: Row(
            children: [
              Container(
                width: 52,
                height: 52,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  gradient: LinearGradient(
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                    colors: done ? const [Color(0xFF34D399), Color(0xFF059669)] : const [Color(0xFF94A3B8), Color(0xFF475569)],
                  ),
                  boxShadow: shadowSm,
                ),
                child: Icon(done ? Icons.verified : Icons.lock, color: Colors.white, size: 28),
              ),
              const SizedBox(width: 16),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(c.name, style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 17.6, height: 1.3, color: Bs.dark)),
                    Text('${c.completion}% முடிந்தது', style: TextStyle(fontSize: 13, color: done ? Bs.success : Bs.muted)),
                  ],
                ),
              ),
              Icon(done ? Icons.chevron_right : Icons.lock, color: done ? Bs.success : Bs.secondary, size: 18),
            ],
          ),
        ),
      ),
    );
  }

  Widget _locked(EnrolledCourse c) => Container(
        padding: const EdgeInsets.symmetric(vertical: 24, horizontal: 16),
        decoration: BoxDecoration(color: Bs.light, borderRadius: BorderRadius.circular(16), border: Border.all(color: Bs.border)),
        child: Column(
          children: [
            const Icon(Icons.shield, size: 56, color: Bs.secondary),
            const SizedBox(height: 16),
            const Text('Certificate Locked', style: TextStyle(fontWeight: FontWeight.w700, fontSize: 18, color: Bs.dark)),
            const SizedBox(height: 4),
            Text.rich(
              TextSpan(
                style: const TextStyle(color: Bs.secondary, fontSize: 13),
                children: [
                  const TextSpan(text: 'You have completed '),
                  TextSpan(text: '${c.completion}%', style: const TextStyle(fontWeight: FontWeight.w700)),
                  const TextSpan(text: ' of '),
                  TextSpan(text: c.name, style: const TextStyle(fontStyle: FontStyle.italic)),
                  const TextSpan(text: '. Reach 100% to earn your verified certificate!'),
                ],
              ),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 16),
            ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 320),
              child: ProgressTrack(value: c.completion / 100, height: 12, color: Bs.warning, track: Bs.light),
            ),
            const SizedBox(height: 24),
            OutlinedButton.icon(
              onPressed: () => setState(() => _preview = true),
              icon: const Icon(Icons.visibility, size: 18),
              label: const Text('Preview Certificate Format', style: TextStyle(fontWeight: FontWeight.w700)),
              style: OutlinedButton.styleFrom(
                foregroundColor: Bs.primary,
                side: const BorderSide(color: Bs.primary),
                shape: const StadiumBorder(),
                padding: const EdgeInsets.symmetric(horizontal: 22, vertical: 10),
              ),
            ),
          ],
        ),
      );
}

/// The on-screen certificate (also what the PDF captures).
class CertificateCard extends StatelessWidget {
  const CertificateCard({super.key, required this.cert, required this.userName, required this.org});

  final EnrolledCourse cert;
  final String userName;
  final String org;

  @override
  Widget build(BuildContext context) {
    const corner = TextStyle(fontSize: 22);
    return Container(
      constraints: const BoxConstraints(minHeight: 340),
      decoration: BoxDecoration(
        gradient: const LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight, colors: [Color(0xFFFFFDF5), Colors.white]),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: const Color(0xFFF59E0B), width: 3),
        boxShadow: shadowLg,
      ),
      clipBehavior: Clip.antiAlias,
      child: Stack(
        children: [
          const Positioned(top: 14, left: 14, child: Text('🌟', style: corner)),
          const Positioned(top: 14, right: 14, child: Text('🎉', style: corner)),
          const Positioned(bottom: 14, left: 14, child: Text('🎈', style: corner)),
          const Positioned(bottom: 14, right: 14, child: Text('⭐', style: corner)),
          Padding(
            padding: const EdgeInsets.all(24),
            child: Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: const Color(0xE6FFFFFF),
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: const Color(0xFFFCD34D), width: 2),
                boxShadow: shadowSm,
              ),
              child: Column(
                children: [
                  ClipOval(child: Image.asset('assets/images/mascot.png', width: 50, height: 50, fit: BoxFit.contain)),
                  const SizedBox(height: 8),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
                    decoration: BoxDecoration(
                      color: Bs.warning.withValues(alpha: 0.25),
                      borderRadius: BorderRadius.circular(30),
                      border: Border.all(color: Bs.warning.withValues(alpha: 0.5)),
                    ),
                    child: const Text('🏆 சான்றிதழ் · OFFICIAL CERTIFICATE',
                        textAlign: TextAlign.center, style: TextStyle(fontWeight: FontWeight.w700, fontSize: 11.5, color: Bs.warningEmphasis)),
                  ),
                  const SizedBox(height: 8),
                  const Text('நிறைவு சான்றிதழ்', style: TextStyle(fontWeight: FontWeight.w700, fontSize: 22, color: Bs.primary)),
                  const Text('சான்றளிக்கப்படுவது என்னவென்றால்', style: TextStyle(fontSize: 13, color: Bs.muted)),
                  const SizedBox(height: 16),
                  Text(userName.isEmpty ? 'மாணவர் பெயர்' : userName,
                      textAlign: TextAlign.center, style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 26, color: Color(0xFF4C1D95))),
                  const SizedBox(height: 4),
                  Container(height: 3, width: 130, decoration: BoxDecoration(color: Bs.warning, borderRadius: BorderRadius.circular(10))),
                  const SizedBox(height: 8),
                  const Text('வெற்றிகரமாக இப்பாடத்திட்டத்தை நிறைவு செய்துள்ளார்',
                      textAlign: TextAlign.center, style: TextStyle(fontSize: 13, color: Bs.muted)),
                  const SizedBox(height: 16),
                  Text(cert.name, textAlign: TextAlign.center, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 18, color: Bs.success)),
                  const SizedBox(height: 4),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
                    decoration: BoxDecoration(color: Bs.light, borderRadius: BorderRadius.circular(30), border: Border.all(color: Bs.border)),
                    child: Text(org.isEmpty ? 'Ariga Public School' : org,
                        style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: Bs.secondary)),
                  ),
                  const SizedBox(height: 16),
                  const Divider(height: 1, color: Bs.slate200),
                  const SizedBox(height: 16),
                  Row(
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Text('வழங்கப்பட்ட நாள்', style: TextStyle(fontSize: 10.4, fontWeight: FontWeight.w700, color: Bs.muted)),
                            Text(cert.certDate, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 13, color: Bs.dark)),
                          ],
                        ),
                      ),
                      Container(
                        width: 46,
                        height: 46,
                        decoration: BoxDecoration(
                          color: Bs.warning,
                          shape: BoxShape.circle,
                          border: Border.all(color: Colors.white, width: 3),
                          boxShadow: shadowMd,
                        ),
                        child: const Icon(Icons.star, color: Colors.white, size: 24),
                      ),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.end,
                          children: [
                            const Text('சரிபார்க்கப்பட்ட எண்', style: TextStyle(fontSize: 10.4, fontWeight: FontWeight.w700, color: Bs.muted)),
                            Text('#YAP-${cert.certId}', style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 13, color: Bs.primary)),
                          ],
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
          if (cert.completion < 100)
            Positioned.fill(
              child: IgnorePointer(
                child: Center(
                  child: Transform.rotate(
                    angle: -25 * 3.14159 / 180,
                    child: Opacity(
                      opacity: 0.14,
                      child: Container(
                        padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 8),
                        decoration: BoxDecoration(border: Border.all(color: Bs.danger, width: 4), borderRadius: BorderRadius.circular(16)),
                        child: const Text('PREVIEW · NOT VALID', style: TextStyle(fontSize: 30, fontWeight: FontWeight.w800, color: Bs.danger)),
                      ),
                    ),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

// ---------------------------------------------------------------- stats

class _Stats extends ConsumerStatefulWidget {
  const _Stats();

  @override
  ConsumerState<_Stats> createState() => _StatsState();
}

class _StatsState extends ConsumerState<_Stats> {
  String _selected = 'all';

  @override
  Widget build(BuildContext context) {
    final d = ref.watch(profileDataProvider).value ?? const ProfileData();
    if (d.courses.isEmpty) return const SizedBox.shrink();
    final overall = _selected == 'all';
    final course = d.courses.where((c) => c.id == _selected).firstOrNull;
    final accuracy = overall ? d.accuracy : (course?.accuracy ?? 0);
    final streak = overall ? d.streakDays : (course?.streakDays ?? 0);
    final correct = overall ? d.correctAnswers : (course?.correctAnswers ?? 0);
    final wrong = overall ? d.wrongAnswers : (course?.wrongAnswers ?? 0);
    final totalQ = overall ? d.questionsAnswered : (course?.questionsAnswered ?? 0);
    final mastery = overall ? d.skillMastery : (course?.skillMastery ?? const <SkillMastery>[]);

    Widget pill(String label, bool active, Color activeColor, VoidCallback onTap) => Material(
          color: active ? activeColor : Bs.light,
          shape: StadiumBorder(side: BorderSide(color: active ? activeColor : Bs.border)),
          child: InkWell(
            customBorder: const StadiumBorder(),
            onTap: onTap,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
              child: Text(label, style: TextStyle(fontWeight: FontWeight.w600, fontSize: 13, color: active ? Colors.white : Bs.dark)),
            ),
          ),
        );

    Widget tile(IconData icon, Color color, Widget value, String label) => Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(color: Bs.light, borderRadius: BorderRadius.circular(16), border: Border.all(color: Bs.border)),
          child: Column(
            children: [
              Icon(icon, color: color, size: 28),
              const SizedBox(height: 4),
              DefaultTextStyle.merge(style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 24, color: Bs.dark), child: value),
              Text(label, style: const TextStyle(fontSize: 13, color: Bs.secondary, fontWeight: FontWeight.w600)),
            ],
          ),
        );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (d.courses.length > 1) ...[
          const Text('Course Statistics:', style: TextStyle(fontSize: 13, color: Bs.muted, fontWeight: FontWeight.w700)),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              pill('📊 Overall', overall, Bs.success, () => setState(() => _selected = 'all')),
              for (final c in d.courses) pill(c.name, _selected == c.id, Bs.primary, () => setState(() => _selected = c.id)),
            ],
          ),
          const Divider(height: 24),
        ],
        GridView.count(
          crossAxisCount: 2,
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          mainAxisSpacing: 16,
          crossAxisSpacing: 16,
          childAspectRatio: 1.25,
          children: [
            tile(Icons.track_changes, Bs.primary, Text('$accuracy%'), 'Accuracy'),
            tile(
              Icons.bolt,
              Bs.warning,
              Text.rich(TextSpan(text: '$streak ', children: const [
                TextSpan(text: 'Days', style: TextStyle(fontSize: 16, color: Bs.muted, fontWeight: FontWeight.w400)),
              ])),
              'Current Streak',
            ),
            tile(Icons.check_circle_outline, Bs.success, Text('$correct'), '✔️ Correct'),
            tile(Icons.cancel_outlined, Bs.danger, Text('$wrong'), '❌ Wrong'),
          ],
        ),
        const SizedBox(height: 24),
        if (totalQ > 0)
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: Bs.primary.withValues(alpha: 0.1),
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: Bs.primary.withValues(alpha: 0.25)),
            ),
            child: Column(
              children: [
                const Icon(Icons.check_circle, color: Bs.primary, size: 24),
                const SizedBox(height: 8),
                const Text('Total Questions Answered', style: TextStyle(fontWeight: FontWeight.w700, color: Bs.primary)),
                Text('$totalQ', style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 30, color: Bs.primary)),
                Text('$correct Correct · $wrong Wrong', style: const TextStyle(fontSize: 12.5, color: Bs.muted)),
              ],
            ),
          )
        else
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(color: Bs.light, borderRadius: BorderRadius.circular(16), border: Border.all(color: Bs.border)),
            child: const Column(
              children: [
                Icon(Icons.article_outlined, color: Bs.muted, size: 24),
                SizedBox(height: 8),
                Text('No quiz activity yet. Start a chapter to see stats!',
                    textAlign: TextAlign.center, style: TextStyle(fontWeight: FontWeight.w600, color: Bs.muted)),
              ],
            ),
          ),
        if (mastery.isNotEmpty) ...[
          const SizedBox(height: 24),
          const Text('Skill Mastery (திறன் அறிக்கை)', style: TextStyle(fontWeight: FontWeight.w700, fontSize: 16, color: Bs.dark)),
          const SizedBox(height: 16),
          for (final s in mastery) _bar(s.topic, '${s.mastery}%', s.mastery / 100, s.color, 12),
        ],
        if (overall && d.courses.length > 1) ...[
          const SizedBox(height: 24),
          const Text('📚 Course Progress', style: TextStyle(fontWeight: FontWeight.w700, fontSize: 16, color: Bs.dark)),
          const SizedBox(height: 16),
          for (final c in d.courses) _bar(c.name, '${c.completion}%', c.completion / 100, Bs.primary, 10, small: true),
        ],
      ],
    );
  }

  Widget _bar(String label, String value, double v, Color color, double height, {bool small = false}) => Padding(
        padding: const EdgeInsets.only(bottom: 16),
        child: Column(
          children: [
            Row(
              children: [
                Expanded(child: Text(label, style: TextStyle(fontWeight: FontWeight.w600, color: Bs.dark, fontSize: small ? 13 : 15))),
                Text(value, style: TextStyle(fontWeight: FontWeight.w700, color: color, fontSize: small ? 13 : 15)),
              ],
            ),
            const SizedBox(height: 4),
            ProgressTrack(value: v, height: height, color: color, track: Bs.light),
          ],
        ),
      );
}

// ---------------------------------------------------------------- help & support

class _Help extends ConsumerStatefulWidget {
  const _Help();

  @override
  ConsumerState<_Help> createState() => _HelpState();
}

class _HelpState extends ConsumerState<_Help> {
  static const _categories = {
    'general': 'General Inquiry',
    'technical': 'Technical Issue / Bug',
    'content': 'Course Content / Error',
    'billing': 'Billing / Account',
  };
  static const _priorities = {
    'low': 'Low (Not urgent)',
    'normal': 'Normal',
    'high': 'High (Needs quick fix)',
    'urgent': 'Urgent (Blocking my progress)',
  };

  List<Map<String, dynamic>> _tickets = [];
  bool _viewing = false;
  bool _submitting = false;
  String _success = '';
  String _error = '';
  String _category = 'general';
  String _priority = 'normal';
  final _subject = TextEditingController();
  final _message = TextEditingController();
  Timer? _timer;

  @override
  void initState() {
    super.initState();
    _fetch();
  }

  @override
  void dispose() {
    _timer?.cancel();
    _subject.dispose();
    _message.dispose();
    super.dispose();
  }

  Future<void> _fetch() async {
    try {
      final t = await ref.read(learningRepositoryProvider).myTickets();
      if (mounted) setState(() => _tickets = t);
    } catch (_) {}
  }

  Future<void> _submit() async {
    if (_subject.text.trim().isEmpty || _message.text.trim().isEmpty) {
      setState(() => _error = 'Subject and message are required.');
      return;
    }
    setState(() {
      _submitting = true;
      _error = '';
      _success = '';
    });
    try {
      final res = await ref.read(learningRepositoryProvider).submitTicket({
        'subject': _subject.text,
        'message': _message.text,
        'category': _category,
        'priority': _priority,
      });
      if (!mounted) return;
      setState(() {
        _submitting = false;
        _success = firstStr([res['message'], 'Ticket submitted successfully!']);
        _subject.clear();
        _message.clear();
        _category = 'general';
        _priority = 'normal';
      });
      _fetch();
      _timer = Timer(const Duration(seconds: 2), () {
        if (mounted) {
          setState(() {
            _success = '';
            _viewing = true;
          });
        }
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _submitting = false;
        _error = 'Failed to submit ticket. Please try again.';
      });
    }
  }

  static String _shortDate(Object? v) {
    final d = DateTime.tryParse(str(v));
    return d == null ? '' : DateFormat('M/d/yy').format(d.toLocal());
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Container(
          padding: const EdgeInsets.only(bottom: 8),
          margin: const EdgeInsets.only(bottom: 24),
          decoration: const BoxDecoration(border: Border(bottom: BorderSide(color: Bs.border))),
          child: Row(
            children: [
              const Icon(Icons.help_outline, color: Bs.primary, size: 20),
              const SizedBox(width: 8),
              Expanded(
                child: Text(_viewing ? 'My Support Tickets' : 'Need Help?',
                    style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 18, color: Bs.dark)),
              ),
              OutlinedButton.icon(
                onPressed: () => setState(() => _viewing = !_viewing),
                icon: Icon(_viewing ? Icons.add : Icons.format_list_bulleted, size: 16),
                label: Text(_viewing ? 'New Ticket' : 'View My Tickets', style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 12.5)),
                style: OutlinedButton.styleFrom(
                  foregroundColor: Bs.secondary,
                  side: const BorderSide(color: Bs.secondary),
                  shape: const StadiumBorder(),
                  visualDensity: VisualDensity.compact,
                ),
              ),
            ],
          ),
        ),
        if (_success.isNotEmpty) _alert(_success, success: true),
        if (_error.isNotEmpty) _alert(_error, success: false),
        if (!_viewing) _form() else _list(),
      ],
    );
  }

  InputDecoration _deco(String hint, {double radius = 30}) {
    OutlineInputBorder b(Color c) => OutlineInputBorder(borderRadius: BorderRadius.circular(radius), borderSide: BorderSide(color: c));
    return InputDecoration(
      hintText: hint,
      filled: true,
      fillColor: Colors.white,
      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
      border: b(Bs.border),
      enabledBorder: b(Bs.border),
      focusedBorder: b(const Color(0xFF86B7FE)),
    );
  }

  Widget _label(String text, {bool required = false}) => Padding(
        padding: const EdgeInsets.only(bottom: 6),
        child: Text.rich(TextSpan(
          text: text,
          style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w700, color: Bs.dark),
          children: [if (required) const TextSpan(text: ' *', style: TextStyle(color: Bs.danger))],
        )),
      );

  Widget _form() => Container(
        padding: const EdgeInsets.all(24),
        decoration: BoxDecoration(color: Bs.light, borderRadius: BorderRadius.circular(16), border: Border.all(color: Bs.border)),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const Text('If you face any issues or need guidance on learning, submit a ticket below and our admins will help you!',
                style: TextStyle(fontSize: 13, color: Bs.secondary)),
            const SizedBox(height: 24),
            _label('Subject', required: true),
            TextField(controller: _subject, decoration: _deco('E.g., App is crashing on level 2')),
            const SizedBox(height: 16),
            _label('Category'),
            DropdownButtonFormField<String>(
              initialValue: _category,
              isExpanded: true,
              decoration: _deco(''),
              items: [for (final e in _categories.entries) DropdownMenuItem(value: e.key, child: Text(e.value))],
              onChanged: (v) => setState(() => _category = v ?? 'general'),
            ),
            const SizedBox(height: 16),
            _label('Priority'),
            DropdownButtonFormField<String>(
              initialValue: _priority,
              isExpanded: true,
              decoration: _deco(''),
              items: [for (final e in _priorities.entries) DropdownMenuItem(value: e.key, child: Text(e.value))],
              onChanged: (v) => setState(() => _priority = v ?? 'normal'),
            ),
            const SizedBox(height: 16),
            _label('Describe your issue', required: true),
            TextField(controller: _message, minLines: 4, maxLines: 6, decoration: _deco('Please provide details about the issue...', radius: 16)),
            const SizedBox(height: 24),
            FilledButton(
              onPressed: _submitting ? null : _submit,
              style: _pillStyle(Bs.primary),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: _submitting
                    ? const [
                        SizedBox.square(dimension: 16, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white)),
                        SizedBox(width: 8),
                        Text('Submitting...'),
                      ]
                    : const [Icon(Icons.send, size: 18), SizedBox(width: 8), Text('Submit Ticket')],
              ),
            ),
          ],
        ),
      );

  Widget _list() {
    if (_tickets.isEmpty) {
      return Padding(
        padding: const EdgeInsets.symmetric(vertical: 48),
        child: Column(
          children: [
            const Icon(Icons.inbox_outlined, size: 40, color: Bs.muted),
            const SizedBox(height: 8),
            const Text("You haven't submitted any tickets yet.", style: TextStyle(color: Bs.muted)),
            const SizedBox(height: 8),
            OutlinedButton(
              onPressed: () => setState(() => _viewing = false),
              style: OutlinedButton.styleFrom(
                foregroundColor: Bs.primary,
                side: const BorderSide(color: Bs.primary),
                shape: const StadiumBorder(),
                visualDensity: VisualDensity.compact,
              ),
              child: const Text('Submit your first ticket', style: TextStyle(fontWeight: FontWeight.w600)),
            ),
          ],
        ),
      );
    }
    return Column(
      children: [
        for (final t in _tickets)
          Container(
            margin: const EdgeInsets.only(bottom: 16),
            clipBehavior: Clip.antiAlias,
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: Bs.border),
              boxShadow: shadowSm,
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(child: Text(str(t['subject']), style: const TextStyle(fontWeight: FontWeight.w700, color: Bs.dark))),
                      const SizedBox(width: 8),
                      _statusBadge(str(t['status'])),
                    ],
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
                  child: Row(
                    children: [
                      _metaBadge(Icons.sell, str(t['category'])),
                      const SizedBox(width: 8),
                      _metaBadge(Icons.flag, str(t['priority'])),
                      const Spacer(),
                      const Icon(Icons.schedule, size: 13, color: Bs.muted),
                      const SizedBox(width: 4),
                      Text(_shortDate(t['created_at']), style: const TextStyle(fontSize: 12, color: Bs.muted)),
                    ],
                  ),
                ),
                if (str(t['admin_reply']).isNotEmpty)
                  Container(
                    padding: const EdgeInsets.all(12),
                    decoration: const BoxDecoration(color: Bs.light, border: Border(top: BorderSide(color: Bs.border))),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Icon(Icons.how_to_reg, color: Bs.success, size: 20),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text.rich(TextSpan(
                                text: 'Admin Reply ',
                                style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w700, color: Bs.success),
                                children: [
                                  TextSpan(
                                    text: '(${_shortDate(t['replied_at'])})',
                                    style: const TextStyle(fontWeight: FontWeight.w400, color: Bs.muted),
                                  ),
                                  const TextSpan(text: ':'),
                                ],
                              )),
                              const SizedBox(height: 4),
                              Text(str(t['admin_reply']), style: const TextStyle(fontSize: 13, color: Bs.dark)),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
              ],
            ),
          ),
      ],
    );
  }

  Widget _statusBadge(String status) {
    final (bg, fg) = switch (status) {
      'open' => (Bs.warning, Bs.dark),
      'in_progress' => (Bs.info, Colors.white),
      'resolved' => (Bs.success, Colors.white),
      'closed' => (Bs.secondary, Colors.white),
      _ => (Bs.secondary, Colors.white),
    };
    return Pill(status.toUpperCase(), background: bg, color: fg);
  }

  Widget _metaBadge(IconData icon, String text) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 3),
        decoration: BoxDecoration(color: Bs.light, borderRadius: BorderRadius.circular(6), border: Border.all(color: Bs.border)),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 11, color: Bs.secondary),
            const SizedBox(width: 4),
            Text(text, style: const TextStyle(fontSize: 11.5, color: Bs.secondary, fontWeight: FontWeight.w700)),
          ],
        ),
      );
}
