import 'package:material_ui/material_ui.dart';

import '../../../core/utils/json.dart';
import '../../../shared/ui/bs.dart';
import '../../../shared/ui/common.dart';
import '../activity_kit.dart';

class _Word {
  _Word(this.id, this.text);
  final int id;
  final String text;
  bool used = false;
}

/// `app-activity-word-arrange`: tap the shuffled words into sentence order.
class WordArrangeActivity extends ActivityWidget {
  const WordArrangeActivity({super.key, required super.activity, required super.onAnswered});

  @override
  State<WordArrangeActivity> createState() => _WordArrangeActivityState();
}

class _WordArrangeActivityState extends State<WordArrangeActivity> {
  List<String> _original = [];
  List<_Word> _pool = [];
  List<_Word> _arranged = [];
  bool _submitted = false;
  bool _correct = false;

  @override
  void initState() {
    super.initState();
    _init();
  }

  void _init() {
    final text = stripHtml(str(widget.activity['text']));
    final words = (text.contains('/') ? text.split('/') : text.split(RegExp(r'\s+'))).map((w) => w.trim()).where((w) => w.isNotEmpty).toList();
    _original = words;
    _pool = shuffled([for (final (i, w) in words.indexed) _Word(i, w)]);
    _arranged = [];
    _submitted = false;
    _correct = false;
  }

  void _check() {
    if (_submitted) return;
    final user = _arranged.map((w) => w.text).join(' ').toLowerCase();
    final correct = user == _original.join(' ').toLowerCase();
    setState(() {
      _correct = correct;
      _submitted = true;
    });
    widget.onAnswered({'isCorrect': correct, 'answer': user});
  }

  @override
  Widget build(BuildContext context) {
    final a = widget.activity;
    final question = stripHtml(str(a['question'], 'Arrange the words to form a correct sentence:'));
    final landscape = MediaQuery.orientationOf(context) == Orientation.landscape && MediaQuery.sizeOf(context).height <= 500;
    const blue = Color(0xFF3B82F6);

    Widget pill(_Word w, {required bool arranged}) {
      final disabled = arranged ? _submitted : (w.used || _submitted);
      return Pressable(
        onTap: disabled
            ? null
            : () => setState(() {
                  if (arranged) {
                    _arranged.remove(w);
                    w.used = false;
                  } else {
                    w.used = true;
                    _arranged.add(w);
                  }
                }),
        child: Opacity(
          opacity: !arranged && w.used ? 0.25 : 1,
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
            decoration: BoxDecoration(
              color: arranged ? blue.withValues(alpha: 0.06) : Colors.white,
              borderRadius: BorderRadius.circular(999),
              border: Border.all(color: arranged ? blue : const Color(0xFFCBD5E1)),
              boxShadow: !arranged && w.used ? null : shadowSm,
            ),
            child: Text(w.text, style: TextStyle(fontWeight: FontWeight.w600, fontSize: 16, color: arranged ? blue : const Color(0xFF334155))),
          ),
        ),
      );
    }

    return Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 800),
        child: Padding(
          padding: const EdgeInsets.only(top: 8, bottom: 24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Row(
                children: [
                  Expanded(child: QuestionText(question, size: landscape ? 17 : 22)),
                  OutlinedButton.icon(
                    onPressed: _submitted && _correct ? null : () => setState(_init),
                    style: OutlinedButton.styleFrom(
                      foregroundColor: Bs.secondary,
                      shape: const StadiumBorder(),
                      padding: const EdgeInsets.symmetric(horizontal: 12),
                      visualDensity: VisualDensity.compact,
                    ),
                    icon: const Icon(Icons.replay, size: 16),
                    label: const Text('Reset', style: TextStyle(fontWeight: FontWeight.w800)),
                  ),
                ],
              ),
              SizedBox(height: landscape ? 6 : 24),
              Shake(
                trigger: _submitted && !_correct ? true : null,
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 300),
                  constraints: BoxConstraints(minHeight: landscape ? 58 : 120),
                  width: double.infinity,
                  padding: const EdgeInsets.all(24),
                  decoration: BoxDecoration(
                    color: _submitted ? (_correct ? const Color(0x0A10B981) : const Color(0x0AEF4444)) : null,
                    border: Border(
                      bottom: BorderSide(
                        color: _submitted ? (_correct ? const Color(0xFF10B981) : const Color(0xFFEF4444)) : Colors.white.withValues(alpha: 0.4),
                        width: 4,
                      ),
                    ),
                  ),
                  child: _arranged.isEmpty
                      ? const Center(
                          child: Text(
                            'Tap words below to arrange them here...',
                            textAlign: TextAlign.center,
                            style: TextStyle(color: Colors.white, fontWeight: FontWeight.w800, fontSize: 20, shadows: [Shadow(color: Color(0x80000000), blurRadius: 4, offset: Offset(2, 2))]),
                          ),
                        )
                      : Wrap(
                          alignment: WrapAlignment.center,
                          spacing: 16,
                          runSpacing: 16,
                          children: [for (final w in _arranged) PopIn(key: ValueKey(w.id), from: 0.8, duration: const Duration(milliseconds: 200), child: pill(w, arranged: true))],
                        ),
                ),
              ),
              SizedBox(height: landscape ? 12 : 48),
              Wrap(alignment: WrapAlignment.center, spacing: 8, runSpacing: 8, children: [for (final w in _pool) pill(w, arranged: false)]),
              const SizedBox(height: 28),
              if (!_submitted)
                GameButton(
                  label: 'Check Answers',
                  icon: Icons.verified_user,
                  color: _arranged.isEmpty ? const Color(0xFFCBD5E1) : const Color(0xFF10B981),
                  textColor: _arranged.isEmpty ? const Color(0xFF94A3B8) : Colors.white,
                  padding: const EdgeInsets.symmetric(horizontal: 40, vertical: 16),
                  onTap: _arranged.isEmpty ? null : _check,
                ),
              if (_submitted) _result(),
              if (_submitted && str(a['explanation']).isNotEmpty) ExplanationBox(str(a['explanation']), title: 'Explanation / Grammatical Hint'),
            ],
          ),
        ),
      ),
    );
  }

  Widget _result() {
    final color = _correct ? Bs.success : Bs.danger;
    return FadeIn(
      child: Container(
        width: double.infinity,
        margin: const EdgeInsets.only(top: 16),
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: color.withValues(alpha: 0.1),
          borderRadius: BorderRadius.circular(8),
          border: Border(left: BorderSide(color: color, width: 4)),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(children: [
              Icon(_correct ? Icons.check_circle : Icons.cancel, color: color, size: 18),
              const SizedBox(width: 8),
              Text(_correct ? 'Excellent! Correct Arrangement!' : 'Incorrect Order', style: TextStyle(color: color, fontWeight: FontWeight.w800, fontSize: 15)),
            ]),
            const SizedBox(height: 6),
            if (_correct)
              Text('The words are in the perfect grammatical order.', style: TextStyle(color: color.withValues(alpha: 0.75), fontSize: 14))
            else
              Wrap(
                crossAxisAlignment: WrapCrossAlignment.center,
                spacing: 6,
                runSpacing: 4,
                children: [
                  const Text('Correct sentence is:', style: TextStyle(color: Bs.danger, fontSize: 14)),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                    decoration: BoxDecoration(
                      color: Bs.success.withValues(alpha: 0.1),
                      borderRadius: BorderRadius.circular(6),
                      border: Border.all(color: Bs.success.withValues(alpha: 0.25)),
                    ),
                    child: Text(_original.join(' '), style: const TextStyle(color: Bs.success, fontWeight: FontWeight.w800)),
                  ),
                ],
              ),
          ],
        ),
      ),
    );
  }
}
