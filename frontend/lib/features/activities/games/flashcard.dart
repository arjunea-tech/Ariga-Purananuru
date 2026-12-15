import 'dart:async';
import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../../../core/utils/json.dart';
import '../../../shared/ui/bs.dart';
import '../activity_kit.dart';

/// A card that turns over in 3D (`.card-3d.is-flipped`).
class FlipCard extends StatelessWidget {
  const FlipCard({super.key, required this.flipped, required this.front, required this.back, this.duration = const Duration(milliseconds: 600)});

  final bool flipped;
  final Widget front;
  final Widget back;
  final Duration duration;

  @override
  Widget build(BuildContext context) {
    return TweenAnimationBuilder<double>(
      tween: Tween(end: flipped ? 1 : 0),
      duration: duration,
      curve: const Cubic(0.4, 0, 0.2, 1),
      builder: (_, t, _) {
        final angle = t * math.pi;
        final showBack = t > 0.5;
        return Transform(
          alignment: Alignment.center,
          transform: Matrix4.identity()
            ..setEntry(3, 2, 0.001)
            ..rotateY(angle),
          child: showBack ? Transform(alignment: Alignment.center, transform: Matrix4.rotationY(math.pi), child: back) : front,
        );
      },
    );
  }
}

/// `app-activity-flashcard`.
class FlashcardActivity extends ActivityWidget {
  const FlashcardActivity({super.key, required super.activity, required super.onAnswered});

  @override
  State<FlashcardActivity> createState() => _FlashcardActivityState();
}

class _FlashcardActivityState extends State<FlashcardActivity> {
  bool _flipped = false;
  bool _logged = false;
  bool _again = false;
  Timer? _timer;

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  void _log(bool again) {
    setState(() {
      _logged = true;
      _again = again;
    });
    widget.onAnswered({'studyAgain': again, 'correct': !again});
    _timer?.cancel();
    _timer = Timer(const Duration(seconds: 2), () {
      if (mounted) setState(() => _logged = false);
    });
  }

  @override
  Widget build(BuildContext context) {
    final front = stripHtml(str(widget.activity['front']));
    final back = stripHtml(str(widget.activity['back']));
    const flipHint = TextStyle(fontSize: 12, fontWeight: FontWeight.w800);

    Widget face({required bool isBack}) => Container(
          padding: const EdgeInsets.all(24),
          decoration: BoxDecoration(
            color: isBack ? null : Colors.white.withValues(alpha: 0.75),
            gradient: isBack ? const LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight, colors: [Color(0xFF3B82F6), Color(0xFF1D4ED8)]) : null,
            borderRadius: BorderRadius.circular(16),
            border: isBack ? null : Border.all(color: Bs.light),
            boxShadow: shadowSm,
          ),
          child: Column(
            children: [
              Expanded(
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Text(isBack ? 'BACK' : 'FRONT',
                        style: TextStyle(
                          fontSize: 12,
                          letterSpacing: 1.2,
                          fontWeight: FontWeight.w800,
                          color: isBack ? Colors.white.withValues(alpha: 0.75) : Bs.secondary.withValues(alpha: 0.5),
                        )),
                    const SizedBox(height: 8),
                    Text(
                      isBack ? back : front,
                      textAlign: TextAlign.center,
                      style: TextStyle(fontSize: isBack ? 28 : 35, fontWeight: FontWeight.w800, color: isBack ? Colors.white : Bs.dark),
                    ),
                    if (!isBack) ...[
                      const SizedBox(height: 16),
                      GameButton(
                        label: 'Listen',
                        icon: Icons.volume_up,
                        color: const Color(0x1A3B82F6),
                        textColor: const Color(0xFF3B82F6),
                        fontSize: 14,
                        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                        shadow: const [],
                        onTap: () => Speech.speak(front, lang: str(widget.activity['langCode'], 'en-US'), rate: 1),
                      ),
                    ],
                  ],
                ),
              ),
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Text('Click Card to Flip ', style: flipHint.copyWith(color: isBack ? Colors.white54 : Bs.secondary.withValues(alpha: 0.5))),
                  Icon(Icons.swap_horiz, size: 14, color: isBack ? Colors.white54 : Bs.secondary.withValues(alpha: 0.5)),
                ],
              ),
            ],
          ),
        );

    Widget action(String label, IconData icon, Color color, bool again) => Expanded(
          child: GameButton(
            label: label,
            icon: icon,
            color: color.withValues(alpha: 0.1),
            textColor: color,
            radius: 12,
            fontSize: 14.5,
            padding: const EdgeInsets.symmetric(vertical: 16, horizontal: 8),
            shadow: const [],
            onTap: () => _log(again),
          ),
        );

    return Padding(
      padding: const EdgeInsets.only(top: 8, bottom: 24),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          GestureDetector(
            onTap: () => setState(() => _flipped = !_flipped),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 400),
              child: SizedBox(height: 250, child: FlipCard(flipped: _flipped, front: face(isBack: false), back: face(isBack: true))),
            ),
          ),
          const SizedBox(height: 24),
          ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 400),
            child: Row(
              children: [
                action('Study Again', Icons.replay, const Color(0xFFF59E0B), true),
                const SizedBox(width: 16),
                action('I Knew This', Icons.check, const Color(0xFF10B981), false),
              ],
            ),
          ),
          if (_logged)
            FadeIn(
              child: Container(
                margin: const EdgeInsets.only(top: 16),
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                decoration: BoxDecoration(
                  color: (_again ? Bs.warning : Bs.success).withValues(alpha: 0.1),
                  borderRadius: BorderRadius.circular(999),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(_again ? Icons.repeat : Icons.check_circle, color: _again ? Bs.warning : Bs.success, size: 18),
                    const SizedBox(width: 8),
                    Text(
                      _again ? 'Added back to practice queue!' : 'Marked as learned!',
                      style: TextStyle(color: _again ? Bs.warning : Bs.success, fontWeight: FontWeight.w800),
                    ),
                  ],
                ),
              ),
            ),
        ],
      ),
    );
  }
}
