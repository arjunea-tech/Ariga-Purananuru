import 'package:confetti/confetti.dart';
import 'package:flutter_widget_from_html_core/flutter_widget_from_html_core.dart';
import 'package:material_ui/material_ui.dart';
import 'package:url_launcher/url_launcher.dart';

import 'bs.dart';

/// Shrinks slightly while pressed, like the `.hover-lift:active { scale(0.95) }` cards.
class Pressable extends StatefulWidget {
  const Pressable({super.key, required this.child, this.onTap, this.scale = 0.96});

  final Widget child;
  final VoidCallback? onTap;
  final double scale;

  @override
  State<Pressable> createState() => _PressableState();
}

class _PressableState extends State<Pressable> {
  bool _down = false;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTapDown: widget.onTap == null ? null : (_) => setState(() => _down = true),
      onTapUp: widget.onTap == null ? null : (_) => setState(() => _down = false),
      onTapCancel: widget.onTap == null ? null : () => setState(() => _down = false),
      onTap: widget.onTap,
      child: AnimatedScale(
        scale: _down ? widget.scale : 1,
        duration: const Duration(milliseconds: 160),
        curve: Curves.easeOutBack,
        child: widget.child,
      ),
    );
  }
}

/// Renders the HTML that lesson and activity content is stored as.
class HtmlView extends StatelessWidget {
  const HtmlView(this.html, {super.key, this.style, this.onTapUrl});

  final String html;
  final TextStyle? style;
  final bool Function(String url)? onTapUrl;

  @override
  Widget build(BuildContext context) {
    return HtmlWidget(
      html,
      textStyle: style ?? DefaultTextStyle.of(context).style,
      onTapUrl: onTapUrl ?? (url) {
        openExternal(url);
        return true;
      },
      customStylesBuilder: (el) {
        switch (el.localName) {
          case 'table':
            return {'border-collapse': 'collapse', 'width': '100%'};
          case 'th':
          case 'td':
            return {'border': '1px solid #dee2e6', 'padding': '6px'};
          case 'img':
            return {'max-width': '100%'};
        }
        return null;
      },
    );
  }
}

Future<void> openExternal(String url) async {
  final uri = Uri.tryParse(url);
  if (uri == null) return;
  await launchUrl(uri, mode: LaunchMode.externalApplication);
}

/// `canvas-confetti` stand-in: fires one burst over the whole screen.
void fireConfetti(
  BuildContext context, {
  Alignment origin = const Alignment(0, 0.2),
  List<Color> colors = const [Color(0xFF4F46E5), Color(0xFF10B981), Color(0xFFF59E0B), Color(0xFFEC4899)],
  int particles = 40,
  Duration duration = const Duration(milliseconds: 600),
  double? direction,
}) {
  final overlay = Overlay.maybeOf(context, rootOverlay: true);
  if (overlay == null) return;
  final controller = ConfettiController(duration: duration);
  late OverlayEntry entry;
  entry = OverlayEntry(
    builder: (_) => IgnorePointer(
      child: Align(
        alignment: origin,
        child: ConfettiWidget(
          confettiController: controller,
          blastDirectionality: direction == null ? BlastDirectionality.explosive : BlastDirectionality.directional,
          blastDirection: direction ?? 0,
          numberOfParticles: particles,
          emissionFrequency: 0.15,
          maxBlastForce: 40,
          minBlastForce: 12,
          gravity: 0.25,
          colors: colors,
          shouldLoop: false,
        ),
      ),
    ),
  );
  overlay.insert(entry);
  controller.play();
  Future.delayed(duration + const Duration(seconds: 4), () {
    entry.remove();
    controller.dispose();
  });
}

/// Side cannons used when a lesson or streak finishes (two angled bursts).
void fireSideConfetti(BuildContext context, {List<Color>? colors, Duration duration = const Duration(milliseconds: 2500)}) {
  final c = colors ?? const [Color(0xFF4ADE80), Color(0xFFFCD34D), Color(0xFF3B82F6), Color(0xFFEC4899), Color(0xFF8B5CF6)];
  fireConfetti(context, origin: const Alignment(-1, 0.6), colors: c, direction: -0.9, duration: duration, particles: 12);
  fireConfetti(context, origin: const Alignment(1, 0.6), colors: c, direction: -2.2, duration: duration, particles: 12);
}

enum AlertKind { success, error, warning, info }

/// The `NotificationService.alert` dialog.
Future<bool> showAppAlert(
  BuildContext context, {
  required String title,
  required String message,
  AlertKind kind = AlertKind.info,
  bool showCancel = false,
  String confirmText = 'சரி (OK)',
  String cancelText = 'ரத்து செய்',
}) async {
  final (icon, color) = switch (kind) {
    AlertKind.success => (Icons.check_circle_rounded, Bs.success),
    AlertKind.error => (Icons.error_rounded, Bs.danger),
    AlertKind.warning => (Icons.warning_rounded, const Color(0xFFF59E0B)),
    AlertKind.info => (Icons.info_rounded, Bs.primary),
  };
  final ok = await showDialog<bool>(
    context: context,
    builder: (ctx) => AlertDialog(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
      icon: Icon(icon, color: color, size: 56),
      title: Text(title, textAlign: TextAlign.center, style: const TextStyle(fontWeight: FontWeight.w800)),
      content: Text(message, textAlign: TextAlign.center),
      actionsAlignment: MainAxisAlignment.center,
      actions: [
        if (showCancel)
          OutlinedButton(onPressed: () => Navigator.pop(ctx, false), child: Text(cancelText)),
        FilledButton(
          style: FilledButton.styleFrom(backgroundColor: color, minimumSize: const Size(110, 44)),
          onPressed: () => Navigator.pop(ctx, true),
          child: Text(confirmText),
        ),
      ],
    ),
  );
  return ok ?? false;
}

/// `NotificationService.show`: a short toast.
void showToast(BuildContext context, String message, {bool error = false}) {
  ScaffoldMessenger.maybeOf(context)?.showSnackBar(SnackBar(
    content: Text(message),
    behavior: SnackBarBehavior.floating,
    backgroundColor: error ? Bs.danger : Bs.success,
  ));
}

class LoadingBlock extends StatelessWidget {
  const LoadingBlock({super.key, this.message, this.color});

  final String? message;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 48),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          SizedBox.square(dimension: 36, child: CircularProgressIndicator(color: color, strokeWidth: 3.5)),
          if (message != null) ...[
            const SizedBox(height: 12),
            Text(message!, textAlign: TextAlign.center, style: const TextStyle(color: Bs.muted, fontSize: 13, fontWeight: FontWeight.w600)),
          ],
        ],
      ),
    );
  }
}

/// The white "no courses assigned" card with a gradient store button.
class EmptyCoursesCard extends StatelessWidget {
  const EmptyCoursesCard({
    super.key,
    required this.icon,
    required this.iconColor,
    required this.iconBg,
    required this.title,
    required this.message,
    required this.buttonLabel,
    required this.gradient,
    required this.onPressed,
  });

  final IconData icon;
  final Color iconColor;
  final Color iconBg;
  final String title;
  final String message;
  final String buttonLabel;
  final List<Color> gradient;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.only(top: 16, bottom: 24),
      padding: const EdgeInsets.all(24),
      decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(32), boxShadow: shadowSm),
      child: Column(
        children: [
          Container(
            width: 70,
            height: 70,
            decoration: BoxDecoration(color: iconBg, shape: BoxShape.circle),
            child: Icon(icon, color: iconColor, size: 34),
          ),
          const SizedBox(height: 16),
          Text(title, textAlign: TextAlign.center, style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w700, color: Bs.dark)),
          const SizedBox(height: 8),
          Text(message, textAlign: TextAlign.center, style: const TextStyle(fontSize: 13, color: Bs.secondary)),
          const SizedBox(height: 16),
          GradientPillButton(label: buttonLabel, gradient: gradient, onPressed: onPressed, trailing: Icons.arrow_forward_rounded),
        ],
      ),
    );
  }
}

class GradientPillButton extends StatelessWidget {
  const GradientPillButton({super.key, required this.label, required this.gradient, required this.onPressed, this.trailing, this.leading});

  final String label;
  final List<Color> gradient;
  final VoidCallback? onPressed;
  final IconData? trailing;
  final IconData? leading;

  @override
  Widget build(BuildContext context) {
    return Pressable(
      onTap: onPressed,
      child: Opacity(
        opacity: onPressed == null ? 0.65 : 1,
        child: Container(
          width: double.infinity,
          padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 24),
          decoration: BoxDecoration(
            gradient: LinearGradient(colors: gradient, begin: Alignment.topLeft, end: Alignment.bottomRight),
            borderRadius: BorderRadius.circular(50),
            boxShadow: shadowSm,
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              if (leading != null) ...[Icon(leading, color: Colors.white, size: 20), const SizedBox(width: 8)],
              Flexible(
                child: Text(label,
                    textAlign: TextAlign.center,
                    style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w700, fontSize: 15)),
              ),
              if (trailing != null) ...[const SizedBox(width: 6), Icon(trailing, color: Colors.white, size: 20)],
            ],
          ),
        ),
      ),
    );
  }
}

/// A rounded progress bar (`.progress` / `.progress-bar`).
class ProgressTrack extends StatelessWidget {
  const ProgressTrack({super.key, required this.value, this.height = 8, this.color = Bs.primary, this.track = Bs.slate200, this.gradient});

  /// 0–100.
  final num value;
  final double height;
  final Color color;
  final Color track;
  final List<Color>? gradient;

  @override
  Widget build(BuildContext context) {
    final f = (value / 100).clamp(0.0, 1.0).toDouble();
    return Container(
      height: height,
      decoration: BoxDecoration(color: track, borderRadius: BorderRadius.circular(height)),
      clipBehavior: Clip.antiAlias,
      alignment: Alignment.centerLeft,
      child: TweenAnimationBuilder<double>(
        tween: Tween(begin: 0, end: f),
        duration: const Duration(milliseconds: 900),
        curve: Curves.easeOut,
        builder: (_, v, _) => FractionallySizedBox(
          widthFactor: v,
          heightFactor: 1,
          child: DecoratedBox(
            decoration: BoxDecoration(
              color: gradient == null ? color : null,
              gradient: gradient == null ? null : LinearGradient(colors: gradient!),
              borderRadius: BorderRadius.circular(height),
            ),
          ),
        ),
      ),
    );
  }
}

/// A rounded pill label (`.badge.rounded-pill`).
class Pill extends StatelessWidget {
  const Pill(this.text, {super.key, required this.background, required this.color, this.icon, this.fontSize = 11.5});

  final String text;
  final Color background;
  final Color color;
  final IconData? icon;
  final double fontSize;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(color: background, borderRadius: BorderRadius.circular(50)),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (icon != null) ...[Icon(icon, size: fontSize + 1, color: color), const SizedBox(width: 4)],
          Text(text, style: TextStyle(fontSize: fontSize, fontWeight: FontWeight.w700, color: color)),
        ],
      ),
    );
  }
}

/// Bouncing mascot with a caption, shown while a lesson loads.
class MascotLoading extends StatefulWidget {
  const MascotLoading({super.key, required this.message, this.size = 140});

  final String message;
  final double size;

  @override
  State<MascotLoading> createState() => _MascotLoadingState();
}

class _MascotLoadingState extends State<MascotLoading> with SingleTickerProviderStateMixin {
  late final _c = AnimationController(vsync: this, duration: const Duration(milliseconds: 900))..repeat(reverse: true);

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        AnimatedBuilder(
          animation: _c,
          builder: (_, child) => Transform.translate(offset: Offset(0, -18 * Curves.easeOut.transform(_c.value)), child: child),
          child: Image.asset('assets/images/mascot.png', width: widget.size),
        ),
        const SizedBox(height: 16),
        FadeTransition(
          opacity: Tween(begin: 0.5, end: 1.0).animate(_c),
          child: Text(widget.message, textAlign: TextAlign.center, style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w700, color: Bs.dark)),
        ),
      ],
    );
  }
}
