import 'package:material_ui/material_ui.dart';

import '../../../core/audio/sfx.dart';
import '../../../core/tamil/tamil_nlp.dart';
import '../../../core/utils/json.dart';
import '../../../shared/ui/bs.dart';
import '../../../shared/ui/common.dart';
import '../activity_kit.dart';

const _orange = Color(0xFFEA580C);
const _orangeDark = Color(0xFFC2410C);

class DetectiveOption {
  const DetectiveOption(this.splits, this.isCorrect, this.label);

  final List<String> splits;
  final bool isCorrect;
  final String label;
}

class DetectiveChallenge {
  DetectiveChallenge(this.word, this.options, this.explanation);

  final String word;
  final List<DetectiveOption> options;
  final String explanation;
  int? selected;
  bool get answered => selected != null;
  bool get correct => selected != null && options[selected!].isCorrect;
}

List<String> _strings(Object? v) => asList(v).map((e) => str(e)).toList();

/// `app-yappu-asai-detective`: pick the correct asai split of a word.
class YappuAsaiDetectiveActivity extends ActivityWidget {
  const YappuAsaiDetectiveActivity({super.key, required super.activity, required super.onAnswered});

  @override
  State<YappuAsaiDetectiveActivity> createState() => _YappuAsaiDetectiveActivityState();
}

class _YappuAsaiDetectiveActivityState extends State<YappuAsaiDetectiveActivity> {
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
  void didUpdateWidget(YappuAsaiDetectiveActivity old) {
    super.didUpdateWidget(old);
    if (!identical(old.activity, widget.activity)) _init();
  }

  void _init() {
    var source = shuffled(asMapList(widget.activity['challenges']));
    if (source.length > 10) source = source.sublist(0, 10);
    _list = source.map((c) {
      final word = str(c['word']);
      final correct = _strings(c['correctSplits']);
      final options = <DetectiveOption>[DetectiveOption(correct, true, correct.join(' / '))];
      final wrongs = asList(c['wrongOptions']).isNotEmpty
          ? asList(c['wrongOptions']).map(_strings).toList()
          : (c['incorrectSplits'] != null ? [_strings(c['incorrectSplits'])] : <List<String>>[]);
      for (final w in wrongs) {
        options.add(DetectiveOption(w, false, w.join(' / ')));
      }
      if (options.length < 4 && word.isNotEmpty) {
        final letters = TamilNlp.splitTamilLetters(word);
        if (letters.isNotEmpty) {
          final candidates = [
            letters,
            [letters.first, letters.sublist(1).join()],
            [letters.sublist(0, letters.length - 1).join(), letters.last],
            [word],
          ];
          for (final cand in candidates) {
            if (options.length >= 4) break;
            final key = cand.join('/');
            if (!options.any((o) => o.splits.join('/') == key)) options.add(DetectiveOption(cand, false, cand.join(' / ')));
          }
        }
      }
      return DetectiveChallenge(word, shuffled(options), str(c['explanation']));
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

  @override
  Widget build(BuildContext context) {
    final c = _current;
    return Center(
      child: Container(
        constraints: const BoxConstraints(maxWidth: 680),
        padding: const EdgeInsets.all(22),
        decoration: BoxDecoration(
          gradient: const LinearGradient(colors: [Color(0xFFFFF7ED), Color(0xFFFFEDD5), Color(0xFFFEF3C7)], begin: Alignment.topLeft, end: Alignment.bottomRight),
          borderRadius: BorderRadius.circular(28),
          border: Border.all(color: Colors.white, width: 3),
          boxShadow: const [BoxShadow(color: Color(0x1FEA580C), blurRadius: 40, offset: Offset(0, 15))],
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Wrap(
              alignment: WrapAlignment.spaceBetween,
              crossAxisAlignment: WrapCrossAlignment.center,
              spacing: 10,
              runSpacing: 10,
              children: [
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 10),
                  decoration: BoxDecoration(
                    gradient: const LinearGradient(colors: [_orange, _orangeDark]),
                    borderRadius: BorderRadius.circular(30),
                    boxShadow: const [BoxShadow(color: Color(0x4DEA580C), blurRadius: 18, offset: Offset(0, 6))],
                  ),
                  child: const Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(Icons.search, color: Colors.white, size: 18),
                      SizedBox(width: 8),
                      Flexible(child: Text('அசை பிழை திருத்துதல் (Asai Detective)', style: TextStyle(color: Colors.white, fontWeight: FontWeight.w800, fontSize: 16.8))),
                    ],
                  ),
                ),
                Wrap(
                  spacing: 8,
                  children: [
                    _pill(Icons.star, '$_score', _orange, iconColor: Bs.warning),
                    if (_list.isNotEmpty) _pill(Icons.checklist, '${_index + 1} / ${_list.length}', const Color(0xFF0284C7)),
                    if (_streak > 0) _pill(Icons.bolt, '$_streak 🔥', const Color(0xFF059669), bg: const Color(0xFFECFDF5), border: const Color(0xFFA7F3D0)),
                  ],
                ),
              ],
            ),
            const SizedBox(height: 18),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(18),
                border: const Border(left: BorderSide(color: _orange, width: 5)),
                boxShadow: const [BoxShadow(color: Color(0x0A000000), blurRadius: 15, offset: Offset(0, 4))],
              ),
              child: const Text.rich(
                TextSpan(
                  style: TextStyle(color: Color(0xFF9A3412), fontSize: 15.7, fontWeight: FontWeight.w700),
                  children: [
                    WidgetSpan(alignment: PlaceholderAlignment.middle, child: Padding(padding: EdgeInsets.only(right: 8), child: Icon(Icons.gpp_maybe, size: 18, color: Color(0xFF9A3412)))),
                    TextSpan(text: 'கீழே உள்ள சொல்லுக்கு '),
                    TextSpan(text: 'பிழையற்ற சரியான யாப்பிலக்கண அசை பிரிப்பைக்', style: TextStyle(fontWeight: FontWeight.w900)),
                    TextSpan(text: ' கண்டுபிடிக்கவும்!'),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 24),
            if (c != null) ...[
              Container(
                padding: const EdgeInsets.symmetric(vertical: 32, horizontal: 24),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(22),
                  border: Border.all(color: const Color(0xFFFFEDD5), width: 2.5),
                  boxShadow: const [BoxShadow(color: Color(0x1FEA580C), blurRadius: 25, offset: Offset(0, 8))],
                ),
                child: Column(
                  children: [
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 4),
                      decoration: BoxDecoration(color: const Color(0xFFFED7AA), borderRadius: BorderRadius.circular(14)),
                      child: const Text('🔍 சவால் சொல் (Target Word)', style: TextStyle(color: Color(0xFF9A3412), fontWeight: FontWeight.w800, fontSize: 13.6)),
                    ),
                    const SizedBox(height: 10),
                    Text(c.word, textAlign: TextAlign.center, style: const TextStyle(fontSize: 42, fontWeight: FontWeight.w900, color: Color(0xFF1C1917), letterSpacing: 1)),
                  ],
                ),
              ),
              const SizedBox(height: 24),
              for (var i = 0; i < c.options.length; i++) Padding(padding: const EdgeInsets.only(bottom: 12), child: _option(c, i)),
              if (c.answered) ...[
                const SizedBox(height: 12),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
                  decoration: BoxDecoration(
                    color: c.correct ? const Color(0xFFECFDF5) : const Color(0xFFFEF2F2),
                    borderRadius: BorderRadius.circular(20),
                    border: Border.all(color: c.correct ? const Color(0xFF6EE7B7) : const Color(0xFFFCA5A5), width: 2),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Icon(c.correct ? Icons.check_circle : Icons.report, color: c.correct ? const Color(0xFF065F46) : const Color(0xFF991B1B)),
                          const SizedBox(width: 6),
                          Expanded(
                            child: Text(
                              c.correct ? 'அற்புதம்! சரியான அசை பிரிப்பைக் கண்டுபிடித்துவிட்டீர்கள்!' : 'பிழையான விடை!',
                              style: TextStyle(fontSize: 18, fontWeight: FontWeight.w600, color: c.correct ? const Color(0xFF065F46) : const Color(0xFF991B1B)),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 8),
                      Text(c.explanation, style: TextStyle(fontSize: 15.7, height: 1.6, fontWeight: FontWeight.w600, color: c.correct ? const Color(0xFF065F46) : const Color(0xFF991B1B))),
                    ],
                  ),
                ),
                const SizedBox(height: 16),
                Center(
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 280),
                    child: GameButton(
                      label: 'அடுத்த வினா 🚀',
                      expand: true,
                      radius: 20,
                      fontSize: 18.4,
                      padding: const EdgeInsets.symmetric(horizontal: 32, vertical: 14),
                      gradient: const LinearGradient(colors: [_orange, _orangeDark]),
                      shadow: const [BoxShadow(color: Color(0x59EA580C), blurRadius: 25, offset: Offset(0, 10))],
                      onTap: _next,
                    ),
                  ),
                ),
              ],
            ],
          ],
        ),
      ),
    );
  }

  Widget _pill(IconData icon, String text, Color fg, {Color iconColor = Colors.transparent, Color bg = Colors.white, Color border = const Color(0xFFFED7AA)}) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
    decoration: BoxDecoration(
      color: bg,
      borderRadius: BorderRadius.circular(20),
      border: Border.all(color: border, width: 1.5),
      boxShadow: const [BoxShadow(color: Color(0x0F000000), blurRadius: 12, offset: Offset(0, 4))],
    ),
    child: Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icon, size: 16, color: iconColor == Colors.transparent ? fg : iconColor),
        const SizedBox(width: 6),
        Text(text, style: TextStyle(color: fg, fontWeight: FontWeight.w800, fontSize: 15)),
      ],
    ),
  );

  Widget _option(DetectiveChallenge c, int i) {
    final opt = c.options[i];
    final isSel = c.selected == i;
    final good = c.answered && opt.isCorrect;
    final bad = c.answered && isSel && !opt.isCorrect;
    var bg = Colors.white;
    var border = const Color(0xFFE7E5E4);
    var badgeBg = const Color(0xFFF5F5F4);
    var badgeFg = const Color(0xFF78716C);
    if (isSel) {
      border = badgeBg = _orange;
      badgeFg = Colors.white;
    }
    if (good) {
      bg = const Color(0xFFECFDF5);
      border = badgeBg = const Color(0xFF10B981);
      badgeFg = Colors.white;
    } else if (bad) {
      bg = const Color(0xFFFEF2F2);
      border = badgeBg = const Color(0xFFEF4444);
      badgeFg = Colors.white;
    }
    return Pressable(
      onTap: c.answered ? null : () => _select(i),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 200),
        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
        decoration: BoxDecoration(color: bg, borderRadius: BorderRadius.circular(20), border: Border.all(color: border, width: 2.5), boxShadow: const [BoxShadow(color: Color(0x0A000000), blurRadius: 14, offset: Offset(0, 4))]),
        child: Row(
          children: [
            Container(
              width: 36,
              height: 36,
              alignment: Alignment.center,
              decoration: BoxDecoration(color: badgeBg, borderRadius: BorderRadius.circular(12), border: Border.all(color: badgeBg == const Color(0xFFF5F5F4) ? const Color(0xFFE7E5E4) : badgeBg, width: 2)),
              child: Text('ABCD'[i.clamp(0, 3)], style: TextStyle(color: badgeFg, fontWeight: FontWeight.w900, fontSize: 17.6)),
            ),
            const SizedBox(width: 14),
            Expanded(child: Text(opt.label, style: const TextStyle(fontSize: 18.4, fontWeight: FontWeight.w800, color: Color(0xFF292524)))),
            if (good) const Icon(Icons.check_circle, color: Bs.success, size: 24),
            if (bad) const Icon(Icons.cancel, color: Bs.danger, size: 24),
          ],
        ),
      ),
    );
  }
}
