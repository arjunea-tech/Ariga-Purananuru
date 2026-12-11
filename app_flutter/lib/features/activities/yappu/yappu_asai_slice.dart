import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/audio/sfx.dart';
import '../../../core/tamil/tamil_nlp.dart';
import '../../../core/utils/json.dart';
import '../../../shared/ui/bs.dart';
import '../../../shared/ui/common.dart';
import '../../learning/data/learning_repository.dart';
import '../activity_kit.dart';

const _indigo = Color(0xFF4F46E5);
const _green = Color(0xFF10B981);
const _blue = Color(0xFF3B82F6);

class _Segment {
  _Segment(this.text, this.asai, this.rule);

  final String text;
  final String asai;
  final String rule;
}

String asaiRule(String syllable, String type) {
  final count = TamilNlp.splitTamilLetters(syllable).length;
  if (type == 'நேர்') {
    if (count == 1) return 'குறில் தனித்து அல்லது நெடில் தனித்து நின்றதால் நேரசை.';
    if (count == 2) return 'குறில் ஒற்றுடன் அல்லது நெடில் ஒற்றுடன் நின்றதால் நேரசை.';
    return 'குறில்/நெடில் ஒற்றுடன் நின்ற அசை அமைப்பு (நேரசை).';
  }
  if (count == 2) return 'இருக்குறில் தனித்து அல்லது குறில்-நெடில் இணைந்து நின்றதால் நிரையசை.';
  if (count >= 3) return 'இருக்குறில் ஒற்றுடன் அல்லது குறில்-நெடில் ஒற்றுடன் நின்றதால் நிரையசை.';
  return 'இருக்குறில் அல்லது குறில்-நெடில் சேர்ந்த அசை அமைப்பு (நிரையசை).';
}

/// Shows the asai rule popup (`.rule-modal-card`).
void showAsaiRule(BuildContext context, String segment, String type, String rule) {
  showDialog<void>(
    context: context,
    barrierColor: const Color(0x800F172A),
    builder: (ctx) => Dialog(
      backgroundColor: Colors.white,
      insetPadding: const EdgeInsets.symmetric(horizontal: 24),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
      clipBehavior: Clip.antiAlias,
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 420),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Container(
              padding: const EdgeInsets.all(16),
              color: type == 'நேர்' ? _green : _blue,
              child: Text('$segment ➔ $typeசை', textAlign: TextAlign.center, style: const TextStyle(color: Colors.white, fontSize: 21, fontWeight: FontWeight.w800)),
            ),
            Padding(padding: const EdgeInsets.all(16), child: Text(rule, style: const TextStyle(fontSize: 16, color: Bs.slate700, height: 1.5))),
            Padding(
              padding: const EdgeInsets.fromLTRB(8, 0, 8, 8),
              child: Align(
                alignment: Alignment.centerRight,
                child: FilledButton(
                  style: FilledButton.styleFrom(backgroundColor: Bs.secondary, visualDensity: VisualDensity.compact),
                  onPressed: () => Navigator.pop(ctx),
                  child: const Text('மூடுக (Close)'),
                ),
              ),
            ),
          ],
        ),
      ),
    ),
  );
}

/// `app-yappu-asai-slice`: place cuts between letters to split a word into asais.
class YappuAsaiSliceActivity extends ConsumerStatefulWidget {
  const YappuAsaiSliceActivity({super.key, required this.activity, required this.onAnswered});

  final Map<String, dynamic> activity;
  final OnAnswered onAnswered;

  @override
  ConsumerState<YappuAsaiSliceActivity> createState() => _YappuAsaiSliceActivityState();
}

class _YappuAsaiSliceActivityState extends ConsumerState<YappuAsaiSliceActivity> {
  List<String> _words = [];
  int _index = 0;
  String _word = '';
  List<String> _letters = [];
  List<bool> _cuts = [];
  List<_Segment> _segments = [];
  bool _evaluated = false;
  bool _correct = false;
  int _score = 0;
  int _total = 0;
  int _streak = 0;

  @override
  void initState() {
    super.initState();
    _init();
  }

  @override
  void didUpdateWidget(YappuAsaiSliceActivity old) {
    super.didUpdateWidget(old);
    if (!identical(old.activity, widget.activity)) _init();
  }

  void _init() {
    _score = _total = _streak = 0;
    final words = asList(widget.activity['words']).map((w) => str(w)).where((w) => w.isNotEmpty).toList();
    if (words.isNotEmpty) {
      _start(words);
    } else {
      ref.read(learningRepositoryProvider).practiceWords().then((w) {
        if (mounted) setState(() => _start(w));
      }, onError: (_) {
        if (mounted) setState(() => _words = []);
      });
    }
  }

  void _start(List<String> words) {
    var s = shuffled(words);
    if (s.length > 10) s = s.sublist(0, 10);
    _words = s;
    _index = 0;
    if (s.isNotEmpty) _load(0);
  }

  void _load(int i) {
    _word = i < _words.length ? _words[i] : 'அகரம்';
    _letters = TamilNlp.splitTamilLetters(_word);
    _cuts = List.filled(_letters.isEmpty ? 0 : _letters.length - 1, false);
    _segments = [];
    _evaluated = false;
    _correct = false;
  }

  void _evaluate() {
    if (_letters.isEmpty) return;
    final user = <String>[];
    var chunk = _letters[0];
    for (var i = 0; i < _cuts.length; i++) {
      if (_cuts[i]) {
        user.add(chunk);
        chunk = _letters[i + 1];
      } else {
        chunk += _letters[i + 1];
      }
    }
    user.add(chunk);
    final target = TamilNlp.identifyAsai(_word).map((g) => g.text).toList();
    final match = user.length == target.length && [for (var i = 0; i < user.length; i++) user[i] == target[i]].every((b) => b);
    setState(() {
      _segments = user.map((t) {
        final g = TamilNlp.identifyAsai(t);
        final type = g.isNotEmpty ? g.first.type : 'நேர்';
        return _Segment(t, type, asaiRule(t, type));
      }).toList();
      _evaluated = true;
      _correct = match;
      _total++;
      if (match) {
        _score += 10;
        _streak++;
      } else {
        _streak = 0;
      }
    });
    match ? Sfx.success() : Sfx.error();
    widget.onAnswered({'isCorrect': match, 'score': _score, 'total': _total});
  }

  void _next() {
    setState(() {
      if (_index + 1 < _words.length) {
        _index++;
        _load(_index);
      } else {
        _init();
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Container(
        constraints: const BoxConstraints(maxWidth: 650),
        padding: const EdgeInsets.all(20),
        decoration: BoxDecoration(
          gradient: const LinearGradient(colors: [Color(0xFFF0F4FF), Color(0xFFE8F0FE)], begin: Alignment.topLeft, end: Alignment.bottomRight),
          borderRadius: BorderRadius.circular(20),
          boxShadow: const [BoxShadow(color: Color(0x0F000000), blurRadius: 30, offset: Offset(0, 10))],
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Wrap(
              alignment: WrapAlignment.spaceBetween,
              crossAxisAlignment: WrapCrossAlignment.center,
              spacing: 8,
              runSpacing: 8,
              children: [
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                  decoration: BoxDecoration(color: _indigo, borderRadius: BorderRadius.circular(30)),
                  child: const Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(Icons.content_cut, color: Colors.white, size: 18),
                      SizedBox(width: 8),
                      Text('அசை வெட்டு (Asai Slicer)', style: TextStyle(color: Colors.white, fontWeight: FontWeight.w700, fontSize: 16)),
                    ],
                  ),
                ),
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    _pill(Icons.emoji_events, '$_score', const Color(0xFFD97706), Colors.white),
                    if (_streak > 0) ...[const SizedBox(width: 10), _pill(Icons.bolt, '$_streak Streak', const Color(0xFF059669), const Color(0xFFECFDF5))],
                  ],
                ),
              ],
            ),
            const SizedBox(height: 18),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 12),
              decoration: BoxDecoration(color: const Color(0xFFE0E7FF), borderRadius: BorderRadius.circular(12)),
              child: const Text.rich(
                TextSpan(
                  style: TextStyle(color: Color(0xFF3730A3), fontSize: 15),
                  children: [
                    WidgetSpan(alignment: PlaceholderAlignment.middle, child: Padding(padding: EdgeInsets.only(right: 4), child: Icon(Icons.info, size: 16, color: Color(0xFF3730A3)))),
                    TextSpan(text: 'எழுத்துக்களுக்கு இடையில் '),
                    TextSpan(text: 'கத்தரிக்கோல் / கோடு', style: TextStyle(fontWeight: FontWeight.w700)),
                    TextSpan(text: ' இட்டுச் சொல்லை அசைகளாகப் பிரிக்கவும்!'),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 24),
            Container(
              padding: const EdgeInsets.symmetric(vertical: 40, horizontal: 24),
              decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(16), boxShadow: const [BoxShadow(color: Color(0x144F46E5), blurRadius: 20, offset: Offset(0, 4))]),
              child: Wrap(
                alignment: WrapAlignment.center,
                crossAxisAlignment: WrapCrossAlignment.center,
                spacing: 6,
                runSpacing: 6,
                children: [
                  for (var i = 0; i < _letters.length; i++) ...[
                    _letterBubble(_letters[i]),
                    if (i < _letters.length - 1) _cutButton(i),
                  ],
                ],
              ),
            ),
            const SizedBox(height: 24),
            if (!_evaluated)
              GameButton(
                label: 'அசை பிரிப்பைச் சரிபார்',
                icon: Icons.check_circle,
                expand: true,
                radius: 14,
                fontSize: 17.6,
                padding: const EdgeInsets.all(14),
                gradient: const LinearGradient(colors: [_indigo, Color(0xFF3730A3)]),
                shadow: const [BoxShadow(color: Color(0x4D4F46E5), blurRadius: 16, offset: Offset(0, 6))],
                onTap: _letters.isEmpty ? null : _evaluate,
              )
            else
              ..._results(),
          ],
        ),
      ),
    );
  }

  Widget _pill(IconData icon, String text, Color fg, Color bg) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
    decoration: BoxDecoration(color: bg, borderRadius: BorderRadius.circular(20), boxShadow: const [BoxShadow(color: Color(0x0D000000), blurRadius: 8, offset: Offset(0, 2))]),
    child: Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icon, size: 16, color: fg),
        const SizedBox(width: 6),
        Text(text, style: TextStyle(color: fg, fontWeight: FontWeight.w700, fontSize: 15)),
      ],
    ),
  );

  Widget _letterBubble(String l) => Container(
    width: 56,
    height: 56,
    alignment: Alignment.center,
    decoration: BoxDecoration(
      color: Bs.slate50,
      border: Border.all(color: Bs.slate300, width: 2),
      borderRadius: BorderRadius.circular(14),
      boxShadow: const [BoxShadow(color: Color(0x0A000000), blurRadius: 6, offset: Offset(0, 4))],
    ),
    child: Text(l, style: const TextStyle(fontSize: 24, fontWeight: FontWeight.w800, color: Bs.slate800)),
  );

  Widget _cutButton(int i) {
    final on = _cuts[i];
    return Pressable(
      onTap: _evaluated ? null : () => setState(() => _cuts[i] = !_cuts[i]),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 200),
        width: 38,
        height: 38,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          color: on ? const Color(0xFFEF4444) : Bs.slate100,
          border: Border.all(color: on ? const Color(0xFFDC2626) : Bs.slate400, width: 2),
          boxShadow: on ? const [BoxShadow(color: Color(0x66EF4444), blurRadius: 12)] : null,
        ),
        child: on
            ? const Text('/', style: TextStyle(color: Colors.white, fontWeight: FontWeight.w900, fontSize: 22))
            : const Icon(Icons.content_cut, size: 16, color: Bs.slate500),
      ),
    );
  }

  List<Widget> _results() => [
    Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: _correct ? Bs.successSubtle : Bs.dangerSubtle,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: _correct ? const Color(0xFFA3CFBB) : const Color(0xFFF1AEB5)),
      ),
      child: Row(
        children: [
          Icon(_correct ? Icons.check_circle : Icons.warning_rounded, size: 26, color: _correct ? const Color(0xFF0A3622) : const Color(0xFF58151C)),
          const SizedBox(width: 16),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  _correct ? 'அற்புதம்! சரியான அசை பிரிப்பு!' : 'அசை பிரிப்பு தவறானது!',
                  style: TextStyle(fontSize: 18, fontWeight: FontWeight.w600, color: _correct ? const Color(0xFF0A3622) : const Color(0xFF58151C)),
                ),
                const SizedBox(height: 4),
                Text(
                  _correct ? 'யாப்பிலக்கண விதிப்படி சரியாகப் பிரித்துள்ளீர்கள்.' : 'சரியான அசை துண்டுகளைக் கீழே காண்க.',
                  style: TextStyle(fontSize: 14, color: _correct ? const Color(0xFF0A3622) : const Color(0xFF58151C)),
                ),
              ],
            ),
          ),
        ],
      ),
    ),
    const SizedBox(height: 16),
    Wrap(
      alignment: WrapAlignment.center,
      spacing: 14,
      runSpacing: 14,
      children: [
        for (final s in _segments)
          Container(
            constraints: const BoxConstraints(minWidth: 110),
            padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: _correct ? _green : const Color(0xFFF43F5E), width: 2),
              boxShadow: const [BoxShadow(color: Color(0x0D000000), blurRadius: 12, offset: Offset(0, 4))],
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(s.text, style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w800, color: Bs.slate900)),
                const SizedBox(height: 8),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 4),
                  decoration: BoxDecoration(color: s.asai == 'நேர்' ? _green : _blue, borderRadius: BorderRadius.circular(20)),
                  child: Text('${s.asai}சை', style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w800, fontSize: 14)),
                ),
                const SizedBox(height: 8),
                Pressable(
                  onTap: () => showAsaiRule(context, s.text, s.asai, s.rule),
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                    decoration: BoxDecoration(color: Bs.slate100, border: Border.all(color: Bs.slate300), borderRadius: BorderRadius.circular(12)),
                    child: const Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(Icons.help, size: 13, color: Bs.slate600),
                        SizedBox(width: 4),
                        Text('விதி', style: TextStyle(fontSize: 13, color: Bs.slate600)),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
      ],
    ),
    const SizedBox(height: 24),
    GameButton(
      label: 'அடுத்த சொல்',
      icon: Icons.arrow_circle_right,
      trailingIcon: true,
      expand: true,
      radius: 14,
      fontSize: 17.6,
      padding: const EdgeInsets.all(14),
      color: _green,
      shadow: const [BoxShadow(color: Color(0x4D10B981), blurRadius: 16, offset: Offset(0, 6))],
      onTap: _next,
    ),
  ];
}
