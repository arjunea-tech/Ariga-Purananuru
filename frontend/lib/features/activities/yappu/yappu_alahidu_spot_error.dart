import 'dart:math' as math;

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/audio/sfx.dart';
import '../../../core/utils/json.dart';
import '../../../shared/ui/bs.dart';
import '../../learning/data/learning_repository.dart';
import '../activity_kit.dart';
import 'yappu_alahidu_fill_table.dart';

/// Rotated rubber stamp ("DETECTED" / "WRONG") that slams in.
class Stamp extends StatelessWidget {
  const Stamp(this.text, {super.key, required this.color, required this.background});

  final String text;
  final Color color;
  final Color background;

  @override
  Widget build(BuildContext context) {
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 3, end: 1),
      duration: const Duration(milliseconds: 400),
      curve: Curves.easeOutBack,
      builder: (context, s, child) => Opacity(opacity: (0.9 * (3 - s) / 2).clamp(0, 0.9), child: Transform.rotate(angle: -15 * math.pi / 180, child: Transform.scale(scale: s, child: child))),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
        decoration: BoxDecoration(
          color: background,
          border: Border.all(color: color, width: 4),
          borderRadius: BorderRadius.circular(8),
          boxShadow: [BoxShadow(color: color.withValues(alpha: 0.5), blurRadius: 20)],
        ),
        child: Text(text, style: TextStyle(color: color, fontSize: 32, fontWeight: FontWeight.w900, letterSpacing: 1)),
      ),
    );
  }
}

class _Row {
  _Row(this.word, this.asai, this.seer);

  final String word;
  final String asai;
  String seer;
}

/// `app-yappu-alahidu-spot-error`: find the row with the wrong வாய்ப்பாடு.
class YappuAlahiduSpotErrorActivity extends ConsumerStatefulWidget {
  const YappuAlahiduSpotErrorActivity({super.key, required this.activity, required this.onAnswered});

  final Map<String, dynamic> activity;
  final OnAnswered onAnswered;

  @override
  ConsumerState<YappuAlahiduSpotErrorActivity> createState() => _YappuAlahiduSpotErrorActivityState();
}

class _YappuAlahiduSpotErrorActivityState extends ConsumerState<YappuAlahiduSpotErrorActivity> {
  final _rand = math.Random();
  List<_Row> _rows = [];
  int _errorRow = 0;
  String _explanation = '';
  int? _selected;
  bool _verified = false;
  bool _correct = false;

  @override
  void initState() {
    super.initState();
    _fetch();
  }

  @override
  void didUpdateWidget(YappuAlahiduSpotErrorActivity old) {
    super.didUpdateWidget(old);
    if (!identical(old.activity, widget.activity)) _fetch();
  }

  void _fetch() {
    _selected = null;
    _verified = _correct = false;
    _rows = [];
    _explanation = '';
    ref.read(yappuSeerWordsProvider.future).then((bank) {
      if (!mounted) return;
      final all = shuffled(flattenSeerWords(bank));
      if (all.isEmpty) return;
      setState(() {
        _rows = [for (final w in all.take(3)) _Row(w.word, vaipaaduAsai[w.seer] ?? w.hint, w.seer)];
        _errorRow = _rand.nextInt(_rows.length.clamp(1, 3));
        final right = _rows[_errorRow].seer;
        final wrong = all.length > 3 ? all[3].seer : (right == 'தேமா' ? 'புளிமா' : 'தேமா');
        _rows[_errorRow].seer = wrong;
        _explanation = '"${_rows[_errorRow].word}" என்பது ${_rows[_errorRow].asai} ($right) என வர வேண்டும். ஆனால் $wrong எனத் தவறாகக் குறிக்கப்பட்டுள்ளது.';
      });
    }, onError: (_) {});
  }

  void _verify() {
    if (_verified || _selected == null) return;
    final ok = _selected == _errorRow;
    setState(() {
      _correct = ok;
      _verified = true;
    });
    ok ? Sfx.success() : Sfx.error();
    Future.delayed(const Duration(milliseconds: 1500), () {
      if (mounted) widget.onAnswered({'isCorrect': ok, 'score': ok ? 1 : 0, 'total': 1});
    });
  }

  @override
  Widget build(BuildContext context) {
    final q = stripHtml(str(widget.activity['question'], 'கீழ்க்காணும் அலகிடும் அட்டவணையில் எந்த வரியில் பிழை உள்ளது?'));
    return AlahiduStage(
      title: '🔍 $q',
      subtitle: 'சரியானவற்றை விட்டுவிட்டு, தவறான வரியைத் தேர்ந்தெடுக்கவும்!',
      children: [
        Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 800),
            child: Column(children: [for (var i = 0; i < _rows.length; i++) _rowCard(i)]),
          ),
        ),
        if (_selected != null && !_verified) ...[
          const SizedBox(height: 24),
          Center(child: GameButton(label: 'சரிபார்', icon: Icons.check_circle_outline, fontSize: 18, padding: const EdgeInsets.symmetric(horizontal: 40, vertical: 14), onTap: _verify)),
        ],
        if (_verified) ...[
          const SizedBox(height: 24),
          AlahiduResult(correct: _correct, explanation: _explanation),
        ],
      ],
    );
  }

  Widget _rowCard(int i) {
    final r = _rows[i];
    final picked = _selected == i && !_verified;
    final detected = _verified && i == _errorRow && _correct;
    final wrong = _verified && _selected == i && !_correct;
    final faded = _verified && i != _errorRow && _selected != i;
    final border = picked ? Bs.primary : (detected ? Bs.success : (wrong ? Bs.danger : Bs.border));
    final bg = detected ? Bs.successSubtle : (wrong ? Bs.dangerSubtle : Colors.white);
    Widget box(String text, Color fg) => Container(
      width: double.infinity,
      constraints: const BoxConstraints(minHeight: 35),
      alignment: Alignment.center,
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 4),
      decoration: BoxDecoration(color: Bs.light, borderRadius: BorderRadius.circular(6), border: Border.all(color: Bs.slate200)),
      child: Text(text, textAlign: TextAlign.center, style: TextStyle(fontWeight: FontWeight.w800, fontSize: 14, color: fg, height: 1.2)),
    );
    Widget col(String label, String text, Color fg) => Column(
      children: [
        Text(label, textAlign: TextAlign.center, style: const TextStyle(color: Bs.secondary, fontWeight: FontWeight.w700, fontSize: 12)),
        const SizedBox(height: 4),
        box(text, fg),
      ],
    );
    return FadeIn(
      duration: Duration(milliseconds: 400 + i * 100),
      offset: 10,
      child: GestureDetector(
        onTap: _verified ? null : () => setState(() => _selected = i),
        child: AnimatedScale(
          scale: picked ? 1.02 : 1,
          duration: const Duration(milliseconds: 200),
          child: AnimatedOpacity(
            opacity: faded ? 0.5 : 1,
            duration: const Duration(milliseconds: 200),
            child: Container(
              margin: const EdgeInsets.only(bottom: 16),
              child: Stack(
                alignment: Alignment.center,
                clipBehavior: Clip.none,
                children: [
                  AnimatedContainer(
                    duration: const Duration(milliseconds: 200),
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      color: bg,
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(color: border, width: 3),
                      boxShadow: picked ? shadowLg : shadowSm,
                    ),
                    child: ColorFiltered(
                      colorFilter: faded ? const ColorFilter.matrix(_grey) : const ColorFilter.mode(Colors.transparent, BlendMode.dst),
                      child: Row(
                        children: [
                          Expanded(flex: 30, child: col('சீர்', r.word, Bs.dark)),
                          const Padding(padding: EdgeInsets.symmetric(horizontal: 4), child: Icon(Icons.arrow_circle_right, color: Bs.primary, size: 20)),
                          Expanded(flex: 35, child: col('அசைப் பிரிப்பு', r.asai, Bs.dark)),
                          const Padding(padding: EdgeInsets.symmetric(horizontal: 4), child: Icon(Icons.arrow_circle_right, color: Bs.success, size: 20)),
                          Expanded(flex: 30, child: col('வாய்ப்பாடு', r.seer, Bs.primary)),
                        ],
                      ),
                    ),
                  ),
                  if (detected) const Stamp('DETECTED', color: Color(0xFF15803D), background: Color(0xE6DCFCE7)),
                  if (wrong) const Stamp('WRONG', color: Color(0xFFB91C1C), background: Color(0xE6FEE2E2)),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

const _grey = <double>[
  0.2126, 0.7152, 0.0722, 0, 0,
  0.2126, 0.7152, 0.0722, 0, 0,
  0.2126, 0.7152, 0.0722, 0, 0,
  0, 0, 0, 1, 0,
];
