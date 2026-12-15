import 'package:material_ui/material_ui.dart';

import '../../../core/utils/json.dart';
import '../../../shared/ui/bs.dart';
import '../activity_kit.dart';

/// `app-activity-sequencing`: reorder events with the up/down arrows.
class SequencingActivity extends ActivityWidget {
  const SequencingActivity({super.key, required super.activity, required super.onAnswered});

  @override
  State<SequencingActivity> createState() => _SequencingActivityState();
}

class _SequencingActivityState extends State<SequencingActivity> {
  List<(String, int)> _events = [];
  bool _submitted = false;
  bool _correct = false;

  List<String> get _source => asList(widget.activity['events']).map((e) => str(e)).toList();

  @override
  void initState() {
    super.initState();
    _init();
  }

  void _init() {
    final items = [for (final (i, e) in _source.indexed) (e, i)];
    var sh = shuffled(items);
    if (items.length > 1) {
      var attempts = 0;
      while (attempts < 100 && sh.indexed.every((x) => x.$2.$2 == x.$1)) {
        sh = shuffled(items);
        attempts++;
      }
    }
    _events = sh;
    _submitted = false;
    _correct = false;
  }

  void _swap(int a, int b) {
    if (_submitted || b < 0 || b >= _events.length) return;
    setState(() {
      final t = _events[a];
      _events[a] = _events[b];
      _events[b] = t;
    });
  }

  void _check() {
    if (_submitted) return;
    final ok = _events.indexed.every((x) => x.$2.$2 == x.$1);
    setState(() {
      _correct = ok;
      _submitted = true;
    });
    widget.onAnswered({'isCorrect': ok, 'orderedEvents': _events.map((e) => e.$1).toList()});
  }

  @override
  Widget build(BuildContext context) {
    final a = widget.activity;
    return GlassCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: [
          Align(alignment: Alignment.centerRight, child: ResetButton(onTap: _submitted && _correct ? null : () => setState(_init))),
          const SizedBox(height: 12),
          QuestionText(str(a['question'], 'Arrange the following events in the correct chronological order:'), size: 19, align: TextAlign.left),
          const SizedBox(height: 24),
          for (final (idx, e) in _events.indexed) _eventCard(idx, e),
          const SizedBox(height: 16),
          if (!_submitted)
            GameButton(
              label: 'Check Order',
              gradient: const LinearGradient(colors: [Color(0xFF6366F1), Color(0xFF4F46E5)]),
              padding: const EdgeInsets.symmetric(vertical: 16),
              expand: true,
              onTap: _check,
            ),
          if (_submitted && !_correct)
            FadeIn(
              child: Container(
                margin: const EdgeInsets.only(top: 16),
                padding: const EdgeInsets.all(24),
                decoration: BoxDecoration(color: Bs.success.withValues(alpha: 0.05), borderRadius: BorderRadius.circular(16)),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Row(children: [
                      Icon(Icons.check_circle, color: Bs.success, size: 16),
                      SizedBox(width: 8),
                      Text('Correct Sequence:', style: TextStyle(color: Bs.success, fontWeight: FontWeight.w800, fontSize: 14.4)),
                    ]),
                    const SizedBox(height: 12),
                    for (final e in _source)
                      Padding(
                        padding: const EdgeInsets.only(bottom: 8),
                        child: Text(e, style: const TextStyle(color: Bs.secondary, fontWeight: FontWeight.w600, fontSize: 14.8)),
                      ),
                  ],
                ),
              ),
            ),
          if (_submitted && str(a['explanation']).isNotEmpty) ExplanationBox(str(a['explanation'])),
        ],
      ),
    );
  }

  Widget _eventCard(int idx, (String, int) e) {
    final right = _submitted && e.$2 == idx;
    final wrong = _submitted && e.$2 != idx;
    final badgeColor = right ? const Color(0xFF10B981) : (wrong ? const Color(0xFFEF4444) : null);

    Widget arrow(IconData icon, VoidCallback? onTap) => SizedBox(
          width: 28,
          height: 28,
          child: Material(
            color: Bs.light,
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(6), side: const BorderSide(color: Bs.border)),
            child: InkWell(
              onTap: onTap,
              borderRadius: BorderRadius.circular(6),
              child: Icon(icon, size: 16, color: onTap == null ? Bs.border : Bs.secondary),
            ),
          ),
        );

    return AnimatedContainer(
      duration: const Duration(milliseconds: 250),
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: right ? const Color(0xFFF0FDF4) : (wrong ? const Color(0xFFFEF2F2) : Colors.white),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: right ? const Color(0xFFA7F3D0) : (wrong ? const Color(0xFFFCA5A5) : Bs.border)),
        boxShadow: shadowSm,
      ),
      child: Row(
        children: [
          Container(
            width: 35,
            height: 35,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: badgeColor ?? Bs.light,
              shape: BoxShape.circle,
              border: Border.all(color: badgeColor ?? Bs.border),
            ),
            child: Text('${idx + 1}', style: TextStyle(fontWeight: FontWeight.w800, color: badgeColor == null ? Bs.secondary : Colors.white)),
          ),
          const SizedBox(width: 16),
          Expanded(child: Text(e.$1, style: const TextStyle(fontWeight: FontWeight.w500, color: Bs.secondary, fontSize: 15.2))),
          if (!_submitted)
            Column(children: [
              arrow(Icons.keyboard_arrow_up, idx == 0 ? null : () => _swap(idx, idx - 1)),
              const SizedBox(height: 4),
              arrow(Icons.keyboard_arrow_down, idx == _events.length - 1 ? null : () => _swap(idx, idx + 1)),
            ])
          else
            Padding(
              padding: const EdgeInsets.only(left: 16),
              child: Icon(right ? Icons.check_circle : Icons.cancel, color: right ? Bs.success : Bs.danger),
            ),
        ],
      ),
    );
  }
}
