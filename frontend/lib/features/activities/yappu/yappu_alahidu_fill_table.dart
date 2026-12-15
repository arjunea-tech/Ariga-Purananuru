import 'dart:math' as math;

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/audio/sfx.dart';
import '../../../core/utils/json.dart';
import '../../../shared/ui/bs.dart';
import '../../../shared/ui/common.dart';
import '../../learning/data/learning_repository.dart';
import '../activity_kit.dart';

const vaipaaduAsai = {
  'தேமா': 'நேர் / நேர்',
  'புளிமா': 'நிரை / நேர்',
  'கருவிளம்': 'நிரை / நிரை',
  'கூவிளம்': 'நேர் / நிரை',
  'தேமாங்காய்': 'நேர் / நேர் / நேர்',
  'புளிமாங்காய்': 'நிரை / நேர் / நேர்',
  'கருவிளங்காய்': 'நிரை / நிரை / நேர்',
  'கூவிளங்காய்': 'நேர் / நிரை / நேர்',
  'தேமாங்கனி': 'நேர் / நேர் / நிரை',
  'புளிமாங்கனி': 'நிரை / நேர் / நிரை',
  'கருவிளங்கனி': 'நிரை / நிரை / நிரை',
  'கூவிளங்கனி': 'நேர் / நிரை / நிரை',
};

/// Every `{word, hint, seer}` in the `/yappu-seer-words` bank.
List<({String word, String hint, String seer})> flattenSeerWords(Map<String, dynamic> bank) => [
  for (final e in bank.entries)
    for (final w in asMapList(e.value)) (word: str(w['word']), hint: str(w['hint']), seer: e.key),
];

/// Light grey backdrop shared by the alahidu games (`.magic-orchard-container`).
class AlahiduStage extends StatelessWidget {
  const AlahiduStage({super.key, required this.title, this.subtitle, required this.children});

  final String title;
  final String? subtitle;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 24, horizontal: 8),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(16),
        gradient: const LinearGradient(colors: [Color(0xFFFDFBFB), Color(0xFFEBEDEE)], begin: Alignment.topLeft, end: Alignment.bottomRight),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(title, textAlign: TextAlign.center, style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w700, color: Bs.primary)),
          if (subtitle != null) ...[
            const SizedBox(height: 8),
            Text(subtitle!, textAlign: TextAlign.center, style: const TextStyle(fontWeight: FontWeight.w700, color: Bs.muted, fontSize: 15)),
          ],
          const SizedBox(height: 24),
          ...children,
        ],
      ),
    );
  }
}

/// Solid result banner (`.alert.bg-success` / `.bg-danger`).
class AlahiduResult extends StatelessWidget {
  const AlahiduResult({super.key, required this.correct, this.explanation = '', this.onRetry, this.retryLabel = 'மீண்டும் முயற்சி செய்'});

  final bool correct;
  final String explanation;
  final VoidCallback? onRetry;
  final String retryLabel;

  @override
  Widget build(BuildContext context) {
    return FadeIn(
      offset: 20,
      child: Column(
        children: [
          Container(
            constraints: const BoxConstraints(maxWidth: 600),
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(color: correct ? Bs.success : Bs.danger, borderRadius: BorderRadius.circular(16), boxShadow: shadowSm),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Icon(correct ? Icons.check_circle : Icons.cancel, color: Colors.white, size: 24),
                    const SizedBox(width: 8),
                    Text(correct ? 'சரியான விடை!' : 'தவறான விடை!', style: const TextStyle(color: Colors.white, fontSize: 22, fontWeight: FontWeight.w700)),
                  ],
                ),
                if (explanation.isNotEmpty) ...[
                  const SizedBox(height: 8),
                  Text(explanation, style: const TextStyle(color: Colors.white, fontSize: 16)),
                ],
              ],
            ),
          ),
          if (!correct && onRetry != null) ...[
            const SizedBox(height: 16),
            GameButton(label: retryLabel, icon: Icons.undo, color: Bs.warning, textColor: Bs.dark, padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 10), onTap: onRetry),
          ],
        ],
      ),
    );
  }
}

class _Cell {
  _Cell(this.value, this.missing);

  final String value;
  final bool missing;
  String? answer;
  bool? correct;
}

/// `app-yappu-alahidu-fill-table`: fill the missing சீர் / அசை / வாய்ப்பாடு cells.
class YappuAlahiduFillTableActivity extends ConsumerStatefulWidget {
  const YappuAlahiduFillTableActivity({super.key, required this.activity, required this.onAnswered});

  final Map<String, dynamic> activity;
  final OnAnswered onAnswered;

  @override
  ConsumerState<YappuAlahiduFillTableActivity> createState() => _YappuAlahiduFillTableActivityState();
}

class _YappuAlahiduFillTableActivityState extends ConsumerState<YappuAlahiduFillTableActivity> {
  static const _cols = ['word', 'asai', 'seer'];
  final _rand = math.Random();
  List<Map<String, _Cell>> _rows = [];
  int? _activeRow;
  String? _activeCol;
  bool _verified = false;
  bool _correct = false;
  List<String> _options = [];
  String _explanation = '';

  @override
  void initState() {
    super.initState();
    _fetch();
  }

  @override
  void didUpdateWidget(YappuAlahiduFillTableActivity old) {
    super.didUpdateWidget(old);
    if (!identical(old.activity, widget.activity)) _fetch();
  }

  void _fetch() {
    _verified = _correct = false;
    _rows = [];
    _options = [];
    _explanation = '';
    ref.read(yappuSeerWordsProvider.future).then((bank) {
      if (!mounted) return;
      final all = shuffled(flattenSeerWords(bank));
      if (all.isEmpty) return;
      setState(() => _generate(all.take(2).toList(), all.skip(2).take(4).toList()));
    }, onError: (_) {});
  }

  void _generate(List<({String word, String hint, String seer})> words, List<({String word, String hint, String seer})> distractors) {
    final options = <String>[];
    final expl = StringBuffer();
    _rows = [
      for (final w in words)
        () {
          final asai = vaipaaduAsai[w.seer] ?? w.hint;
          final r = _rand.nextInt(3);
          if (r == 0) options.add(w.word);
          if (r == 1) options.add(asai);
          if (r == 2) options.add(w.seer);
          expl.write('${w.word} என்பது $asai (${w.seer}). ');
          return {'word': _Cell(w.word, r == 0), 'asai': _Cell(asai, r == 1), 'seer': _Cell(w.seer, r == 2)};
        }(),
    ];
    if (distractors.isNotEmpty) {
      options.add(distractors[0].seer);
      if (distractors.length > 1) options.add(vaipaaduAsai[distractors[1].seer] ?? distractors[1].hint);
    }
    _options = shuffled(options);
    _explanation = expl.toString().trim();
    _nextEmpty();
  }

  void _nextEmpty() {
    for (var r = 0; r < _rows.length; r++) {
      for (final c in _cols) {
        final cell = _rows[r][c]!;
        if (cell.missing && cell.answer == null) {
          _activeRow = r;
          _activeCol = c;
          return;
        }
      }
    }
    _activeRow = null;
    _activeCol = null;
  }

  void _fill(String opt) {
    final r = _activeRow;
    final c = _activeCol;
    if (r == null || c == null) return;
    setState(() {
      _rows[r][c]!.answer = opt;
      _nextEmpty();
    });
  }

  bool _used(String opt) => _rows.any((r) => r.values.any((c) => c.answer == opt));

  bool get _allFilled => _rows.every((r) => r.values.every((c) => !c.missing || c.answer != null));

  void _verify() {
    bool check(String? a, String v) => (a ?? '').trim() == v.trim();
    var finalCorrect = true;
    if (_rows.length != 2) {
      for (final r in _rows) {
        for (final c in r.values) {
          if (c.missing) {
            c.correct = c.answer == c.value;
            if (!c.correct!) finalCorrect = false;
          }
        }
      }
    } else {
      // Rows may be filled either way round: score both mappings and keep the better one.
      Map<String, bool> eval(int row, int target) => {
        for (final c in _cols)
          c: _rows[row][c]!.missing ? check(_rows[row][c]!.answer, _rows[target][c]!.value) : _rows[row][c]!.value == _rows[target][c]!.value,
      };
      int score(int row, Map<String, bool> m) => _cols.where((c) => _rows[row][c]!.missing && m[c]!).length;
      final m1 = [eval(0, 0), eval(1, 1)];
      final m2 = [eval(0, 1), eval(1, 0)];
      bool ok(List<Map<String, bool>> m) => m.every((r) => r.values.every((b) => b));
      final m1ok = ok(m1);
      final m2ok = ok(m2);
      final s1 = score(0, m1[0]) + score(1, m1[1]);
      final s2 = score(0, m2[0]) + score(1, m2[1]);
      final use = m2ok || (s2 > s1 && !m1ok) ? m2 : m1;
      for (var r = 0; r < 2; r++) {
        for (final c in _cols) {
          _rows[r][c]!.correct = use[r][c];
        }
      }
      finalCorrect = identical(use, m2) ? m2ok : m1ok;
    }
    setState(() {
      _correct = finalCorrect;
      _verified = true;
    });
    if (finalCorrect) {
      Sfx.success();
      Future.delayed(const Duration(seconds: 1), () {
        if (mounted) widget.onAnswered({'isCorrect': true, 'score': 1, 'total': 1});
      });
    } else {
      Sfx.error();
    }
  }

  void _retry() => setState(() {
    _verified = _correct = false;
    for (final r in _rows) {
      for (final c in r.values) {
        if (c.missing) {
          c.answer = null;
          c.correct = null;
        }
      }
    }
    _nextEmpty();
  });

  @override
  Widget build(BuildContext context) {
    return AlahiduStage(
      title: str(widget.activity['question'], 'கீழ்க்காணும் அலகிடும் அட்டவணையை நிரப்புக:'),
      subtitle: 'சீர், அசை, வாய்ப்பாடு ஆகியவற்றைச் சரியாகப் பொருத்துக!',
      children: [
        Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 800),
            child: Column(
              children: [
                for (var r = 0; r < _rows.length; r++)
                  FadeIn(
                    duration: Duration(milliseconds: 400 + r * 100),
                    offset: 10,
                    child: Container(
                      margin: const EdgeInsets.only(bottom: 16),
                      padding: const EdgeInsets.all(10),
                      decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(16), border: Border.all(color: Bs.slate200, width: 2), boxShadow: shadowSm),
                      child: Row(
                        children: [
                          Expanded(flex: 30, child: _column(r, 'word', 'சீர்', Bs.dark)),
                          const _Arrow(Bs.primary),
                          Expanded(flex: 35, child: _column(r, 'asai', 'அசைப் பிரிப்பு', Bs.dark)),
                          const _Arrow(Bs.success),
                          Expanded(flex: 30, child: _column(r, 'seer', 'வாய்ப்பாடு', Bs.primary)),
                        ],
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 16),
        if (!_verified && _rows.isNotEmpty)
          Center(
            child: Container(
              constraints: const BoxConstraints(maxWidth: 650),
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(16), border: Border.all(color: Bs.border), boxShadow: shadowSm),
              child: Column(
                children: [
                  const Text('விருப்பங்கள் (Options) 🧩', style: TextStyle(fontWeight: FontWeight.w700, fontSize: 18, color: Bs.dark)),
                  const SizedBox(height: 14),
                  Wrap(
                    alignment: WrapAlignment.center,
                    spacing: 10,
                    runSpacing: 10,
                    children: [for (final o in _options) _optionButton(o)],
                  ),
                ],
              ),
            ),
          ),
        if (_allFilled && !_verified && _rows.isNotEmpty) ...[
          const SizedBox(height: 24),
          Center(child: GameButton(label: 'சரிபார் (Verify)', icon: Icons.done_all, fontSize: 18, padding: const EdgeInsets.symmetric(horizontal: 40, vertical: 14), onTap: _verify)),
        ],
        if (_verified) ...[
          const SizedBox(height: 24),
          AlahiduResult(correct: _correct, explanation: _explanation, onRetry: _retry),
        ],
      ],
    );
  }

  Widget _column(int r, String col, String label, Color fg) {
    final cell = _rows[r][col]!;
    return Column(
      children: [
        Text(label, textAlign: TextAlign.center, style: const TextStyle(color: Bs.secondary, fontWeight: FontWeight.w700, fontSize: 12)),
        const SizedBox(height: 4),
        cell.missing ? _slot(r, col, cell) : _filledBox(cell.value, fg),
      ],
    );
  }

  Widget _filledBox(String text, Color fg) => Container(
    width: double.infinity,
    constraints: const BoxConstraints(minHeight: 35),
    alignment: Alignment.center,
    padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 4),
    decoration: BoxDecoration(color: Bs.light, borderRadius: BorderRadius.circular(6), border: Border.all(color: Bs.slate200)),
    child: Text(text, textAlign: TextAlign.center, style: TextStyle(fontWeight: FontWeight.w800, fontSize: 14, color: fg, height: 1.2)),
  );

  Widget _slot(int r, String col, _Cell cell) {
    final active = !_verified && _activeRow == r && _activeCol == col;
    var bg = Bs.slate50;
    var border = Bs.slate400;
    var fg = Bs.slate600;
    var dashed = true;
    if (_verified) {
      dashed = false;
      if (cell.correct == true) {
        bg = const Color(0xFFDCFCE7);
        border = const Color(0xFF22C55E);
        fg = const Color(0xFF166534);
      } else {
        bg = const Color(0xFFFEE2E2);
        border = const Color(0xFFEF4444);
        fg = const Color(0xFF991B1B);
      }
    } else if (active) {
      bg = const Color(0xFFEFF6FF);
      border = const Color(0xFF3B82F6);
      fg = const Color(0xFF1D4ED8);
      dashed = false;
    } else if (cell.answer != null) {
      bg = Colors.white;
      border = const Color(0xFF3B82F6);
      fg = const Color(0xFF1E40AF);
      dashed = false;
    }
    Widget box = AnimatedScale(
      scale: active ? 1.05 : 1,
      duration: const Duration(milliseconds: 200),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 200),
        width: double.infinity,
        constraints: const BoxConstraints(minHeight: 35),
        alignment: Alignment.center,
        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 4),
        decoration: BoxDecoration(
          color: bg,
          borderRadius: BorderRadius.circular(6),
          border: Border.all(color: dashed ? border.withValues(alpha: 0.8) : border, width: 2),
          boxShadow: active ? const [BoxShadow(color: Color(0x333B82F6), spreadRadius: 4)] : null,
        ),
        child: Text(cell.answer ?? '?', textAlign: TextAlign.center, style: TextStyle(fontWeight: FontWeight.w800, fontSize: 14, color: fg, height: 1.2)),
      ),
    );
    if (_verified && cell.correct != true) box = Shake(trigger: 1, distance: 5, child: box);
    return GestureDetector(
      onTap: _verified ? null : () => setState(() {
        _activeRow = r;
        _activeCol = col;
      }),
      child: box,
    );
  }

  Widget _optionButton(String o) {
    final used = _used(o);
    return Pressable(
      onTap: used ? null : () => _fill(o),
      child: Opacity(
        opacity: used ? 0.5 : 1,
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
          decoration: BoxDecoration(
            color: used ? Bs.slate100 : Colors.white,
            border: Border.all(color: Bs.slate300, width: 2),
            borderRadius: BorderRadius.circular(12),
            boxShadow: shadowSm,
          ),
          child: Text(o, style: const TextStyle(fontWeight: FontWeight.w700, color: Bs.slate700, fontSize: 16)),
        ),
      ),
    );
  }
}

class _Arrow extends StatelessWidget {
  const _Arrow(this.color);

  final Color color;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(horizontal: 4),
    child: Icon(Icons.arrow_circle_right, color: color, size: 20),
  );
}
