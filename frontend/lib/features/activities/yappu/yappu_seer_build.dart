import 'dart:math' as math;

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/audio/sfx.dart';
import '../../../shared/ui/bs.dart';
import '../../learning/data/learning_repository.dart';
import '../activity_kit.dart';
import 'yappu_common.dart';
import 'yappu_seer_data.dart';

const _indigo = [Color(0xFF4F46E5), Color(0xFF3730A3)];
const _emerald = [Color(0xFF059669), Color(0xFF047857)];

/// The seer games' backdrop: `.seer-container` + `.seer-stage`.
class SeerStage extends StatelessWidget {
  const SeerStage({super.key, required this.child, this.colors = const [Color(0xFFF0F9FF), Color(0xFFF8FAFC)], this.maxWidth = 460});

  final Widget child;
  final List<Color> colors;
  final double maxWidth;

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(16),
        gradient: LinearGradient(colors: colors, begin: Alignment.topCenter, end: Alignment.bottomCenter),
      ),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Center(child: ConstrainedBox(constraints: BoxConstraints(maxWidth: maxWidth), child: child)),
      ),
    );
  }
}

/// 3D press-down tile button (`.asai-btn`).
class Btn3d extends StatefulWidget {
  const Btn3d({super.key, required this.child, this.onTap, this.gradient, this.color, required this.edge, this.size = const Size(90, 90), this.border, this.radius = 16, this.depth = 8});

  final Widget child;
  final VoidCallback? onTap;
  final List<Color>? gradient;
  final Color? color;
  final Color edge;
  final Size size;
  final Color? border;
  final double radius;
  final double depth;

  @override
  State<Btn3d> createState() => _Btn3dState();
}

class _Btn3dState extends State<Btn3d> {
  bool _down = false;

  @override
  Widget build(BuildContext context) {
    final enabled = widget.onTap != null;
    final drop = !enabled ? widget.depth / 2 : (_down ? widget.depth : 0.0);
    return GestureDetector(
      onTapDown: enabled ? (_) => setState(() => _down = true) : null,
      onTapUp: enabled ? (_) => setState(() => _down = false) : null,
      onTapCancel: () => setState(() => _down = false),
      onTap: widget.onTap,
      child: Opacity(
        opacity: enabled ? 1 : 0.4,
        child: SizedBox(
          width: widget.size.width,
          height: widget.size.height + widget.depth,
          child: AnimatedPadding(
            duration: const Duration(milliseconds: 100),
            padding: EdgeInsets.only(top: drop, bottom: widget.depth - drop),
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 100),
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: widget.color,
                gradient: widget.gradient == null ? null : LinearGradient(colors: widget.gradient!, begin: Alignment.topLeft, end: Alignment.bottomRight),
                borderRadius: BorderRadius.circular(widget.radius),
                border: Border.all(color: widget.border ?? widget.edge, width: 2),
                boxShadow: enabled ? [BoxShadow(color: widget.edge, offset: Offset(0, widget.depth - drop)), if (!_down) const BoxShadow(color: Color(0x33000000), blurRadius: 10, offset: Offset(0, 12))] : null,
              ),
              child: widget.child,
            ),
          ),
        ),
      ),
    );
  }
}

/// `app-yappu-seer-build`: tap நேர் / நிரை blocks to build the shown word's seer.
class YappuSeerBuildActivity extends ConsumerStatefulWidget {
  const YappuSeerBuildActivity({super.key, required this.activity, required this.onAnswered});

  final Map<String, dynamic> activity;
  final OnAnswered onAnswered;

  @override
  ConsumerState<YappuSeerBuildActivity> createState() => _YappuSeerBuildActivityState();
}

class _YappuSeerBuildActivityState extends ConsumerState<YappuSeerBuildActivity> {
  static const _max = 5;
  final _rand = math.Random();

  Map<String, dynamic>? _bank;
  Seer? _q;
  ({String word, String hint})? _word;
  int _score = 0;
  int _total = 0;
  int _played = 0;
  List<String> _built = [];
  String? _result;

  @override
  void initState() {
    super.initState();
    ref.read(yappuSeerWordsProvider.future).then((b) => b, onError: (_) => <String, dynamic>{}).then((b) {
      if (!mounted) return;
      setState(() {
        _bank = b;
        _init();
      });
    });
  }

  @override
  void didUpdateWidget(YappuSeerBuildActivity old) {
    super.didUpdateWidget(old);
    if (!identical(old.activity, widget.activity) && _bank != null) _init();
  }

  void _init() {
    _score = _total = _played = 0;
    _next();
  }

  void _next() {
    if (_played >= _max) {
      widget.onAnswered({'isCorrect': true, 'score': _score, 'total': _total});
      return;
    }
    final pool = seerPool(widget.activity, seerLevel(widget.activity));
    if (pool.isEmpty) return;
    final q = pool[_rand.nextInt(pool.length)];
    _q = q;
    final words = seerWords(_bank ?? const {}, q.name);
    if (words.isEmpty) return;
    _word = words[_rand.nextInt(words.length)];
    _built = [];
    _result = null;
  }

  void _add(String asai) {
    final q = _q;
    if (q == null || _result != null) return;
    setState(() => _built = [..._built, asai]);
    if (_built.length != q.pattern.length) return;
    final correct = [for (var i = 0; i < _built.length; i++) _built[i] == q.pattern[i]].every((b) => b);
    setState(() {
      _result = correct ? 'correct' : 'wrong';
      _total++;
      if (correct) {
        _score++;
        _played++;
      }
    });
    correct ? Sfx.success() : Sfx.error();
    Future.delayed(const Duration(milliseconds: 1600), () {
      if (!mounted) return;
      setState(() {
        if (correct) {
          _next();
        } else {
          _built = [];
          _result = null;
        }
      });
    });
  }

  @override
  Widget build(BuildContext context) {
    final q = _q;
    return SeerStage(
      child: Column(
        children: [
          Wrap(
            alignment: WrapAlignment.center,
            spacing: 8,
            runSpacing: 8,
            children: [
              const Badge2('🧱 அசைக்கல் கோபுரம் (Block Builder)', fontSize: 13),
              Badge2('🎯 Progress: $_played/$_max', color: Bs.warningSubtle, textColor: Bs.warningEmphasis, fontSize: 13),
            ],
          ),
          const SizedBox(height: 12),
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(32), border: Border.all(color: Bs.light, width: 2), boxShadow: shadowSm),
            child: Column(
              children: [
                const Text('கீழே உள்ள அசைக்கற்களைத் தொட்டு சீரை உருவாக்குங்கள்!', textAlign: TextAlign.center, style: TextStyle(color: Bs.secondary, fontSize: 13, fontWeight: FontWeight.w700)),
                const SizedBox(height: 8),
                if (q != null) ..._play(q),
              ],
            ),
          ),
        ],
      ),
    );
  }

  List<Widget> _play(Seer q) {
    final full = _result != null || _built.length >= q.pattern.length;
    return [
      Container(
        width: double.infinity,
        padding: const EdgeInsets.all(8),
        decoration: BoxDecoration(
          gradient: const LinearGradient(colors: [Color(0xFFFEF3C7), Color(0xFFFDE68A)], begin: Alignment.topLeft, end: Alignment.bottomRight),
          border: Border.all(color: const Color(0xFFFCD34D), width: 2),
          borderRadius: BorderRadius.circular(16),
          boxShadow: shadowSm,
        ),
        child: Column(
          children: [
            if (_word != null) ...[
              Text(_word!.word, textAlign: TextAlign.center, style: const TextStyle(fontSize: 24, fontWeight: FontWeight.w800, color: Color(0xFF78350F))),
              Text('(${_word!.hint})', textAlign: TextAlign.center, style: const TextStyle(fontSize: 13.6, fontWeight: FontWeight.w700, color: Bs.muted)),
              const SizedBox(height: 4),
            ],
            Text('${q.pattern.length} அசைச் சீர்', style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: Color(0xFF92400E))),
          ],
        ),
      ),
      const SizedBox(height: 10),
      Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          for (var i = 0; i < q.pattern.length; i++) ...[if (i > 0) const SizedBox(width: 10), _slot(i)],
        ],
      ),
      const SizedBox(height: 10),
      if (_result != null)
        Shake(
          trigger: _result == 'wrong' ? _total : 0,
          child: PopIn(
            child: Container(
              width: double.infinity,
              margin: const EdgeInsets.only(bottom: 12),
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(color: _result == 'correct' ? Bs.successSubtle : Bs.dangerSubtle, borderRadius: BorderRadius.circular(16), boxShadow: shadowSm),
              child: Column(
                children: [
                  Text(_result == 'correct' ? '🎉' : '❌', style: const TextStyle(fontSize: 28)),
                  const SizedBox(height: 4),
                  Text(
                    _result == 'correct' ? 'அற்புதமான சேர்க்கை! (Correct!)' : 'தவறு! சரியான வாய்ப்பாடு: ${q.mnemonic}',
                    textAlign: TextAlign.center,
                    style: TextStyle(fontWeight: FontWeight.w700, color: _result == 'correct' ? Bs.success : Bs.danger),
                  ),
                ],
              ),
            ),
          ),
        ),
      const SizedBox(height: 14),
      Row(
        children: [
          Expanded(
            child: Btn3d(
              gradient: _indigo,
              edge: const Color(0xFF312E81),
              onTap: full ? null : () => _add(neer),
              child: const _AsaiLabel(title: '❙ நேர்', sub: '1 தட்டு (Single)'),
            ),
          ),
          const SizedBox(width: 16),
          Expanded(
            child: Btn3d(
              gradient: _emerald,
              edge: const Color(0xFF064E3B),
              onTap: full ? null : () => _add(nirai),
              child: const _AsaiLabel(title: '❙❙ நிரை', sub: '2 தட்டு (Double)'),
            ),
          ),
          const SizedBox(width: 16),
          Btn3d(
            color: Colors.white,
            edge: Bs.slate400,
            border: Bs.slate300,
            depth: 6,
            onTap: _result != null || _built.isEmpty ? null : () => setState(() => _built = _built.sublist(0, _built.length - 1)),
            child: const Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(Icons.undo, color: Bs.slate600, size: 26),
                SizedBox(height: 4),
                Text('நீக்கு', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: Bs.slate600)),
              ],
            ),
          ),
        ],
      ),
      const SizedBox(height: 8),
    ];
  }

  Widget _slot(int i) {
    final v = i < _built.length ? _built[i] : null;
    final isNeer = v == neer;
    final edge = isNeer ? const Color(0xFF312E81) : const Color(0xFF064E3B);
    final child = v == null
        ? Text('${i + 1}', style: TextStyle(color: Bs.muted.withValues(alpha: 0.5), fontSize: 13))
        : Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Text(isNeer ? '❙' : '❙❙', style: const TextStyle(color: Colors.white, fontSize: 16)),
              Text(v, style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w800, fontSize: 17.6, height: 1.2)),
            ],
          );
    final box = Container(
      width: 66,
      height: 70,
      alignment: Alignment.center,
      decoration: v == null
          ? BoxDecoration(color: Bs.slate50, borderRadius: BorderRadius.circular(16), border: Border.all(color: Bs.slate300, width: 3))
          : BoxDecoration(
              gradient: LinearGradient(colors: isNeer ? _indigo : _emerald, begin: Alignment.topLeft, end: Alignment.bottomRight),
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: edge, width: 2),
              boxShadow: [BoxShadow(color: edge, offset: const Offset(0, 6)), BoxShadow(color: (isNeer ? _indigo : _emerald).first.withValues(alpha: 0.35), blurRadius: 16, offset: const Offset(0, 6))],
            ),
      child: child,
    );
    return v == null ? box : PopIn(key: ValueKey('$i$v${_built.length}'), from: 0.7, duration: const Duration(milliseconds: 300), child: box);
  }
}

class _AsaiLabel extends StatelessWidget {
  const _AsaiLabel({required this.title, required this.sub});

  final String title;
  final String sub;

  @override
  Widget build(BuildContext context) {
    const shadow = [Shadow(color: Color(0x4D000000), blurRadius: 4, offset: Offset(0, 2))];
    return Column(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        Text(title, style: const TextStyle(color: Colors.white, fontSize: 22, fontWeight: FontWeight.w900, shadows: shadow)),
        const SizedBox(height: 4),
        Text(sub, style: const TextStyle(color: Color(0xE6FFFFFF), fontSize: 12, fontWeight: FontWeight.w700, shadows: shadow)),
      ],
    );
  }
}
