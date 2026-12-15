// The "Tamil palm-leaf manuscript scroll" look of the Ionic login and signup
// pages (mobile/src/app/components/login/login.css), rebuilt as widgets.
//
// Sizes follow the CSS: the phone values (max-width: 480px) when the screen is
// narrow, the regular values otherwise. The Ionic page's opening animations
// (scroll unroll, blur-in, floating logo) are left out so the screen appears
// at once.

import 'package:google_fonts/google_fonts.dart';
import 'package:material_ui/material_ui.dart';

class Manuscript {
  Manuscript._();

  static const ink = Color(0xFF3D1C06);
  static const inkDeep = Color(0xFF2D1405);
  static const sepia = Color(0xFF7B3F11);
  static const brown = Color(0xFF8B4513);
  static const gold = Color(0xFFD4AC0D);
  static const error = Color(0xFFB91C1C);
  static const link = Color(0xFF7B241C);
  static const paper = Color(0xFFFFFDF7);
  static const inputFill = Color(0xFFFFFDF5);

  /// CSS `cubic-bezier(0.16, 1, 0.3, 1)`, used by every animation on the page.
  static const ease = Cubic(0.16, 1, 0.3, 1);

  static TextStyle text(double size, FontWeight weight, Color color, {double? letterSpacing}) =>
      GoogleFonts.balooThambi2(
        fontSize: size,
        fontWeight: weight,
        color: color,
        letterSpacing: letterSpacing,
        height: 1.3,
      );

  /// True for phone-width screens: the CSS `max-width: 480px` block.
  static bool isCompact(BuildContext context) => MediaQuery.sizeOf(context).width <= 480;
}

/// Temple artwork backdrop with the cream overlay and dotted pattern.
class ManuscriptBackground extends StatelessWidget {
  const ManuscriptBackground({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Stack(
      fit: StackFit.expand,
      children: [
        const ColoredBox(color: Color(0xFFFAF6EE)),
        Image.asset(
          'assets/images/login_bg.jpg',
          fit: BoxFit.cover,
          alignment: Alignment.center,
          gaplessPlayback: true,
        ),
        // linear-gradient(rgba(250, 246, 238, 0.45), ...) on screens under 992px
        const ColoredBox(color: Color(0x73FAF6EE)),
        const CustomPaint(painter: _DotPatternPainter()),
        child,
      ],
    );
  }
}

class _DotPatternPainter extends CustomPainter {
  const _DotPatternPainter();

  @override
  void paint(Canvas canvas, Size size) {
    final a = Paint()..color = const Color(0x0A8B4513); // rgba(139, 69, 19, 0.04)
    final b = Paint()..color = const Color(0x085C2D0E); // rgba(92, 45, 14, 0.03)
    for (double y = 0; y < size.height + 32; y += 32) {
      for (double x = 0; x < size.width + 32; x += 32) {
        canvas.drawCircle(Offset(x, y), 1.5, a);
        canvas.drawCircle(Offset(x + 16, y + 16), 1.5, b);
      }
    }
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

/// The parchment card between two wooden rollers.
class ManuscriptScroll extends StatelessWidget {
  const ManuscriptScroll({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    final compact = Manuscript.isCompact(context);
    final screenWidth = MediaQuery.sizeOf(context).width;

    // .scroll-wrapper is 94% wide on phones and at most 455px otherwise;
    // the rollers stick out past the card by 18px (phone) or 30px each side.
    final overhang = compact ? 18.0 : 30.0;
    final cardWidth = compact ? (screenWidth - 20) * 0.94 : (screenWidth - 40 - 2 * overhang).clamp(0.0, 455.0);
    final rollerHeight = compact ? 30.0 : 38.0;
    final knobHeight = compact ? 34.0 : 42.0;
    // The card slides 14px under each roller (margin: -14px).
    final cardInset = (knobHeight - rollerHeight) / 2 + rollerHeight - 14;
    final roller = _WoodenRoller(compact: compact, height: knobHeight);

    return SizedBox(
      width: cardWidth + 2 * overhang,
      child: Stack(
        children: [
          Padding(
            padding: EdgeInsets.symmetric(vertical: cardInset, horizontal: overhang),
            child: _ParchmentCard(compact: compact, child: child),
          ),
          Positioned(top: 0, left: 0, right: 0, child: roller),
          Positioned(bottom: 0, left: 0, right: 0, child: roller),
        ],
      ),
    );
  }
}

class _WoodenRoller extends StatelessWidget {
  const _WoodenRoller({required this.compact, required this.height});

  final bool compact;
  final double height;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: height,
      child: Row(
        children: [
          _Knob(compact: compact),
          Expanded(
            child: Container(
              height: compact ? 28 : 32,
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: const Color(0xFF1A0B03), width: 1.5),
                gradient: const LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [
                    Color(0xFF1F0A02),
                    Color(0xFF4A230B),
                    Color(0xFF7B3F11),
                    Color(0xFFD4A76A),
                    Color(0xFF7B3F11),
                    Color(0xFF4A230B),
                    Color(0xFF1F0A02),
                  ],
                  stops: [0, 0.2, 0.4, 0.52, 0.7, 0.85, 1],
                ),
                boxShadow: const [BoxShadow(color: Color(0x99000000), offset: Offset(0, 8), blurRadius: 18)],
              ),
            ),
          ),
          _Knob(compact: compact),
        ],
      ),
    );
  }
}

class _Knob extends StatelessWidget {
  const _Knob({required this.compact});

  final bool compact;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: compact ? 18 : 26,
      height: compact ? 34 : 42,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(9),
        border: Border.all(color: const Color(0xFF2D1405), width: 2),
        gradient: const LinearGradient(
          colors: [Color(0xFF1A0B03), Color(0xFF4A230B), Color(0xFF7B3F11), Color(0xFF2D1405)],
          stops: [0, 0.35, 0.7, 1],
        ),
        boxShadow: const [BoxShadow(color: Color(0x99000000), offset: Offset(0, 6), blurRadius: 12)],
      ),
      alignment: Alignment.center,
      // .knob::before: the carved inner ring
      child: Container(
        width: compact ? 9 : 13,
        height: compact ? 20 : 26,
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(5),
          border: Border.all(color: const Color(0x80D4A76A), width: 1.5),
          gradient: const LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [Color(0x33FFFFFF), Color(0x00FFFFFF)],
          ),
        ),
      ),
    );
  }
}

/// .scroll-parchment-card: torn (deckle) side edges, ruled lines, golden
/// edge shading, drop shadow and the two binding holes.
class _ParchmentCard extends StatelessWidget {
  const _ParchmentCard({required this.compact, required this.child});

  final bool compact;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return CustomPaint(
      painter: _ParchmentPainter(lineGap: compact ? 25 : 27),
      child: ClipPath(
        clipper: const _DeckleClipper(),
        child: Stack(
          children: [
            Padding(
              padding: compact
                  ? const EdgeInsets.fromLTRB(16, 20, 16, 16)
                  : const EdgeInsets.fromLTRB(34, 34, 34, 28),
              child: child,
            ),
            const Positioned(top: 26, left: 28, child: _BindingHole()),
            const Positioned(top: 26, right: 28, child: _BindingHole()),
          ],
        ),
      ),
    );
  }
}

// clip-path: polygon(...) from login.css, as fractions of width and height.
const _deckle = <(double, double)>[
  (0.008, 0), (0.992, 0),
  (0.98, 0.08), (0.995, 0.16), (0.982, 0.24), (0.995, 0.32), (0.982, 0.40), (0.995, 0.48),
  (0.982, 0.56), (0.995, 0.64), (0.982, 0.72), (0.995, 0.80), (0.98, 0.88), (0.992, 1),
  (0.008, 1),
  (0.02, 0.88), (0.005, 0.80), (0.018, 0.72), (0.005, 0.64), (0.018, 0.56), (0.005, 0.48),
  (0.018, 0.40), (0.005, 0.32), (0.018, 0.24), (0.005, 0.16), (0.02, 0.08),
];

Path _decklePath(Size s) {
  final path = Path()..moveTo(_deckle.first.$1 * s.width, _deckle.first.$2 * s.height);
  for (final (x, y) in _deckle.skip(1)) {
    path.lineTo(x * s.width, y * s.height);
  }
  return path..close();
}

class _DeckleClipper extends CustomClipper<Path> {
  const _DeckleClipper();

  @override
  Path getClip(Size size) => _decklePath(size);

  @override
  bool shouldReclip(covariant CustomClipper<Path> oldClipper) => false;
}

class _ParchmentPainter extends CustomPainter {
  _ParchmentPainter({required this.lineGap});

  final double lineGap;

  @override
  void paint(Canvas canvas, Size size) {
    final path = _decklePath(size);

    // filter: drop-shadow(0 18px 35px rgba(45, 20, 5, 0.45))
    canvas.drawPath(
      path.shift(const Offset(0, 18)),
      Paint()
        ..color = const Color(0x732D1405)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 17.5),
    );

    canvas.save();
    canvas.clipPath(path);
    canvas.drawRect(Offset.zero & size, Paint()..color = Manuscript.paper);

    // repeating-linear-gradient ruling lines
    final line = Paint()..color = const Color(0x148B4513);
    for (double y = lineGap - 1; y < size.height; y += lineGap) {
      canvas.drawRect(Rect.fromLTWH(0, y, size.width, 1), line);
    }

    // inset ±16px 0 24px rgba(184, 134, 11, 0.18): golden side shading
    const edge = 34.0;
    const gold = Color(0x2EB8860B);
    canvas.drawRect(
      Rect.fromLTWH(0, 0, edge, size.height),
      Paint()..shader = const LinearGradient(colors: [gold, Color(0x00B8860B)]).createShader(Rect.fromLTWH(0, 0, edge, size.height)),
    );
    canvas.drawRect(
      Rect.fromLTWH(size.width - edge, 0, edge, size.height),
      Paint()
        ..shader = const LinearGradient(colors: [Color(0x00B8860B), gold])
            .createShader(Rect.fromLTWH(size.width - edge, 0, edge, size.height)),
    );
    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant _ParchmentPainter oldDelegate) => oldDelegate.lineGap != lineGap;
}

class _BindingHole extends StatelessWidget {
  const _BindingHole();

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 15,
      height: 15,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        border: Border.all(color: const Color(0xFF2D1405), width: 1.5),
        gradient: const RadialGradient(
          colors: [Color(0xFF2D1405), Color(0xFF6E2C08), Color(0xFFB8860B)],
          stops: [0, 0.5, 1],
        ),
        boxShadow: const [BoxShadow(color: Color(0x80FFFFFF), offset: Offset(0, 1), blurRadius: 2)],
      ),
    );
  }
}

/// Round wooden "த" stamp (.logo-badge).
class ManuscriptLogo extends StatelessWidget {
  const ManuscriptLogo({super.key});

  @override
  Widget build(BuildContext context) {
    final compact = Manuscript.isCompact(context);
    final size = compact ? 50.0 : 68.0;
    return Container(
      width: size,
      height: size,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        border: Border.all(color: Manuscript.gold, width: 3),
        gradient: const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Color(0xFF3D1C06), Color(0xFF6E2C08), Color(0xFF8B4513)],
        ),
        boxShadow: const [
          BoxShadow(color: Color(0x476E2C08), spreadRadius: 4),
          BoxShadow(color: Color(0x733D1C06), offset: Offset(0, 10), blurRadius: 22),
        ],
      ),
      child: Text(
        'த',
        style: Manuscript.text(compact ? 28 : 38, FontWeight.w800, const Color(0xFFFFF8E7)).copyWith(
          height: 1,
          shadows: const [Shadow(color: Color(0x80000000), offset: Offset(0, 2), blurRadius: 6)],
        ),
      ),
    );
  }
}

/// Logo, "தமிழ் யாப்பு" title and subtitle (.login-header).
class ManuscriptHeader extends StatelessWidget {
  const ManuscriptHeader({super.key, this.title = 'தமிழ் யாப்பு', this.subtitle = '📜 சங்கத் தமிழ் இலக்கண ஏடு'});

  final String title;
  final String subtitle;

  @override
  Widget build(BuildContext context) {
    final compact = Manuscript.isCompact(context);
    return Padding(
      padding: EdgeInsets.only(bottom: compact ? 10 : 18),
      child: Column(
        children: [
          const ManuscriptLogo(),
          SizedBox(height: compact ? 4 : 8),
          Text(
            title,
            textAlign: TextAlign.center,
            style: Manuscript.text(compact ? 20 : 26, FontWeight.w800, Manuscript.ink, letterSpacing: -0.3)
                .copyWith(shadows: const [Shadow(color: Color(0x99FFFFFF), offset: Offset(0, 1), blurRadius: 1)]),
          ),
          const SizedBox(height: 3),
          Text(
            subtitle,
            textAlign: TextAlign.center,
            style: Manuscript.text(compact ? 11 : 13.5, FontWeight.w700, Manuscript.sepia, letterSpacing: 0.5),
          ),
        ],
      ),
    );
  }
}

/// Labelled sandalwood input with an emoji icon, gold focus glow and an
/// optional show/hide toggle for passwords (.form-group / .input-wrapper).
class ManuscriptField extends StatefulWidget {
  const ManuscriptField({
    super.key,
    required this.label,
    required this.icon,
    required this.controller,
    required this.hint,
    this.focusNode,
    this.errorText,
    this.obscure = false,
    this.onToggleObscure,
    this.keyboardType,
    this.textInputAction,
    this.autofillHints,
    this.onSubmitted,
  });

  final String label;
  final String icon;
  final String hint;
  final TextEditingController controller;
  final FocusNode? focusNode;
  final String? errorText;
  final bool obscure;
  final VoidCallback? onToggleObscure;
  final TextInputType? keyboardType;
  final TextInputAction? textInputAction;
  final Iterable<String>? autofillHints;
  final ValueChanged<String>? onSubmitted;

  @override
  State<ManuscriptField> createState() => _ManuscriptFieldState();
}

class _ManuscriptFieldState extends State<ManuscriptField> {
  FocusNode? _ownFocus;
  FocusNode get _focus => widget.focusNode ?? (_ownFocus ??= FocusNode());

  @override
  void initState() {
    super.initState();
    _focus.addListener(_onFocus);
  }

  void _onFocus() => setState(() {});

  @override
  void dispose() {
    _focus.removeListener(_onFocus);
    _ownFocus?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final compact = Manuscript.isCompact(context);
    final focused = _focus.hasFocus;
    final invalid = widget.errorText != null;
    final radius = BorderRadius.circular(compact ? 14 : 18);
    final borderColor = invalid ? Manuscript.error : (focused ? Manuscript.gold : Manuscript.brown);
    final fill = invalid ? const Color(0xFFFEF2F2) : (focused ? Colors.white : Manuscript.inputFill);
    OutlineInputBorder border(Color c) =>
        OutlineInputBorder(borderRadius: radius, borderSide: BorderSide(color: c, width: 1.6));

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.only(left: 4, bottom: 5),
          child: Text(
            widget.label,
            style: Manuscript.text(compact ? 11.5 : 13, FontWeight.w800, Manuscript.ink, letterSpacing: 0.3),
          ),
        ),
        AnimatedContainer(
          duration: const Duration(milliseconds: 250),
          decoration: BoxDecoration(
            borderRadius: radius,
            boxShadow: focused && !invalid
                ? const [
                    BoxShadow(color: Color(0x52D4AC0D), spreadRadius: 4),
                    BoxShadow(color: Color(0x296E2C08), offset: Offset(0, 4), blurRadius: 14),
                  ]
                : const [],
          ),
          child: TextField(
            controller: widget.controller,
            focusNode: _focus,
            obscureText: widget.obscure,
            keyboardType: widget.keyboardType,
            textInputAction: widget.textInputAction,
            autofillHints: widget.autofillHints,
            onSubmitted: widget.onSubmitted,
            cursorColor: Manuscript.brown,
            style: Manuscript.text(compact ? 13 : 15, FontWeight.w700, Manuscript.inkDeep).copyWith(height: 1.4),
            decoration: InputDecoration(
              isDense: true,
              filled: true,
              fillColor: fill,
              hintText: widget.hint,
              hintStyle: Manuscript.text(compact ? 13 : 15, FontWeight.w500, Manuscript.brown.withValues(alpha: 0.65)),
              contentPadding: EdgeInsets.symmetric(vertical: compact ? 14 : 17),
              prefixIcon: SizedBox(
                width: compact ? 36 : 46,
                child: Center(child: Text(widget.icon, style: TextStyle(fontSize: compact ? 14 : 16))),
              ),
              prefixIconConstraints: BoxConstraints(minWidth: compact ? 36 : 46),
              suffixIcon: widget.onToggleObscure == null
                  ? null
                  : GestureDetector(
                      onTap: widget.onToggleObscure,
                      behavior: HitTestBehavior.opaque,
                      child: SizedBox(
                        width: compact ? 34 : 44,
                        child: Center(
                          child: Text(
                            widget.obscure ? '👁️' : '👁️‍🗨️',
                            style: TextStyle(fontSize: compact ? 14 : 15),
                          ),
                        ),
                      ),
                    ),
              suffixIconConstraints: BoxConstraints(minWidth: compact ? 34 : 44),
              enabledBorder: border(borderColor),
              focusedBorder: border(borderColor),
              border: border(borderColor),
            ),
          ),
        ),
        if (invalid)
          Padding(
            padding: const EdgeInsets.only(left: 6, top: 3),
            child: Text(widget.errorText!, style: Manuscript.text(11, FontWeight.w700, Manuscript.error)),
          ),
      ],
    );
  }
}

/// .alert.alert-danger
class ManuscriptAlert extends StatelessWidget {
  const ManuscriptAlert({super.key, required this.message, this.success = false});

  final String message;

  /// `.alert-success` (parchment gold) instead of `.alert-danger`.
  final bool success;

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      decoration: BoxDecoration(
        color: success ? const Color(0xFFFEF3C7) : const Color(0xFFFEF2F2),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: success ? const Color(0x4D8B4513) : const Color(0x40B91C1C)),
      ),
      child: Row(
        children: [
          Text(success ? '✓' : '⚠️', style: const TextStyle(fontSize: 13)),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              message,
              style: Manuscript.text(12.5, FontWeight.w700, success ? const Color(0xFF3D1C06) : const Color(0xFF7F1D1D)),
            ),
          ),
        ],
      ),
    );
  }
}

/// Red-gold "wax seal" submit button (.btn-submit).
class WaxSealButton extends StatelessWidget {
  const WaxSealButton({
    super.key,
    required this.label,
    required this.onPressed,
    this.loading = false,
    this.loadingLabel = 'சரிபார்க்கிறது...',
  });

  final String label;
  final String loadingLabel;
  final VoidCallback? onPressed;
  final bool loading;

  @override
  Widget build(BuildContext context) {
    final compact = Manuscript.isCompact(context);
    final enabled = onPressed != null && !loading;
    final radius = BorderRadius.circular(compact ? 14 : 16);
    final textColor = enabled ? Manuscript.inputFill : const Color(0xFF6B7280);

    return Padding(
      padding: EdgeInsets.only(top: compact ? 2 : 6),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 250),
        decoration: BoxDecoration(
          borderRadius: radius,
          color: enabled ? null : const Color(0xFFD1D5DB),
          gradient: enabled
              ? const LinearGradient(
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                  colors: [Color(0xFF7C2D12), Color(0xFF991B1B), Color(0xFFB91C1C), Color(0xFFD97706)],
                  stops: [0, 0.4, 0.7, 1],
                )
              : null,
          border: Border.all(color: enabled ? const Color(0xFFF59E0B) : Colors.transparent, width: 1.8),
          boxShadow: enabled
              ? const [BoxShadow(color: Color(0x667C2D12), offset: Offset(0, 8), blurRadius: 20)]
              : const [],
        ),
        child: Material(
          type: MaterialType.transparency,
          child: InkWell(
            borderRadius: radius,
            onTap: enabled ? onPressed : null,
            child: Padding(
              padding: EdgeInsets.symmetric(vertical: compact ? 10 : 12, horizontal: compact ? 18 : 24),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  if (loading) ...[
                    const SizedBox.square(
                      dimension: 16,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        color: Manuscript.inputFill,
                        backgroundColor: Color(0x4DFFFFFF),
                      ),
                    ),
                    const SizedBox(width: 10),
                  ],
                  Flexible(
                    child: Text(
                      loading ? loadingLabel : label,
                      textAlign: TextAlign.center,
                      style: Manuscript.text(compact ? 14 : 15, FontWeight.w800, textColor).copyWith(
                        height: 1.15,
                        shadows: enabled
                            ? const [Shadow(color: Color(0x66000000), offset: Offset(0, 1), blurRadius: 2)]
                            : null,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Bottom line with the sign-up/login link and the copyright (.login-footer).
class ManuscriptFooter extends StatelessWidget {
  const ManuscriptFooter({super.key, required this.prompt, required this.linkLabel, required this.onLink});

  final String prompt;
  final String linkLabel;
  final VoidCallback onLink;

  @override
  Widget build(BuildContext context) {
    final compact = Manuscript.isCompact(context);
    final size = compact ? 11.0 : 12.0;
    return Container(
      margin: EdgeInsets.only(top: compact ? 10 : 14),
      padding: EdgeInsets.only(top: compact ? 8 : 10),
      decoration: const BoxDecoration(border: Border(top: BorderSide(color: Color(0x2E8B4513)))),
      child: Column(
        children: [
          Wrap(
            alignment: WrapAlignment.center,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              Text(prompt, style: Manuscript.text(size, FontWeight.w700, Manuscript.ink)),
              const SizedBox(width: 4),
              GestureDetector(
                onTap: onLink,
                child: Text(linkLabel, style: Manuscript.text(size, FontWeight.w800, Manuscript.link)),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Text(
            '© 2026 தமிழ் யாப்பு. All rights reserved.',
            textAlign: TextAlign.center,
            style: Manuscript.text(size, FontWeight.w700, Manuscript.ink),
          ),
        ],
      ),
    );
  }
}

/// Full-screen page: backdrop + centred scroll that stays reachable above the keyboard.
class ManuscriptPage extends StatelessWidget {
  const ManuscriptPage({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    final compact = Manuscript.isCompact(context);
    return Scaffold(
      body: ManuscriptBackground(
        child: SafeArea(
          child: LayoutBuilder(
            builder: (context, constraints) => SingleChildScrollView(
              padding: EdgeInsets.symmetric(vertical: compact ? 12 : 20),
              child: ConstrainedBox(
                constraints: BoxConstraints(
                  minHeight: constraints.maxHeight - (compact ? 24 : 40),
                  minWidth: constraints.maxWidth,
                ),
                child: Center(child: ManuscriptScroll(child: child)),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
