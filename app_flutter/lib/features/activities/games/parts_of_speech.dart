import 'package:material_ui/material_ui.dart';

import '../../../core/utils/json.dart';
import '../../../shared/ui/bs.dart';
import '../activity_kit.dart';

class _Chip {
  _Chip(this.index, this.text, this.correctTag);
  final int index;
  final String text;
  final String correctTag;
  String selected = '';
  bool get ok => selected.toLowerCase() == correctTag.toLowerCase();
}

const _tags = ['Noun', 'Pronoun', 'Verb', 'Be verb', 'Main verb', 'Gerund', 'Adjective', 'Adverb', 'Preposition', 'Conjunction', 'Interjection', 'Article'];

/// `app-activity-parts-of-speech`: tag the marked words of a sentence.
class PartsOfSpeechActivity extends ActivityWidget {
  const PartsOfSpeechActivity({super.key, required super.activity, required super.onAnswered});

  @override
  State<PartsOfSpeechActivity> createState() => _PartsOfSpeechActivityState();
}

class _PartsOfSpeechActivityState extends State<PartsOfSpeechActivity> {
  List<_Chip> _chips = [];
  int? _selected;
  bool _submitted = false;
  bool _correct = false;

  @override
  void initState() {
    super.initState();
    _init();
  }

  void _init() {
    final punct = RegExp(r'[.,/#!$%^&*;:{}=\-_`~()?]');
    final words = stripHtml(str(widget.activity['text'])).split(RegExp(r'\s+')).where((w) => w.isNotEmpty).toList();
    final parts = asMapList(widget.activity['parts']);
    _chips = [
      for (final (i, w) in words.indexed)
        _Chip(
          i,
          w,
          str(parts.where((p) => str(p['word']).toLowerCase().replaceAll(punct, '') == w.toLowerCase().replaceAll(punct, '')).firstOrNull?['tag']),
        ),
    ];
    _selected = null;
    _submitted = false;
    _correct = false;
  }

  void _check() {
    if (_submitted) return;
    final ok = _chips.every((c) => c.correctTag.isEmpty || c.ok);
    setState(() {
      _correct = ok;
      _submitted = true;
      _selected = null;
    });
    widget.onAnswered({
      'isCorrect': ok,
      'tags': [for (final c in _chips.where((c) => c.correctTag.isNotEmpty)) {'word': c.text, 'tag': c.selected}],
    });
  }

  @override
  Widget build(BuildContext context) {
    final a = widget.activity;
    final anyTagged = _chips.any((c) => c.selected.isNotEmpty);
    const indigo = Color(0xFF6366F1);

    return GlassCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: [
          Align(alignment: Alignment.centerRight, child: ResetButton(onTap: () => setState(_init))),
          const SizedBox(height: 12),
          QuestionText(str(a['question'], 'Identify the parts of speech for the highlighted words:'), size: 19, align: TextAlign.left),
          const SizedBox(height: 24),
          Container(
            padding: const EdgeInsets.all(24),
            decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(16), border: Border.all(color: Bs.border)),
            child: Wrap(
              spacing: 8,
              runSpacing: 12,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                for (final c in _chips)
                  if (c.correctTag.isEmpty)
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 4),
                      child: Text(c.text, style: const TextStyle(fontSize: 20, color: Bs.secondary)),
                    )
                  else
                    _chip(c, indigo),
              ],
            ),
          ),
          if (_selected != null)
            FadeIn(
              child: Container(
                margin: const EdgeInsets.only(top: 24),
                padding: const EdgeInsets.all(24),
                decoration: BoxDecoration(color: Bs.light, borderRadius: BorderRadius.circular(16), boxShadow: shadowSm),
                child: Column(
                  children: [
                    const Text('Select Part of Speech for:', style: TextStyle(color: Bs.secondary, fontWeight: FontWeight.w500, fontSize: 13.6)),
                    const SizedBox(height: 4),
                    Text('"${_chips[_selected!].text}"', style: const TextStyle(color: Bs.primary, fontWeight: FontWeight.w800, fontSize: 22)),
                    const SizedBox(height: 16),
                    Wrap(
                      alignment: WrapAlignment.center,
                      spacing: 8,
                      runSpacing: 8,
                      children: [
                        for (final t in _tags)
                          OutlinedButton(
                            onPressed: () => setState(() {
                              _chips[_selected!].selected = t;
                              _selected = null;
                            }),
                            style: OutlinedButton.styleFrom(
                              backgroundColor: Colors.white,
                              foregroundColor: Bs.primary,
                              side: const BorderSide(color: Bs.primary),
                              shape: const StadiumBorder(),
                              textStyle: const TextStyle(fontSize: 13.6, fontWeight: FontWeight.w600),
                            ),
                            child: Text(t),
                          ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          if (_submitted && !_correct)
            FadeIn(
              child: Container(
                margin: const EdgeInsets.only(top: 24),
                padding: const EdgeInsets.all(24),
                decoration: BoxDecoration(color: Bs.danger.withValues(alpha: 0.05), borderRadius: BorderRadius.circular(16)),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Row(children: [
                      Icon(Icons.cancel, color: Bs.danger, size: 16),
                      SizedBox(width: 8),
                      Text('Tag Corrections:', style: TextStyle(color: Bs.danger, fontWeight: FontWeight.w800, fontSize: 14.4)),
                    ]),
                    const SizedBox(height: 12),
                    for (final c in _chips.where((c) => c.correctTag.isNotEmpty && !c.ok))
                      Padding(
                        padding: const EdgeInsets.only(bottom: 8),
                        child: Text.rich(
                          TextSpan(children: [
                            TextSpan(text: '"${c.text}" ', style: const TextStyle(color: Bs.dark, fontWeight: FontWeight.w800)),
                            const TextSpan(text: 'should be tagged as '),
                            TextSpan(text: c.correctTag, style: const TextStyle(color: Bs.success, fontWeight: FontWeight.w800)),
                            TextSpan(text: c.selected.isNotEmpty ? ' (you selected ${c.selected})' : ' (left untagged)'),
                          ]),
                          style: const TextStyle(color: Bs.muted, fontWeight: FontWeight.w600, fontSize: 14.8),
                        ),
                      ),
                  ],
                ),
              ),
            ),
          const SizedBox(height: 24),
          if (!_submitted)
            GameButton(
              label: 'Submit Answer',
              gradient: const LinearGradient(colors: [Color(0xFF10B981), Color(0xFF059669)]),
              padding: const EdgeInsets.symmetric(vertical: 16),
              expand: true,
              onTap: anyTagged ? _check : null,
            ),
          if (_submitted && str(a['explanation']).isNotEmpty) ExplanationBox(str(a['explanation'])),
        ],
      ),
    );
  }

  Widget _chip(_Chip c, Color indigo) {
    final active = _selected == c.index;
    final ok = _submitted && c.ok;
    final bad = _submitted && !c.ok;
    return GestureDetector(
      onTap: _submitted ? null : () => setState(() => _selected = c.index),
      child: AnimatedScale(
        scale: active ? 1.05 : 1,
        duration: const Duration(milliseconds: 200),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
          decoration: BoxDecoration(
            color: ok ? const Color(0xFFF0FDF4) : (bad ? const Color(0xFFFEF2F2) : (active ? const Color(0xFFE0E7FF) : const Color(0xFFF8FAFC))),
            borderRadius: BorderRadius.circular(8),
            border: Border.all(color: ok ? const Color(0xFF10B981) : (bad ? const Color(0xFFEF4444) : (active ? indigo : const Color(0xFFCBD5E1)))),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(c.text, style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w800, color: Bs.dark)),
              if (c.selected.isNotEmpty)
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1),
                  decoration: BoxDecoration(color: indigo, borderRadius: BorderRadius.circular(999)),
                  child: Text(c.selected.toUpperCase(), style: const TextStyle(color: Colors.white, fontSize: 10.4, fontWeight: FontWeight.w800, letterSpacing: 0.4)),
                )
              else
                const Row(mainAxisSize: MainAxisSize.min, children: [
                  Icon(Icons.sell, color: Bs.primary, size: 12),
                  SizedBox(width: 4),
                  Text('Tag word', style: TextStyle(color: Bs.muted, fontSize: 12, fontWeight: FontWeight.w600)),
                ]),
            ],
          ),
        ),
      ),
    );
  }
}
