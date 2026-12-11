import 'package:material_ui/material_ui.dart';

import '../../../core/utils/json.dart';
import '../../../shared/ui/bs.dart';
import '../activity_kit.dart';

/// `app-activity-mcq`.
class McqActivity extends ActivityWidget {
  const McqActivity({
    super.key,
    required super.activity,
    required super.onAnswered,
    this.showFeedback = true,
    this.selectedOptionId,
  });

  /// Whether to mark the answer right or wrong; without it the answer can be changed.
  final bool showFeedback;
  final Object? selectedOptionId;

  @override
  State<McqActivity> createState() => _McqActivityState();
}

class _McqActivityState extends State<McqActivity> {
  late Object? _selected = widget.selectedOptionId;
  bool _submitted = false;

  void _select(Map<String, dynamic> option) {
    if (_submitted) return;
    setState(() {
      _selected = option['id'];
      _submitted = widget.showFeedback;
    });
    widget.onAnswered({'selectedOptionId': option['id'], 'isCorrect': option['isCorrect'] == true});
  }

  @override
  Widget build(BuildContext context) {
    final a = widget.activity;
    final options = asMapList(a['options']);
    final landscape = MediaQuery.orientationOf(context) == Orientation.landscape && MediaQuery.sizeOf(context).height <= 500;
    final small = MediaQuery.sizeOf(context).width <= 576;

    final rows = [
      for (final (idx, o) in options.indexed) _OptionRow(
        letter: String.fromCharCode(65 + idx),
        text: str(o['text']),
        selected: _selected == o['id'],
        correct: _submitted && o['isCorrect'] == true,
        incorrect: _submitted && _selected == o['id'] && o['isCorrect'] != true,
        submitted: _submitted,
        compact: small || landscape,
        onTap: () => _select(o),
      ),
    ];

    return Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 600),
        child: Padding(
          padding: EdgeInsets.only(top: 8, bottom: small ? 8 : 24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (str(a['audioUrl']).isNotEmpty) Padding(padding: const EdgeInsets.only(bottom: 12), child: AudioButton(url: str(a['audioUrl']))),
              QuestionText(str(a['question']), size: landscape ? 17 : (small ? 18.5 : 24)),
              SizedBox(height: small ? 8 : 24),
              if (landscape)
                GridView.count(
                  crossAxisCount: 2,
                  shrinkWrap: true,
                  physics: const NeverScrollableScrollPhysics(),
                  mainAxisSpacing: 8,
                  crossAxisSpacing: 8,
                  childAspectRatio: 5,
                  children: rows,
                )
              else
                for (final r in rows) Padding(padding: EdgeInsets.only(bottom: small ? 8 : 16), child: r),
              if (_submitted && str(a['explanation']).isNotEmpty) ExplanationBox(str(a['explanation'])),
            ],
          ),
        ),
      ),
    );
  }
}

class _OptionRow extends StatelessWidget {
  const _OptionRow({
    required this.letter,
    required this.text,
    required this.selected,
    required this.correct,
    required this.incorrect,
    required this.submitted,
    required this.compact,
    required this.onTap,
  });

  final String letter;
  final String text;
  final bool selected;
  final bool correct;
  final bool incorrect;
  final bool submitted;
  final bool compact;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    const blue = Color(0xFF3B82F6);
    const green = Color(0xFF10B981);
    const red = Color(0xFFEF4444);
    final borderColor = correct ? green : (incorrect ? red : (selected ? blue : const Color(0xFFE2E8F0)));
    final bg = correct
        ? green.withValues(alpha: 0.06)
        : incorrect
            ? red.withValues(alpha: 0.06)
            : selected
                ? blue.withValues(alpha: 0.04)
                : Colors.white.withValues(alpha: 0.75);
    final bubbleBg = correct ? green : (incorrect ? red : (selected ? blue : Bs.light));
    final bubbleFg = (correct || incorrect || selected) ? Colors.white : Bs.secondary;
    final bubble = compact ? 29.0 : 35.0;

    return Shake(
      trigger: incorrect ? true : null,
      child: Hop(
        trigger: correct && selected ? true : null,
        child: Material(
          color: Colors.transparent,
          child: InkWell(
            onTap: submitted ? null : onTap,
            borderRadius: BorderRadius.circular(compact ? 12 : 16),
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 200),
              padding: EdgeInsets.symmetric(horizontal: compact ? 13 : 16, vertical: compact ? 10 : 16),
              decoration: BoxDecoration(
                color: bg,
                borderRadius: BorderRadius.circular(compact ? 12 : 16),
                border: Border.all(color: borderColor),
                boxShadow: selected ? [BoxShadow(color: blue.withValues(alpha: 0.08), blurRadius: 12, offset: const Offset(0, 4))] : null,
              ),
              child: Row(
                children: [
                  AnimatedContainer(
                    duration: const Duration(milliseconds: 200),
                    width: bubble,
                    height: bubble,
                    alignment: Alignment.center,
                    decoration: BoxDecoration(color: bubbleBg, shape: BoxShape.circle),
                    child: Text(letter, style: TextStyle(fontWeight: FontWeight.w800, color: bubbleFg, fontSize: compact ? 13.5 : 16)),
                  ),
                  SizedBox(width: compact ? 12 : 24),
                  Expanded(
                    child: Text(text, style: TextStyle(fontWeight: FontWeight.w500, color: Bs.secondary, fontSize: compact ? 14.5 : 16)),
                  ),
                  if (submitted && (correct || incorrect))
                    Padding(
                      padding: const EdgeInsets.only(left: 12),
                      child: Icon(correct ? Icons.check_circle : Icons.cancel, color: correct ? Bs.success : Bs.danger, size: 20),
                    ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
