import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../../../core/audio/sfx.dart';
import '../../../core/utils/json.dart';
import '../../../shared/ui/bs.dart';
import '../../../shared/ui/common.dart';
import '../activity_kit.dart';
import 'yappu_asai_detective.dart';

const _orange = Color(0xFFEA580C);
const _orangeDark = Color(0xFFC2410C);

const _defaults = [
  {
    'word': 'தமிழ்',
    'correctSplits': ['த', 'மி', 'ழ்'],
    'wrongOptions': [['த', 'மி', 'ள்'], ['த', 'மி', 'ல்'], ['த', 'மி', 'ழ']],
    'explanation': '"தமிழ்" என்ற சொல்லில் இடையின எழுத்து "ழ்" வரும். இடையின ழகர மெய்யை தவறாக "ள்" அல்லது "ல்" எழுதக்கூடாது.',
  },
  {
    'word': 'கல்வி',
    'correctSplits': ['க', 'ல்', 'வி'],
    'wrongOptions': [['க', 'ள்', 'வி'], ['க', 'ழ்', 'வி'], ['க', 'ல்', 'வ']],
    'explanation': '"கல்வி" என்ற சொல்லில் "ல்" என்ற இடையின மெய் வரும். தவறாக "ள்" அல்லது "ழ்" எழுதக்கூடாது.',
  },
  {
    'word': 'மரம்',
    'correctSplits': ['ம', 'ர', 'ம்'],
    'wrongOptions': [['ம', 'ற', 'ம்'], ['ம', 'ர', 'ன்'], ['ம', 'ற', 'ன்']],
    'explanation': '"மரம்" என்ற சொல்லில் "ர" என்ற இடையின மெய் வரும். தவறாக "ற்" (வல்லினம்) எழுதக்கூடாது.',
  },
  {
    'word': 'மழை',
    'correctSplits': ['ம', 'ழை'],
    'wrongOptions': [['ம', 'லை'], ['ம', 'ளை'], ['மா', 'ழை']],
    'explanation': '"மழை" என்ற சொல்லில் "ழ்" என்ற இடையின மெய் வரும். தவறாக "ல்" அல்லது "ள்" எழுதக்கூடாது.',
  },
];

List<String> _strings(Object? v) => asList(v).map((e) => str(e)).toList();

/// `app-eluthu-detective`: pick the correctly spelt word (மயங்கொலி).
class EluthuDetectiveActivity extends ActivityWidget {
  const EluthuDetectiveActivity({super.key, required super.activity, required super.onAnswered});

  @override
  State<EluthuDetectiveActivity> createState() => _EluthuDetectiveActivityState();
}

class _EluthuDetectiveActivityState extends State<EluthuDetectiveActivity> {
  final _rand = math.Random();
  List<DetectiveChallenge> _list = [];
  int _index = 0;
  int _score = 0;
  int _total = 0;
  int _streak = 0;

  @override
  void initState() {
    super.initState();
    _init();
  }

  @override
  void didUpdateWidget(EluthuDetectiveActivity old) {
    super.didUpdateWidget(old);
    if (!identical(old.activity, widget.activity)) _init();
  }

  void _init() {
    final a = widget.activity;
    List<Map<String, dynamic>> source;
    if (truthy(a['word']) && truthy(a['correctSplits'])) {
      source = [a];
    } else if (asList(a['challenges']).isNotEmpty) {
      source = asMapList(a['challenges']);
    } else {
      source = _defaults.map((m) => Map<String, dynamic>.from(m)).toList();
    }
    source = shuffled(source).take(10).toList();
    _list = source.map((c) {
      final correct = _strings(c['correctSplits']);
      final options = <DetectiveOption>[DetectiveOption(correct, true, correct.join())];
      for (final w in asList(c['wrongOptions']).map(_strings)) {
        options.add(DetectiveOption(w, false, w.join()));
      }
      const chars = ['ள', 'ழ', 'ல', 'ற', 'ர', 'ண', 'ன', 'ந'];
      while (options.length < 4) {
        final word = str(c['word']);
        final fallback = (word.isEmpty ? '' : word.substring(0, word.length - 1)) + chars[_rand.nextInt(chars.length)];
        if (options.any((o) => o.label == fallback)) break;
        options.add(DetectiveOption([fallback], false, fallback));
      }
      return DetectiveChallenge(str(c['word']), shuffled(options), str(c['explanation']));
    }).toList();
    _index = 0;
    _score = _total = _streak = 0;
  }

  DetectiveChallenge? get _current => _index < _list.length ? _list[_index] : null;

  void _select(int i) {
    final c = _current;
    if (c == null || c.answered) return;
    setState(() {
      c.selected = i;
      _total++;
      if (c.correct) {
        _score += 10;
        _streak++;
      } else {
        _streak = 0;
      }
    });
    c.correct ? Sfx.success() : Sfx.error();
    widget.onAnswered({'isCorrect': c.correct, 'score': _score, 'total': _total});
  }

  void _next() => setState(() {
    if (_index + 1 < _list.length) {
      _index++;
    } else {
      _init();
    }
  });

  Widget _pill(Widget child, Color bg) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 4),
    decoration: BoxDecoration(color: bg, borderRadius: BorderRadius.circular(999)),
    child: child,
  );

  @override
  Widget build(BuildContext context) {
    final c = _current;
    const pillText = TextStyle(fontSize: 13, fontWeight: FontWeight.w700);
    return Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 480),
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(16), boxShadow: const [BoxShadow(color: Color(0x12000000), blurRadius: 12, offset: Offset(0, 2))]),
                child: Wrap(
                  alignment: WrapAlignment.spaceBetween,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
                      decoration: BoxDecoration(gradient: const LinearGradient(colors: [_orange, _orangeDark]), borderRadius: BorderRadius.circular(999)),
                      child: const Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(Icons.edit_note, color: Colors.white, size: 16),
                          SizedBox(width: 8),
                          Text('எழுத்து பிழை திருத்துதல்', style: TextStyle(color: Colors.white, fontWeight: FontWeight.w700, fontSize: 13.6)),
                        ],
                      ),
                    ),
                    Wrap(
                      spacing: 8,
                      children: [
                        _pill(Row(mainAxisSize: MainAxisSize.min, children: [const Icon(Icons.star, size: 13, color: Color(0xFF92400E)), const SizedBox(width: 4), Text('$_score', style: pillText.copyWith(color: const Color(0xFF92400E)))]), const Color(0xFFFEF9C3)),
                        if (_list.isNotEmpty)
                          _pill(Row(mainAxisSize: MainAxisSize.min, children: [const Icon(Icons.checklist, size: 13, color: Color(0xFF0369A1)), const SizedBox(width: 4), Text('${_index + 1} / ${_list.length}', style: pillText.copyWith(color: const Color(0xFF0369A1)))]), const Color(0xFFE0F2FE)),
                        if (_streak >= 2) _pill(Text('🔥 $_streak', style: pillText.copyWith(color: _orangeDark)), const Color(0xFFFFEDD5)),
                      ],
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 16),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                decoration: BoxDecoration(color: const Color(0xFFFFF7ED), borderRadius: BorderRadius.circular(12), border: const Border(left: BorderSide(color: Color(0xFFF97316), width: 4))),
                child: const Text.rich(
                  TextSpan(
                    style: TextStyle(fontSize: 14, color: Color(0xFF374151), fontWeight: FontWeight.w500),
                    children: [
                      WidgetSpan(alignment: PlaceholderAlignment.middle, child: Padding(padding: EdgeInsets.only(right: 8), child: Icon(Icons.lightbulb, size: 16, color: Color(0xFFF97316)))),
                      TextSpan(text: 'கீழே உள்ள சொல்லை '),
                      TextSpan(text: 'சரியான மயங்கொலி எழுத்துகளுடன்', style: TextStyle(fontWeight: FontWeight.w700)),
                      TextSpan(text: ' பிரித்த விடையைக் கண்டுபிடிக்கவும்!'),
                    ],
                  ),
                ),
              ),
              if (c != null) ...[
                const SizedBox(height: 16),
                Container(
                  padding: const EdgeInsets.symmetric(vertical: 24, horizontal: 16),
                  decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(20), boxShadow: const [BoxShadow(color: Color(0x1FEA580C), blurRadius: 24, offset: Offset(0, 6))]),
                  child: Column(
                    children: [
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 3),
                        decoration: BoxDecoration(color: const Color(0xFFFFF7ED), borderRadius: BorderRadius.circular(999)),
                        child: const Text('🔍 சரியான சொல்லைக் கண்டுபிடி', style: TextStyle(color: _orange, fontSize: 12, fontWeight: FontWeight.w700)),
                      ),
                      const SizedBox(height: 12),
                      const Text('???', style: TextStyle(fontSize: 56, fontWeight: FontWeight.w800, color: Bs.slate300)),
                    ],
                  ),
                ),
                const SizedBox(height: 16),
                for (var i = 0; i < c.options.length; i++) Padding(padding: const EdgeInsets.only(bottom: 10), child: _option(c, i)),
                if (c.answered) ...[
                  const SizedBox(height: 6),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
                    decoration: BoxDecoration(
                      color: c.correct ? const Color(0xFFDCFCE7) : const Color(0xFFFEE2E2),
                      borderRadius: BorderRadius.circular(16),
                      border: Border(left: BorderSide(color: c.correct ? const Color(0xFF22C55E) : const Color(0xFFEF4444), width: 4)),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Icon(c.correct ? Icons.check_circle : Icons.report, size: 18, color: c.correct ? const Color(0xFF15803D) : const Color(0xFF991B1B)),
                            const SizedBox(width: 8),
                            Expanded(
                              child: Text(
                                c.correct ? 'அற்புதம்! சரியான மயங்கொலி எழுத்தைக் கண்டுபிடித்துவிட்டீர்கள்!' : 'பிழையான விடை!',
                                style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700, color: c.correct ? const Color(0xFF15803D) : const Color(0xFF991B1B)),
                              ),
                            ),
                          ],
                        ),
                        if (c.explanation.isNotEmpty) ...[
                          const SizedBox(height: 8),
                          Text(c.explanation, style: const TextStyle(fontSize: 13.6, color: Color(0xFF374151), height: 1.6)),
                        ],
                        const SizedBox(height: 8),
                        Align(
                          alignment: Alignment.centerRight,
                          child: GameButton(
                            label: 'அடுத்த சவால்',
                            icon: Icons.arrow_forward,
                            trailingIcon: true,
                            fontSize: 15,
                            padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 10),
                            gradient: const LinearGradient(colors: [_orange, _orangeDark]),
                            shadow: const [BoxShadow(color: Color(0x4DEA580C), blurRadius: 12, offset: Offset(0, 4))],
                            onTap: _next,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ],
            ],
          ),
        ),
      ),
    );
  }

  Widget _option(DetectiveChallenge c, int i) {
    final opt = c.options[i];
    final good = c.answered && opt.isCorrect;
    final bad = c.answered && c.selected == i && !opt.isCorrect;
    final bg = good ? const Color(0xFFDCFCE7) : (bad ? const Color(0xFFFEE2E2) : Colors.white);
    final border = good ? const Color(0xFF22C55E) : (bad ? const Color(0xFFEF4444) : Bs.slate200);
    final fg = good ? const Color(0xFF15803D) : (bad ? const Color(0xFF991B1B) : const Color(0xFF374151));
    return Pressable(
      onTap: c.answered ? null : () => _select(i),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 150),
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
        decoration: BoxDecoration(color: bg, borderRadius: BorderRadius.circular(16), border: Border.all(color: border, width: 2)),
        child: Row(
          children: [
            Container(
              width: 32,
              height: 32,
              alignment: Alignment.center,
              decoration: BoxDecoration(shape: BoxShape.circle, color: good ? const Color(0xFF16A34A) : (bad ? const Color(0xFFDC2626) : Bs.slate100)),
              child: Text('ABCD'[i.clamp(0, 3)], style: TextStyle(fontWeight: FontWeight.w800, fontSize: 13.6, color: good || bad ? Colors.white : Bs.slate500)),
            ),
            const SizedBox(width: 12),
            Expanded(child: Text(opt.label, style: TextStyle(fontSize: 15, fontWeight: FontWeight.w600, color: fg, height: 1.4))),
            if (good) const Text('✅', style: TextStyle(fontSize: 19)),
            if (bad) const Text('❌', style: TextStyle(fontSize: 19)),
          ],
        ),
      ),
    );
  }
}
