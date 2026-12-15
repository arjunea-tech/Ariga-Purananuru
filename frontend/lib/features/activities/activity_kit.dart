import 'dart:async';
import 'dart:math' as math;

import 'package:audioplayers/audioplayers.dart';
import 'package:flutter_tts/flutter_tts.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/config/env.dart';
import '../../shared/ui/bs.dart';
import '../../shared/ui/common.dart';

/// The `(answered)` output every activity component emits.
typedef OnAnswered = void Function(Map<String, dynamic> event);

/// Base for every activity widget: the normalized activity plus the callback.
abstract class ActivityWidget extends StatefulWidget {
  const ActivityWidget({super.key, required this.activity, required this.onAnswered});

  final Map<String, dynamic> activity;
  final OnAnswered onAnswered;
}

// ---- Animations -------------------------------------------------------------

/// Plays the CSS `shake` keyframes (±6 px) once whenever [trigger] changes to a
/// new non-null value.
class Shake extends StatefulWidget {
  const Shake({super.key, required this.trigger, required this.child, this.distance = 6, this.duration = const Duration(milliseconds: 400)});

  final Object? trigger;
  final Widget child;
  final double distance;
  final Duration duration;

  @override
  State<Shake> createState() => _ShakeState();
}

class _ShakeState extends State<Shake> with SingleTickerProviderStateMixin {
  late final _c = AnimationController(vsync: this, duration: widget.duration);

  @override
  void initState() {
    super.initState();
    if (widget.trigger != null && widget.trigger != false) _c.forward(from: 0);
  }

  @override
  void didUpdateWidget(Shake old) {
    super.didUpdateWidget(old);
    if (widget.trigger != old.trigger && widget.trigger != null && widget.trigger != false) _c.forward(from: 0);
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _c,
      builder: (_, child) {
        final v = _c.isAnimating ? math.sin(_c.value * math.pi * 4) * widget.distance : 0.0;
        return Transform.translate(offset: Offset(-v, 0), child: child);
      },
      child: widget.child,
    );
  }
}

/// Plays a one-off hop (the CSS `bounce` keyframes) when [trigger] turns on.
class Hop extends StatefulWidget {
  const Hop({super.key, required this.trigger, required this.child, this.height = 8, this.duration = const Duration(milliseconds: 400)});

  final Object? trigger;
  final Widget child;
  final double height;
  final Duration duration;

  @override
  State<Hop> createState() => _HopState();
}

class _HopState extends State<Hop> with SingleTickerProviderStateMixin {
  late final _c = AnimationController(vsync: this, duration: widget.duration);

  @override
  void initState() {
    super.initState();
    if (widget.trigger != null && widget.trigger != false) _c.forward(from: 0);
  }

  @override
  void didUpdateWidget(Hop old) {
    super.didUpdateWidget(old);
    if (widget.trigger != old.trigger && widget.trigger != null && widget.trigger != false) _c.forward(from: 0);
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _c,
      builder: (_, child) => Transform.translate(offset: Offset(0, -math.sin(_c.value * math.pi) * widget.height), child: child),
      child: widget.child,
    );
  }
}

/// A child that fades and slides up into place (`animate-fade-in`).
class FadeIn extends StatelessWidget {
  const FadeIn({super.key, required this.child, this.duration = const Duration(milliseconds: 300), this.offset = 5});

  final Widget child;
  final Duration duration;
  final double offset;

  @override
  Widget build(BuildContext context) {
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0, end: 1),
      duration: duration,
      curve: Curves.easeOut,
      builder: (_, t, c) => Opacity(opacity: t, child: Transform.translate(offset: Offset(0, offset * (1 - t)), child: c)),
      child: child,
    );
  }
}

/// A child that pops in from smaller (`animate-pop-in` / `bounce-in`).
class PopIn extends StatelessWidget {
  const PopIn({super.key, required this.child, this.duration = const Duration(milliseconds: 450), this.from = 0.6});

  final Widget child;
  final Duration duration;
  final double from;

  @override
  Widget build(BuildContext context) {
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0, end: 1),
      duration: duration,
      curve: Curves.easeOutBack,
      builder: (_, t, c) => Opacity(opacity: t.clamp(0, 1), child: Transform.scale(scale: from + (1 - from) * t, child: c)),
      child: child,
    );
  }
}

/// A looping float/pulse, for idle decorations.
class Floating extends StatefulWidget {
  const Floating({super.key, required this.child, this.dy = 8, this.scale = 0, this.period = const Duration(seconds: 2)});

  final Widget child;
  final double dy;
  final double scale;
  final Duration period;

  @override
  State<Floating> createState() => _FloatingState();
}

class _FloatingState extends State<Floating> with SingleTickerProviderStateMixin {
  late final _c = AnimationController(vsync: this, duration: widget.period)..repeat(reverse: true);

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _c,
      builder: (_, child) {
        final t = Curves.easeInOut.transform(_c.value);
        return Transform.translate(offset: Offset(0, -widget.dy * t), child: Transform.scale(scale: 1 + widget.scale * t, child: child));
      },
      child: widget.child,
    );
  }
}

// ---- Shared pieces ------------------------------------------------------------

/// The amber "Explanation" box shown after answering.
class ExplanationBox extends StatelessWidget {
  const ExplanationBox(this.html, {super.key, this.title = 'Explanation'});

  final String html;
  final String title;

  @override
  Widget build(BuildContext context) {
    return FadeIn(
      child: Container(
        width: double.infinity,
        margin: const EdgeInsets.only(top: 16),
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: Bs.warning.withValues(alpha: 0.1),
          borderRadius: BorderRadius.circular(8),
          border: const Border(left: BorderSide(color: Bs.warning, width: 4)),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(children: [
              const Icon(Icons.info, color: Bs.warning, size: 16),
              const SizedBox(width: 6),
              Text(title, style: const TextStyle(color: Bs.warning, fontWeight: FontWeight.w800, fontSize: 14)),
            ]),
            const SizedBox(height: 6),
            HtmlView(html, style: const TextStyle(color: Color(0xFF451A03), fontSize: 14.5, height: 1.5)),
          ],
        ),
      ),
    );
  }
}

/// Plays one audio file (the "Listen Audio" button); a second tap stops it.
class AudioButton extends StatefulWidget {
  const AudioButton({super.key, required this.url, this.label = 'Listen Audio'});

  final String url;
  final String label;

  @override
  State<AudioButton> createState() => _AudioButtonState();
}

class _AudioButtonState extends State<AudioButton> {
  AudioPlayer? _player;
  bool _playing = false;
  StreamSubscription<void>? _done;

  @override
  void dispose() {
    _done?.cancel();
    _player?.dispose();
    super.dispose();
  }

  Future<void> _toggle() async {
    if (_player != null) {
      await _player!.stop();
      _done?.cancel();
      await _player!.dispose();
      setState(() {
        _player = null;
        _playing = false;
      });
      return;
    }
    final p = AudioPlayer();
    setState(() {
      _player = p;
      _playing = true;
    });
    _done = p.onPlayerComplete.listen((_) => _stopped());
    try {
      await p.play(UrlSource(Env.resolveFileUrl(widget.url)));
    } catch (_) {
      _stopped();
    }
  }

  void _stopped() {
    if (!mounted) return;
    _player?.dispose();
    setState(() {
      _player = null;
      _playing = false;
    });
  }

  @override
  Widget build(BuildContext context) {
    return Pressable(
      onTap: _toggle,
      child: Opacity(
        opacity: _playing ? 0.75 : 1,
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 8),
          decoration: BoxDecoration(
            gradient: const LinearGradient(colors: [Color(0xFF6366F1), Color(0xFF3B82F6)]),
            borderRadius: BorderRadius.circular(999),
            boxShadow: shadowSm,
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (_playing)
                const SizedBox(width: 13, height: 13, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
              else
                const Icon(Icons.volume_up, color: Colors.white, size: 18),
              const SizedBox(width: 8),
              Text(_playing ? 'Playing...' : widget.label, style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w600, fontSize: 13.5)),
            ],
          ),
        ),
      ),
    );
  }
}

/// `window.speechSynthesis` stand-in.
class Speech {
  Speech._();

  static final FlutterTts _tts = FlutterTts();

  /// Speaks [text]. With [wait] the future completes when speech ends.
  static Future<void> speak(String text, {String lang = 'ta-IN', double rate = 0.8, double pitch = 1.0, bool wait = false}) async {
    if (text.trim().isEmpty) return;
    try {
      await _tts.awaitSpeakCompletion(wait);
      await _tts.stop();
      await _tts.setLanguage(lang);
      // Web speech rate 1.0 is about flutter_tts 0.5.
      await _tts.setSpeechRate((rate * 0.5).clamp(0.1, 1.0));
      await _tts.setPitch(pitch);
      await _tts.speak(text);
    } catch (_) {}
  }

  static Future<void> stop() async {
    try {
      await _tts.stop();
    } catch (_) {}
  }
}

/// Text with a soft white glow, as the activity questions are styled.
class QuestionText extends StatelessWidget {
  const QuestionText(this.html, {super.key, this.size = 22, this.color = Bs.dark, this.align = TextAlign.center});

  final String html;
  final double size;
  final Color color;
  final TextAlign align;

  @override
  Widget build(BuildContext context) {
    if (html.trim().isEmpty) return const SizedBox.shrink();
    final textAlign = align == TextAlign.center ? 'center' : 'left';
    return HtmlView(
      '<div style="text-align:$textAlign">$html</div>',
      style: TextStyle(fontSize: size, fontWeight: FontWeight.w800, color: color, height: 1.5),
    );
  }
}

/// Bootstrap-like solid rounded button used across the games.
class GameButton extends StatelessWidget {
  const GameButton({
    super.key,
    required this.label,
    this.icon,
    this.onTap,
    this.color = Bs.primary,
    this.textColor = Colors.white,
    this.gradient,
    this.radius = 999,
    this.padding = const EdgeInsets.symmetric(horizontal: 24, vertical: 12),
    this.fontSize = 16,
    this.expand = false,
    this.trailingIcon = false,
    this.border,
    this.shadow = shadowSm,
  });

  final String label;
  final IconData? icon;
  final VoidCallback? onTap;
  final Color color;
  final Color textColor;
  final Gradient? gradient;
  final double radius;
  final EdgeInsets padding;
  final double fontSize;
  final bool expand;
  final bool trailingIcon;
  final BoxBorder? border;
  final List<BoxShadow> shadow;

  @override
  Widget build(BuildContext context) {
    final iconW = icon == null ? null : Icon(icon, color: textColor, size: fontSize + 2);
    final text = Flexible(
      child: Text(label, textAlign: TextAlign.center, style: TextStyle(color: textColor, fontWeight: FontWeight.w800, fontSize: fontSize)),
    );
    final row = Row(
      mainAxisSize: expand ? MainAxisSize.max : MainAxisSize.min,
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        if (iconW != null && !trailingIcon) ...[iconW, const SizedBox(width: 8)],
        text,
        if (iconW != null && trailingIcon) ...[const SizedBox(width: 8), iconW],
      ],
    );
    return Pressable(
      onTap: onTap,
      child: Opacity(
        opacity: onTap == null ? 0.6 : 1,
        child: Container(
          padding: padding,
          decoration: BoxDecoration(
            color: gradient == null ? color : null,
            gradient: gradient,
            borderRadius: BorderRadius.circular(radius),
            border: border,
            boxShadow: onTap == null ? null : shadow,
          ),
          child: row,
        ),
      ),
    );
  }
}

/// "Question n / total" style progress header used by the multi-question games.
class GameProgress extends StatelessWidget {
  const GameProgress({super.key, required this.current, required this.total, this.color = Bs.primary, this.label});

  final int current;
  final int total;
  final Color color;
  final String? label;

  @override
  Widget build(BuildContext context) {
    final pct = total == 0 ? 0.0 : (current / total).clamp(0.0, 1.0);
    return Column(
      children: [
        if (label != null)
          Padding(
            padding: const EdgeInsets.only(bottom: 6),
            child: Text(label!, style: TextStyle(color: color, fontWeight: FontWeight.w800, fontSize: 13)),
          ),
        ClipRRect(
          borderRadius: BorderRadius.circular(999),
          child: LinearProgressIndicator(value: pct, minHeight: 8, backgroundColor: color.withValues(alpha: 0.15), color: color),
        ),
      ],
    );
  }
}

/// The `.glass-card` panel that several activities sit in.
class GlassCard extends StatelessWidget {
  const GlassCard({super.key, required this.child, this.padding = const EdgeInsets.all(24)});

  final Widget child;
  final EdgeInsets padding;

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.only(bottom: 24),
      padding: padding,
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.7),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: Colors.white.withValues(alpha: 0.4)),
        boxShadow: const [BoxShadow(color: Color(0x141F2687), blurRadius: 32, offset: Offset(0, 8))],
      ),
      child: child,
    );
  }
}

/// Small outlined pill used for Reset / Restart.
class ResetButton extends StatelessWidget {
  const ResetButton({super.key, this.label = 'Reset', this.onTap, this.background});

  final String label;
  final VoidCallback? onTap;
  final Color? background;

  @override
  Widget build(BuildContext context) {
    return OutlinedButton.icon(
      onPressed: onTap,
      style: OutlinedButton.styleFrom(
        backgroundColor: background,
        foregroundColor: Bs.secondary,
        side: const BorderSide(color: Bs.secondary),
        shape: const StadiumBorder(),
        visualDensity: VisualDensity.compact,
      ),
      icon: const Icon(Icons.replay, size: 16),
      label: Text(label, style: const TextStyle(fontWeight: FontWeight.w700)),
    );
  }
}
