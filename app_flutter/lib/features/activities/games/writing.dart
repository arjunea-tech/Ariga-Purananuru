import 'package:material_ui/material_ui.dart';

import '../../../core/utils/json.dart';
import '../../../shared/ui/bs.dart';
import '../activity_kit.dart';

/// `app-activity-writing`: free composition with a word-count limit.
class WritingActivity extends ActivityWidget {
  const WritingActivity({super.key, required super.activity, required super.onAnswered});

  @override
  State<WritingActivity> createState() => _WritingActivityState();
}

class _WritingActivityState extends State<WritingActivity> {
  late final _controller = TextEditingController(text: str(widget.activity['starterText']));
  bool _submitted = false;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  int get _words => _controller.text.trim().isEmpty ? 0 : _controller.text.trim().split(RegExp(r'\s+')).length;
  int get _min => asInt(widget.activity['minWords'], 1);
  int get _max => asInt(widget.activity['maxWords'], 1000);
  bool get _valid => _words >= (_min == 0 ? 1 : _min) && _words <= (_max == 0 ? 1000 : _max);

  void _submit() {
    if (_submitted || !_valid) return;
    setState(() => _submitted = true);
    widget.onAnswered({'isCorrect': true, 'text': _controller.text, 'wordCount': _words});
  }

  @override
  Widget build(BuildContext context) {
    final a = widget.activity;
    final hints = stripHtml(str(a['text']));
    final model = str(a['modelAnswer']);

    return GlassCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: [
          Align(
            alignment: Alignment.centerRight,
            child: ResetButton(
              label: 'Restart',
              onTap: () => setState(() {
                _controller.text = str(a['starterText']);
                _submitted = false;
              }),
            ),
          ),
          const SizedBox(height: 12),
          QuestionText(str(a['question'], 'Write a short composition based on the prompt:'), size: 19, align: TextAlign.left),
          const SizedBox(height: 12),
          if (hints.isNotEmpty)
            Container(
              margin: const EdgeInsets.only(bottom: 24),
              padding: const EdgeInsets.all(24),
              decoration: BoxDecoration(color: Bs.light, borderRadius: BorderRadius.circular(16)),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Row(children: [
                    Icon(Icons.description, color: Bs.primary, size: 16),
                    SizedBox(width: 8),
                    Text('Writing Prompt / Hints:', style: TextStyle(color: Bs.primary, fontWeight: FontWeight.w800, fontSize: 13.6)),
                  ]),
                  const SizedBox(height: 8),
                  Text(hints, style: const TextStyle(color: Bs.secondary, fontWeight: FontWeight.w600, fontSize: 15.2, height: 1.6)),
                ],
              ),
            ),
          TextField(
            controller: _controller,
            enabled: !_submitted,
            minLines: 8,
            maxLines: 16,
            onChanged: (_) => setState(() {}),
            style: TextStyle(fontSize: 16.8, height: 1.6, color: _submitted ? Bs.slate500 : Bs.dark),
            decoration: InputDecoration(
              hintText: str(a['starterText']).isNotEmpty ? 'Continue the story...' : 'Type your answer here...',
              filled: true,
              fillColor: _submitted ? const Color(0xFFF8FAFC) : Colors.white,
              contentPadding: const EdgeInsets.all(24),
              border: OutlineInputBorder(borderRadius: BorderRadius.circular(16), borderSide: const BorderSide(color: Color(0xFFE2E8F0))),
              enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(16), borderSide: const BorderSide(color: Color(0xFFE2E8F0))),
              focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(16), borderSide: const BorderSide(color: Color(0xFF6366F1), width: 2)),
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(8, 8, 8, 24),
            child: DefaultTextStyle.merge(
              style: const TextStyle(color: Bs.secondary, fontSize: 13.6, fontWeight: FontWeight.w500),
              child: Row(
                children: [
                  Text.rich(TextSpan(children: [
                    const TextSpan(text: 'Words: '),
                    TextSpan(text: '$_words', style: const TextStyle(fontWeight: FontWeight.w800)),
                    if (asInt(a['minWords']) > 0) TextSpan(text: ' (min: ${a['minWords']} words)', style: const TextStyle(color: Bs.muted)),
                  ])),
                  const Spacer(),
                  Text.rich(TextSpan(children: [
                    const TextSpan(text: 'Characters: '),
                    TextSpan(text: '${_controller.text.length}', style: const TextStyle(fontWeight: FontWeight.w800)),
                  ])),
                ],
              ),
            ),
          ),
          if (!_submitted)
            GameButton(
              label: 'Submit Composition',
              gradient: const LinearGradient(colors: [Color(0xFF4F46E5), Color(0xFF6366F1)]),
              padding: const EdgeInsets.symmetric(vertical: 16),
              expand: true,
              onTap: _valid ? _submit : null,
            )
          else
            FadeIn(
              child: Container(
                padding: const EdgeInsets.all(24),
                margin: const EdgeInsets.only(bottom: 16),
                decoration: BoxDecoration(color: Bs.success.withValues(alpha: 0.05), borderRadius: BorderRadius.circular(16)),
                child: const Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Icon(Icons.check_circle, color: Bs.success),
                    SizedBox(width: 6),
                    Flexible(child: Text('Composition Submitted Successfully!', style: TextStyle(color: Bs.success, fontWeight: FontWeight.w800, fontSize: 18))),
                  ],
                ),
              ),
            ),
          if (_submitted && model.isNotEmpty)
            FadeIn(
              child: Container(
                margin: const EdgeInsets.only(top: 16),
                padding: const EdgeInsets.all(24),
                decoration: BoxDecoration(color: Bs.primary.withValues(alpha: 0.05), borderRadius: BorderRadius.circular(16)),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Row(children: [
                      Icon(Icons.bookmark, color: Bs.primary, size: 16),
                      SizedBox(width: 8),
                      Text('Reference / Model Answer:', style: TextStyle(color: Bs.primary, fontWeight: FontWeight.w800, fontSize: 14.4)),
                    ]),
                    const SizedBox(height: 8),
                    Text(model, style: const TextStyle(color: Bs.secondary, fontWeight: FontWeight.w600, fontSize: 15.2, height: 1.6)),
                  ],
                ),
              ),
            ),
          if (_submitted && str(a['explanation']).isNotEmpty) ExplanationBox(str(a['explanation'])),
        ],
      ),
    );
  }
}
