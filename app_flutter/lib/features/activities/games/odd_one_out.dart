import 'package:material_ui/material_ui.dart';

import '../../../core/utils/json.dart';
import '../../../shared/ui/bs.dart';
import '../activity_kit.dart';

/// `app-activity-odd-one-out`: a 2-column grid of cards; pick the odd one.
class OddOneOutActivity extends ActivityWidget {
  const OddOneOutActivity({super.key, required super.activity, required super.onAnswered});

  @override
  State<OddOneOutActivity> createState() => _OddOneOutActivityState();
}

class _OddOneOutActivityState extends State<OddOneOutActivity> {
  Object? _selected;
  bool _submitted = false;

  void _select(Map<String, dynamic> o) {
    if (_submitted) return;
    setState(() {
      _selected = o['id'];
      _submitted = true;
    });
    widget.onAnswered({'selectedOptionId': o['id'], 'isCorrect': o['isCorrect'] == true});
  }

  @override
  Widget build(BuildContext context) {
    final a = widget.activity;
    final options = asMapList(a['options']);
    final small = MediaQuery.sizeOf(context).width <= 480;

    return Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 600),
        child: Padding(
          padding: const EdgeInsets.only(top: 8, bottom: 24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (str(a['audioUrl']).isNotEmpty) Padding(padding: const EdgeInsets.only(bottom: 12), child: AudioButton(url: str(a['audioUrl']))),
              QuestionText(str(a['question']), size: small ? 20 : 24),
              SizedBox(height: small ? 12 : 24),
              GridView.count(
                crossAxisCount: 2,
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                mainAxisSpacing: small ? 12 : 20,
                crossAxisSpacing: small ? 12 : 20,
                childAspectRatio: small ? 1.6 : 1.5,
                children: [for (final (i, o) in options.indexed) _card(i, o, small)],
              ),
              if (_submitted && str(a['explanation']).isNotEmpty) ExplanationBox(str(a['explanation'])),
            ],
          ),
        ),
      ),
    );
  }

  Widget _card(int idx, Map<String, dynamic> o, bool small) {
    const indigo = Color(0xFF6366F1);
    final isCorrect = o['isCorrect'] == true;
    final selected = _selected == o['id'];
    final correct = _submitted && isCorrect;
    final wrong = _submitted && selected && !isCorrect;
    final accent = correct ? const Color(0xFF10B981) : (wrong ? const Color(0xFFEF4444) : (selected ? indigo : null));

    return Shake(
      trigger: wrong ? true : null,
      child: Hop(
        trigger: correct && selected ? true : null,
        child: GestureDetector(
          onTap: _submitted ? null : () => _select(o),
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 250),
            decoration: BoxDecoration(
              color: correct
                  ? const Color(0x1410B981)
                  : wrong
                      ? const Color(0x14EF4444)
                      : selected
                          ? const Color(0x0D6366F1)
                          : Colors.white.withValues(alpha: 0.8),
              borderRadius: BorderRadius.circular(small ? 12 : 16),
              border: Border.all(color: accent ?? const Color(0xFFE2E8F0), width: 2),
              boxShadow: accent != null && (correct || wrong) ? [softShadow(accent.withValues(alpha: 0.2), blur: 15, y: 10)] : shadowSm,
            ),
            child: Stack(
              children: [
                Positioned(
                  top: 8,
                  left: 8,
                  child: Container(
                    padding: EdgeInsets.symmetric(horizontal: small ? 6 : 8, vertical: small ? 2 : 4),
                    decoration: BoxDecoration(
                      color: accent ?? Bs.light,
                      borderRadius: BorderRadius.circular(999),
                      border: Border.all(color: accent ?? const Color(0xFFE2E8F0)),
                    ),
                    child: Text(String.fromCharCode(65 + idx),
                        style: TextStyle(fontSize: small ? 10.4 : 12, fontWeight: FontWeight.w800, color: accent == null ? Bs.secondary : Colors.white)),
                  ),
                ),
                if (_submitted && (isCorrect || selected))
                  Positioned(
                    top: 8,
                    right: 8,
                    child: Icon(isCorrect ? Icons.check_circle : Icons.cancel, color: isCorrect ? Bs.success : Bs.danger, size: 20),
                  ),
                Center(
                  child: Padding(
                    padding: const EdgeInsets.all(8),
                    child: Text(
                      str(o['text']),
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontSize: small ? 20 : 24,
                        letterSpacing: 1.2,
                        fontWeight: FontWeight.w800,
                        color: correct ? const Color(0xFF065F46) : (wrong ? const Color(0xFF991B1B) : Bs.dark),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
