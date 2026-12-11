import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../../../core/audio/sfx.dart';
import '../../../core/utils/json.dart';
import '../activity_kit.dart';

/// `app-yappu-alahidu-true-false`: choose the சரி or தவறு door.
class YappuAlahiduTrueFalseActivity extends ActivityWidget {
  const YappuAlahiduTrueFalseActivity({super.key, required super.activity, required super.onAnswered});

  @override
  State<YappuAlahiduTrueFalseActivity> createState() => _YappuAlahiduTrueFalseActivityState();
}

class _YappuAlahiduTrueFalseActivityState extends State<YappuAlahiduTrueFalseActivity> with SingleTickerProviderStateMixin {
  late final _glow = AnimationController(vsync: this, duration: const Duration(seconds: 2))..repeat(reverse: true);
  bool _verified = false;
  bool _correct = false;
  bool? _door;

  @override
  void didUpdateWidget(YappuAlahiduTrueFalseActivity old) {
    super.didUpdateWidget(old);
    if (!identical(old.activity, widget.activity)) {
      _verified = _correct = false;
      _door = null;
    }
  }

  @override
  void dispose() {
    _glow.dispose();
    super.dispose();
  }

  void _choose(bool choice) {
    if (_verified) return;
    final ok = choice == truthy(widget.activity['isTrue'] ?? true);
    setState(() {
      _door = choice;
      _correct = ok;
      _verified = true;
    });
    ok ? Sfx.success() : Sfx.error();
    Future.delayed(const Duration(milliseconds: 3500), () {
      if (mounted) widget.onAnswered({'isCorrect': ok, 'score': ok ? 1 : 0, 'total': 1});
    });
  }

  @override
  Widget build(BuildContext context) {
    final a = widget.activity;
    final question = stripHtml(str(a['question'], 'சரியா தவறா என கூறுக:'));
    final explanation = stripHtml(str(a['explanation']));
    const darkShadow = [Shadow(color: Color(0xCC000000), blurRadius: 4, offset: Offset(2, 2))];
    return Container(
      constraints: const BoxConstraints(minHeight: 460),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(16),
        gradient: const RadialGradient(center: Alignment.topCenter, radius: 1.4, colors: [Color(0xFF2B1055), Color(0xFF150A21)]),
      ),
      clipBehavior: Clip.antiAlias,
      child: Stack(
        children: [
          Column(
            children: [
              const SizedBox(height: 46),
              FractionallySizedBox(
                widthFactor: 0.9,
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 500),
                  child: Stack(
                    clipBehavior: Clip.none,
                    children: [
                      Container(
                        width: double.infinity,
                        padding: const EdgeInsets.all(16),
                        decoration: BoxDecoration(
                          color: const Color(0xFF78350F),
                          border: Border.all(color: const Color(0xFF451A03), width: 4),
                          borderRadius: BorderRadius.circular(8),
                          boxShadow: const [BoxShadow(color: Color(0x80000000), blurRadius: 15, offset: Offset(0, 10))],
                        ),
                        child: Column(
                          children: [
                            Text(question, textAlign: TextAlign.center, style: const TextStyle(color: Color(0xFFFFC107), fontWeight: FontWeight.w700, fontSize: 20, shadows: darkShadow)),
                            const SizedBox(height: 8),
                            Text(str(a['statement']), textAlign: TextAlign.center, style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w700, fontSize: 16, shadows: darkShadow)),
                          ],
                        ),
                      ),
                      const Positioned(top: -30, left: 0, right: 0, child: _Chains()),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 60),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    Flexible(child: _doorWidget(true)),
                    const SizedBox(width: 32),
                    Flexible(child: _doorWidget(false)),
                  ],
                ),
              ),
              SizedBox(
                height: 80,
                child: _rabbit(),
              ),
              SizedBox(height: _verified ? 120 : 16),
            ],
          ),
          if (_verified)
            Positioned(
              left: 0,
              right: 0,
              bottom: 10,
              child: TweenAnimationBuilder<double>(
                tween: Tween(begin: 0, end: 1),
                duration: const Duration(milliseconds: 500),
                curve: Curves.easeOutBack,
                builder: (context, t, child) => Opacity(opacity: t.clamp(0, 1), child: Transform.translate(offset: Offset(0, 50 * (1 - t)), child: child)),
                child: Center(
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 24),
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 500),
                      child: Stack(
                        clipBehavior: Clip.none,
                        children: [
                          Container(
                            width: double.infinity,
                            padding: const EdgeInsets.all(12),
                            decoration: BoxDecoration(
                              color: const Color(0xFFFEF3C7),
                              border: Border.all(color: const Color(0xFFD97706), width: 3),
                              borderRadius: BorderRadius.circular(4),
                              boxShadow: [BoxShadow(color: _correct ? const Color(0x8010B981) : const Color(0x80EF4444), blurRadius: 20)],
                            ),
                            child: Column(
                              children: [
                                Row(
                                  mainAxisAlignment: MainAxisAlignment.center,
                                  children: [
                                    Icon(_correct ? Icons.auto_awesome : Icons.warning_rounded, color: _correct ? const Color(0xFF198754) : const Color(0xFFDC3545), size: 20),
                                    const SizedBox(width: 6),
                                    Flexible(
                                      child: Text(
                                        _correct ? 'சரியான விடை!' : 'ஐயையோ! தவறான விடை!',
                                        textAlign: TextAlign.center,
                                        style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 18, color: Color(0xFF212529)),
                                      ),
                                    ),
                                  ],
                                ),
                                if (explanation.isNotEmpty) ...[
                                  const SizedBox(height: 4),
                                  Text(explanation, textAlign: TextAlign.center, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 14.4, color: Color(0xFF212529))),
                                ],
                              ],
                            ),
                          ),
                          for (final left in [true, false])
                            Positioned(
                              top: -3,
                              bottom: -3,
                              left: left ? -10 : null,
                              right: left ? null : -10,
                              child: Container(width: 20, decoration: BoxDecoration(color: const Color(0xFFB45309), borderRadius: BorderRadius.circular(10))),
                            ),
                        ],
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

  Widget _doorWidget(bool isTrue) {
    final open = _verified && _door == isTrue && _correct;
    final shake = _verified && _door == isTrue && !_correct;
    final disabled = _verified && _door != isTrue;
    final border = isTrue ? const Color(0xFF065F46) : const Color(0xFF7F1D1D);
    final fill = isTrue ? const Color(0xFF0F3F2B) : const Color(0xFF451313);
    final glow = isTrue ? const Color(0xFF10B981) : const Color(0xFFEF4444);
    final textColor = isTrue ? const Color(0xFF198754) : const Color(0xFFDC3545);
    const shape = BorderRadius.vertical(top: Radius.circular(60));

    Widget door = Container(
      height: 180,
      decoration: BoxDecoration(
        color: fill,
        borderRadius: shape,
        border: Border(top: BorderSide(color: border, width: 8), left: BorderSide(color: border, width: 8), right: BorderSide(color: border, width: 8)),
        boxShadow: const [BoxShadow(color: Color(0x66000000), blurRadius: 16, offset: Offset(0, 8))],
      ),
      child: Stack(
        alignment: Alignment.center,
        children: [
          Positioned.fill(
            child: AnimatedBuilder(
              animation: _glow,
              builder: (context, _) => Opacity(
                opacity: 0.4 + 0.4 * _glow.value,
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    borderRadius: shape,
                    gradient: RadialGradient(colors: [Colors.transparent, glow.withValues(alpha: 0.7)], stops: const [0.75, 1]),
                  ),
                ),
              ),
            ),
          ),
          Positioned(
            top: 10,
            left: 0,
            right: 0,
            child: FractionallySizedBox(
              widthFactor: 0.8,
              child: Container(
                height: 130,
                decoration: BoxDecoration(border: Border.all(color: Colors.white.withValues(alpha: 0.1), width: 2), borderRadius: const BorderRadius.vertical(top: Radius.circular(50))),
              ),
            ),
          ),
          Positioned(
            right: 7,
            top: 78,
            child: Container(
              width: 12,
              height: 12,
              decoration: const BoxDecoration(color: Color(0xFFFBBF24), shape: BoxShape.circle, boxShadow: [BoxShadow(color: Color(0x80000000), blurRadius: 3, offset: Offset(1, 1))]),
            ),
          ),
          Text.rich(
            TextSpan(
              children: [
                TextSpan(text: isTrue ? 'சரி\n' : 'தவறு\n', style: const TextStyle(fontSize: 19)),
                TextSpan(text: isTrue ? 'True' : 'False', style: const TextStyle(fontSize: 15)),
              ],
            ),
            textAlign: TextAlign.center,
            style: TextStyle(color: textColor, fontWeight: FontWeight.w700, shadows: const [Shadow(color: Color(0xCC000000), blurRadius: 2, offset: Offset(1, 1))]),
          ),
        ],
      ),
    );

    door = TweenAnimationBuilder<double>(
      tween: Tween(begin: 0, end: open ? 1 : 0),
      duration: const Duration(milliseconds: 800),
      curve: Curves.easeOutBack,
      builder: (context, t, child) => Transform(
        alignment: Alignment.centerLeft,
        transform: Matrix4.identity()
          ..setEntry(3, 2, 0.001)
          ..rotateY(-105 * math.pi / 180 * t),
        child: child,
      ),
      child: door,
    );
    if (shake) door = Shake(trigger: 1, distance: 10, duration: const Duration(milliseconds: 500), child: door);
    if (disabled) {
      door = ColorFiltered(
        colorFilter: const ColorFilter.matrix(<double>[
          0.13, 0.12, 0.05, 0, 0,
          0.07, 0.17, 0.05, 0, 0,
          0.07, 0.12, 0.10, 0, 0,
          0, 0, 0, 1, 0,
        ]),
        child: door,
      );
    }
    return GestureDetector(
      onTap: _verified ? null : () => _choose(isTrue),
      child: ConstrainedBox(constraints: const BoxConstraints(maxWidth: 150), child: door),
    );
  }

  Widget _rabbit() {
    final jumpLeft = _verified && _door == true && _correct;
    final jumpRight = _verified && _door == false && _correct;
    final sad = _verified && !_correct;
    final dx = jumpLeft ? -70.0 : (jumpRight ? 70.0 : 0.0);
    final dy = jumpLeft || jumpRight ? -40.0 : (sad ? 10.0 : 0.0);
    Widget bunny = const Text('🐇', style: TextStyle(fontSize: 64, shadows: [Shadow(color: Color(0x80000000), blurRadius: 4, offset: Offset(2, 2))]));
    if (sad) bunny = ColorFiltered(colorFilter: const ColorFilter.matrix(<double>[0.33, 0.33, 0.33, 0, 0, 0.33, 0.33, 0.33, 0, 0, 0.33, 0.33, 0.33, 0, 0, 0, 0, 0, 1, 0]), child: bunny);
    return Center(
      child: AnimatedSlide(
        offset: Offset(dx / 80, dy / 80),
        duration: const Duration(milliseconds: 800),
        curve: Curves.easeInOut,
        child: AnimatedOpacity(
          opacity: jumpLeft || jumpRight ? 0 : 1,
          duration: const Duration(milliseconds: 800),
          child: AnimatedScale(
            scale: jumpLeft || jumpRight ? 0.5 : 1,
            duration: const Duration(milliseconds: 800),
            child: AnimatedRotation(turns: sad ? 15 / 360 : 0, duration: const Duration(milliseconds: 800), child: bunny),
          ),
        ),
      ),
    );
  }
}

class _Chains extends StatelessWidget {
  const _Chains();

  @override
  Widget build(BuildContext context) {
    Widget chain() => Container(width: 4, height: 30, decoration: BoxDecoration(color: const Color(0xFF71717A), borderRadius: BorderRadius.circular(2)));
    return LayoutBuilder(
      builder: (context, box) => Row(
        children: [
          SizedBox(width: box.maxWidth * 0.15),
          chain(),
          const Spacer(),
          chain(),
          SizedBox(width: box.maxWidth * 0.15),
        ],
      ),
    );
  }
}
