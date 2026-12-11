import 'dart:math' as math;

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/audio/sfx.dart';
import '../../../core/utils/json.dart';
import '../../../shared/ui/bs.dart';
import '../../../shared/ui/common.dart';
import '../../learning/data/learning_repository.dart';
import '../activity_kit.dart';
import 'yappu_alahidu_fill_table.dart';

String _startAsai(String seer) {
  if (seer.startsWith('தேமா') || seer.startsWith('கூவிளம்')) return 'நேர்';
  if (seer.startsWith('புளிமா') || seer.startsWith('கருவிளம்')) return 'நிரை';
  return 'நேர்';
}

String? _requiredNext(String seer) {
  if (seer.endsWith('மா')) return 'நிரை';
  if (seer.endsWith('விளம்') || seer.endsWith('காய்')) return 'நேர்';
  return null;
}

String _ruleText(String seer) {
  if (seer.isEmpty) return 'சரியான சீர் பெற வேண்டும்';
  if (seer.endsWith('மா')) return "'நிரை' அசையில் தொடங்கும் சீர் சேர வேண்டும் (மாமுன் நிரை)";
  if (seer.endsWith('விளம்')) return "'நேர்' அசையில் தொடங்கும் சீர் சேர வேண்டும் (விளம்முன் நேர்)";
  if (seer.endsWith('காய்')) return "'நேர்' அசையில் தொடங்கும் சீர் சேர வேண்டும் (காய்முன் நேர்)";
  return 'சரியான சீர் சேர வேண்டும்';
}

typedef _Word = ({String word, String seer});
typedef _Opt = ({String word, String seer, bool isCorrect, String explanation});

const _wood = Color(0xFFB45309);
const _dirt = Color(0xFF78350F);

/// `app-yappu-alahidu-fix-thalai`: pick the middle plank so the தளை holds.
class YappuAlahiduFixThalaiActivity extends ConsumerStatefulWidget {
  const YappuAlahiduFixThalaiActivity({super.key, required this.activity, required this.onAnswered});

  final Map<String, dynamic> activity;
  final OnAnswered onAnswered;

  @override
  ConsumerState<YappuAlahiduFixThalaiActivity> createState() => _YappuAlahiduFixThalaiActivityState();
}

class _YappuAlahiduFixThalaiActivityState extends ConsumerState<YappuAlahiduFixThalaiActivity> {
  final _rand = math.Random();
  _Word? _first;
  _Word? _last;
  List<_Opt> _options = [];
  int? _selected;
  bool _verified = false;
  bool _correct = false;

  @override
  void initState() {
    super.initState();
    _fetch();
  }

  @override
  void didUpdateWidget(YappuAlahiduFixThalaiActivity old) {
    super.didUpdateWidget(old);
    if (!identical(old.activity, widget.activity)) _fetch();
  }

  void _fetch() {
    _selected = null;
    _verified = _correct = false;
    ref.read(yappuSeerWordsProvider.future).then((bank) {
      if (!mounted) return;
      final all = [
        for (final w in flattenSeerWords(bank))
          if (w.seer.endsWith('மா') || w.seer.endsWith('விளம்') || w.seer.endsWith('காய்')) (word: w.word, seer: w.seer),
      ];
      setState(() => _generate(all));
    }, onError: (_) {});
  }

  T _pick<T>(List<T> l) => l[_rand.nextInt(l.length)];

  void _generate(List<_Word> all) {
    if (all.length < 5) return;
    for (var attempt = 0; attempt < 100; attempt++) {
      final first = _pick(all);
      final reqMid = _requiredNext(first.seer);
      if (reqMid == null) continue;
      final mids = all.where((w) => _startAsai(w.seer) == reqMid).toList();
      if (mids.isEmpty) continue;
      final mid = _pick(mids);
      final reqLast = _requiredNext(mid.seer);
      if (reqLast == null) continue;
      final lasts = all.where((w) => _startAsai(w.seer) == reqLast).toList();
      if (lasts.isEmpty) continue;
      final wrongs = all.where((w) => _startAsai(w.seer) != reqMid).toList();
      if (wrongs.length < 2) continue;
      final w1 = _pick(wrongs);
      final w2 = _pick(wrongs);
      String bad(_Word w) => "தவறான விடை! '${first.word}' (${first.seer}) அடுத்து '${_startAsai(w.seer)}' அசை வரக்கூடாது. தளை தட்டுகிறது.";
      _first = first;
      _last = _pick(lasts);
      _options = shuffled<_Opt>([
        (
          word: mid.word,
          seer: mid.seer,
          isCorrect: true,
          explanation: "சரியான விடை! '${first.word}' (${first.seer}) அடுத்து '${_startAsai(mid.seer)}' அசை தொடங்கக்கூடிய '${mid.word}' (${mid.seer}) வந்துள்ளதால் தளை தட்டவில்லை.",
        ),
        (word: w1.word, seer: w1.seer, isCorrect: false, explanation: bad(w1)),
        (word: w2.word, seer: w2.seer, isCorrect: false, explanation: bad(w2)),
      ]);
      return;
    }
  }

  void _verify() {
    if (_verified || _selected == null) return;
    final ok = _options[_selected!].isCorrect;
    setState(() {
      _correct = ok;
      _verified = true;
    });
    ok ? Sfx.success() : Sfx.error();
    Future.delayed(const Duration(milliseconds: 1500), () {
      if (mounted) widget.onAnswered({'isCorrect': ok, 'score': ok ? 1 : 0, 'total': 1});
    });
  }

  Widget _seerBadge(String seer, {Color bg = Bs.warning, BoxBorder? border}) => Container(
    margin: const EdgeInsets.only(top: 4),
    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
    decoration: BoxDecoration(color: bg, borderRadius: BorderRadius.circular(999), border: border, boxShadow: shadowSm),
    child: Text('🏷️ $seer', textAlign: TextAlign.center, style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w700, color: Bs.dark)),
  );

  @override
  Widget build(BuildContext context) {
    final first = _first;
    final sel = _selected == null ? null : _options[_selected!];
    final textSize = (MediaQuery.sizeOf(context).width * 0.025).clamp(11.0, 19.0);
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 24, horizontal: 8),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(16),
        gradient: const LinearGradient(colors: [Color(0xFFE0F2FE), Color(0xFFBAE6FD), Color(0xFF3B82F6)], stops: [0, 0.4, 1], begin: Alignment.topCenter, end: Alignment.bottomCenter),
      ),
      child: Column(
        children: [
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 8),
            decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(999), boxShadow: shadowSm),
            child: const Text('தளை தட்டாமல் இருக்க நடுவில் எந்தச் சீர் வர வேண்டும்?', textAlign: TextAlign.center, style: TextStyle(color: Bs.primary, fontWeight: FontWeight.w700, fontSize: 20)),
          ),
          const SizedBox(height: 8),
          const Text(
            'தளை தட்டாமல் இருக்க சரியான மரப்பலகையைத் தேர்ந்தெடுத்து பாலத்தை இணைக்கவும்! 🌉',
            textAlign: TextAlign.center,
            style: TextStyle(color: Colors.white, fontWeight: FontWeight.w700, fontSize: 15, shadows: [Shadow(color: Color(0x80000000), blurRadius: 3, offset: Offset(1, 1))]),
          ),
          const SizedBox(height: 16),
          if (first != null) ...[
            PopIn(
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(999), border: Border.all(color: Bs.primary, width: 2), boxShadow: shadowSm),
                child: Wrap(
                  crossAxisAlignment: WrapCrossAlignment.center,
                  spacing: 8,
                  runSpacing: 4,
                  children: [
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                      decoration: BoxDecoration(color: Bs.primary, borderRadius: BorderRadius.circular(6)),
                      child: const Text('💡 குறிப்பு (Rule)', style: TextStyle(color: Colors.white, fontSize: 11.5, fontWeight: FontWeight.w700)),
                    ),
                    Text.rich(
                      TextSpan(
                        style: const TextStyle(fontSize: 13.6, color: Bs.dark),
                        children: [
                          TextSpan(text: first.word, style: const TextStyle(fontWeight: FontWeight.w700)),
                          TextSpan(text: ' (${first.seer}) ➔ '),
                          TextSpan(text: _ruleText(first.seer), style: const TextStyle(fontWeight: FontWeight.w700)),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 16),
            ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 750),
              child: IntrinsicHeight(
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Expanded(child: _cliff(first.word, first.seer, textSize, walker: false)),
                    const SizedBox(width: 6),
                    Expanded(child: _gap(sel, textSize)),
                    const SizedBox(width: 6),
                    if (_last != null) Expanded(child: _cliff(_last!.word, _last!.seer, textSize, walker: _verified && _correct)),
                  ],
                ),
              ),
            ),
          ],
          if (!_verified && _options.isNotEmpty) ...[
            const SizedBox(height: 24),
            Wrap(
              alignment: WrapAlignment.center,
              spacing: 10,
              runSpacing: 10,
              children: [for (var i = 0; i < _options.length; i++) _plankOption(i)],
            ),
          ],
          if (_selected != null && !_verified) ...[
            const SizedBox(height: 24),
            GameButton(
              label: 'பாலத்தை இணை! (Verify)',
              icon: Icons.hardware,
              color: Bs.warning,
              textColor: Bs.dark,
              fontSize: 18,
              border: Border.all(color: Colors.white, width: 2),
              shadow: shadowLg,
              padding: const EdgeInsets.symmetric(horizontal: 40, vertical: 14),
              onTap: _verify,
            ),
          ],
          if (_verified && sel != null) ...[
            const SizedBox(height: 24),
            FadeIn(
              offset: 20,
              child: Container(
                width: double.infinity,
                constraints: const BoxConstraints(maxWidth: 600),
                padding: const EdgeInsets.all(24),
                decoration: BoxDecoration(
                  color: _correct ? Bs.successSubtle : Bs.dangerSubtle,
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: _correct ? const Color(0xFFA3CFBB) : const Color(0xFFF1AEB5)),
                  boxShadow: shadowMd,
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Icon(_correct ? Icons.check_circle : Icons.cancel, size: 24, color: _correct ? const Color(0xFF0A3622) : const Color(0xFF58151C)),
                        const SizedBox(width: 8),
                        Text(_correct ? 'சரியான விடை!' : 'தவறான விடை!', style: TextStyle(fontSize: 22, fontWeight: FontWeight.w700, color: _correct ? const Color(0xFF0A3622) : const Color(0xFF58151C))),
                      ],
                    ),
                    const SizedBox(height: 8),
                    Text(sel.explanation, style: TextStyle(fontSize: 16, color: _correct ? const Color(0xFF0A3622) : const Color(0xFF58151C))),
                  ],
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _cliff(String word, String seer, double size, {required bool walker}) {
    return Stack(
      clipBehavior: Clip.none,
      children: [
        Container(
          constraints: const BoxConstraints(minHeight: 120),
          padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 12),
          decoration: const BoxDecoration(
            color: _dirt,
            border: Border(top: BorderSide(color: Color(0xFF16A34A), width: 15)),
            borderRadius: BorderRadius.vertical(top: Radius.circular(8)),
            boxShadow: shadowLg,
          ),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Text(word, textAlign: TextAlign.center, style: TextStyle(color: Colors.white, fontWeight: FontWeight.w700, fontSize: size, height: 1.1, shadows: const [Shadow(color: Color(0xCC000000), blurRadius: 2, offset: Offset(1, 1))])),
              if (seer.isNotEmpty) _seerBadge(seer),
            ],
          ),
        ),
        if (walker)
          Positioned(
            top: -30,
            left: 10,
            child: TweenAnimationBuilder<double>(
              tween: Tween(begin: 0, end: 1),
              duration: const Duration(milliseconds: 1500),
              builder: (context, t, child) => Opacity(opacity: (t / 0.1).clamp(0, 1), child: Transform.translate(offset: Offset(-150 + 170 * t, 0), child: child)),
              child: const Icon(Icons.directions_walk, color: Colors.white, size: 32),
            ),
          ),
      ],
    );
  }

  Widget _gap(_Opt? sel, double size) {
    return Stack(
      alignment: Alignment.center,
      children: [
        Positioned(top: 30, left: -6, right: -6, child: Container(height: 4, decoration: const BoxDecoration(color: Color(0xFF451A03), boxShadow: [BoxShadow(color: Color(0x80000000), blurRadius: 2, offset: Offset(0, 1))]))),
        Positioned(bottom: 30, left: -6, right: -6, child: Container(height: 4, decoration: const BoxDecoration(color: Color(0xFF451A03), boxShadow: [BoxShadow(color: Color(0x80000000), blurRadius: 2, offset: Offset(0, 1))]))),
        Padding(
          padding: const EdgeInsets.symmetric(vertical: 8),
          child: CustomPaint(
            foregroundPainter: sel == null ? const _DashedBorder() : null,
            child: Container(
              width: double.infinity,
              padding: const EdgeInsets.all(4),
              alignment: Alignment.center,
              decoration: sel == null
                  ? null
                  : BoxDecoration(
                      color: const Color(0xFFD97706),
                      borderRadius: BorderRadius.circular(8),
                      border: const Border(
                        top: BorderSide(color: _dirt, width: 2),
                        left: BorderSide(color: _dirt, width: 2),
                        right: BorderSide(color: _dirt, width: 2),
                        bottom: BorderSide(color: _dirt, width: 5),
                      ),
                      boxShadow: shadowLg,
                    ),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  if (sel == null) const Icon(Icons.help_outline, color: Bs.light, size: 28),
                  Text(sel?.word ?? 'விடுபட்ட பலகை', textAlign: TextAlign.center, style: TextStyle(color: sel == null ? Bs.light : Colors.white, fontWeight: FontWeight.w700, fontSize: size)),
                  if (sel != null && sel.seer.isNotEmpty) _seerBadge(sel.seer, bg: Bs.light),
                ],
              ),
            ),
          ),
        ),
      ],
    );
  }

  Widget _plankOption(int i) {
    final o = _options[i];
    final picked = _selected == i;
    return Pressable(
      onTap: () => setState(() => _selected = i),
      child: AnimatedScale(
        scale: picked ? 1.05 : 1,
        duration: const Duration(milliseconds: 200),
        curve: Curves.easeOutBack,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 200),
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 10),
          decoration: BoxDecoration(
            color: picked ? const Color(0xFFF59E0B) : _wood,
            borderRadius: BorderRadius.circular(8),
            border: Border(
              top: BorderSide(color: picked ? Colors.white : _dirt, width: 2),
              left: BorderSide(color: picked ? Colors.white : _dirt, width: 2),
              right: BorderSide(color: picked ? Colors.white : _dirt, width: 2),
              bottom: BorderSide(color: picked ? Colors.white : _dirt, width: 5),
            ),
            boxShadow: picked ? const [BoxShadow(color: Color(0xCCFCD34D), blurRadius: 15)] : const [BoxShadow(color: Color(0x66000000), blurRadius: 6, offset: Offset(0, 4))],
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(o.word, style: TextStyle(color: picked ? _dirt : Colors.white, fontWeight: FontWeight.w700, fontSize: 16)),
              if (o.seer.isNotEmpty) _seerBadge(o.seer, bg: Bs.light.withValues(alpha: 0.9), border: Border.all(color: Bs.secondary)),
            ],
          ),
        ),
      ),
    );
  }
}

class _DashedBorder extends CustomPainter {
  const _DashedBorder();

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = Colors.white.withValues(alpha: 0.5)
      ..strokeWidth = 3
      ..style = PaintingStyle.stroke;
    final path = Path()..addRRect(RRect.fromRectAndRadius(Offset.zero & size, const Radius.circular(8)));
    for (final metric in path.computeMetrics()) {
      for (double d = 0; d < metric.length; d += 12) {
        canvas.drawPath(metric.extractPath(d, d + 7), paint);
      }
    }
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}
