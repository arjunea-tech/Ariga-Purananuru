import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../../../core/utils/json.dart';
import '../../../shared/ui/bs.dart';
import '../../../shared/ui/common.dart';
import '../activity_kit.dart';

const kurilLetters = ['அ', 'இ', 'உ', 'எ', 'ஒ', 'க', 'கி', 'கு', 'கெ', 'கொ', 'ச', 'சி', 'சு', 'செ', 'சொ', 'த', 'தி', 'து', 'தெ', 'தொ', 'ப', 'பி', 'பு', 'பெ', 'பொ', 'ம', 'மி', 'மு', 'மெ', 'மொ', 'வ', 'வி', 'வு', 'வெ', 'வொ', 'ட', 'டி', 'டு', 'டெ', 'டொ', 'ந', 'நி', 'நு', 'நெ', 'நொ', 'ல', 'லி', 'லு', 'லெ', 'லொ', 'ர', 'ரி', 'ரு', 'ரெ', 'ரொ'];
const nedilLetters = ['ஆ', 'ஈ', 'ஊ', 'ஏ', 'ஐ', 'ஓ', 'ஔ', 'கா', 'கீ', 'கூ', 'கே', 'கை', 'கோ', 'கௌ', 'சா', 'சீ', 'சூ', 'சே', 'சை', 'சோ', 'சௌ', 'தா', 'தீ', 'தூ', 'தே', 'தை', 'தோ', 'தௌ', 'பா', 'பீ', 'பூ', 'பே', 'பை', 'போ', 'பௌ', 'மா', 'மீ', 'மூ', 'மே', 'மை', 'மோ', 'மௌ', 'டா', 'டீ', 'டூ', 'டே', 'டை', 'டோ', 'டௌ', 'நா', 'நீ', 'நூ', 'நே', 'நை', 'நோ', 'நௌ', 'லா', 'லீ', 'லூ', 'லே', 'லை', 'லோ', 'லௌ', 'ரா', 'ரீ', 'ரூ', 'ரே', 'ரை', 'ரோ', 'ரௌ'];
const meiLetters = ['க்', 'ங்', 'ச்', 'ஞ்', 'ட்', 'ண்', 'த்', 'ந்', 'ப்', 'ம்', 'ய்', 'ர்', 'ல்', 'வ்', 'ழ்', 'ள்', 'ற்', 'ன்'];
const ottruLetters = ['க்', 'ங்', 'ச்', 'ஞ்', 'ட்', 'ண்', 'த்', 'ந்', 'ப்', 'ம்', 'ய்', 'ர்', 'ல்', 'வ்', 'ழ்', 'ள்', 'ற்', 'ன்', 'ஃ'];

/// `app-activity-word-hunt`: select every letter of the asked category.
/// Without authored boxes the grid is generated from the question's category.
class WordHuntActivity extends ActivityWidget {
  const WordHuntActivity({super.key, required super.activity, required super.onAnswered});

  @override
  State<WordHuntActivity> createState() => _WordHuntActivityState();
}

class _WordHuntActivityState extends State<WordHuntActivity> {
  final _selected = <int>{};
  bool _submitted = false;
  List<(String, bool)> _boxes = [];

  int get _grid => math.max(1, asInt(widget.activity['gridSize'], 2));

  @override
  void initState() {
    super.initState();
    _reset();
  }

  void _reset() {
    _selected.clear();
    _submitted = false;
    final boxes = asMapList(widget.activity['boxes']);
    if (boxes.isNotEmpty && !boxes.every((b) => str(b['text']).trim().isEmpty)) {
      _boxes = [for (final b in boxes) (str(b['text']), b['isCorrect'] == true)];
    } else {
      _generate();
    }
  }

  void _generate() {
    final total = _grid * _grid;
    final q = str(widget.activity['question']);
    var target = 'குறில்';
    if (q.contains('நெடில்')) {
      target = 'நெடில்';
    } else if (q.contains('மெய்')) {
      target = 'மெய்';
    } else if (q.contains('ஒற்று')) {
      target = 'ஒற்று';
    }
    final (correctPool, wrongPool) = switch (target) {
      'நெடில்' => (nedilLetters, [...kurilLetters, ...meiLetters, ...ottruLetters]),
      'மெய்' => (meiLetters, [...kurilLetters, ...nedilLetters]),
      'ஒற்று' => (ottruLetters, [...kurilLetters, ...nedilLetters]),
      _ => (kurilLetters, [...nedilLetters, ...meiLetters, ...ottruLetters]),
    };
    final numCorrect = math.max(1, (total * 0.45).floor());
    final sc = shuffled(correctPool);
    final sw = shuffled(wrongPool);
    _boxes = shuffled([
      for (var i = 0; i < numCorrect; i++) (sc[i % sc.length], true),
      for (var i = 0; i < total - numCorrect; i++) (sw[i % sw.length], false),
    ]);
  }

  void _check() {
    if (_submitted) return;
    var ok = true;
    for (final (i, b) in _boxes.indexed) {
      if (b.$2 != _selected.contains(i)) ok = false;
    }
    setState(() => _submitted = true);
    widget.onAnswered({'isCorrect': ok});
  }

  @override
  Widget build(BuildContext context) {
    final a = widget.activity;
    final size = MediaQuery.sizeOf(context);
    final landscape = size.width > size.height && size.height <= 500;
    const blue = Color(0xFF3B82F6);

    final grid = ConstrainedBox(
      constraints: BoxConstraints(maxWidth: landscape ? 190 : 450),
      child: GridView.count(
        crossAxisCount: _grid,
        shrinkWrap: true,
        physics: const NeverScrollableScrollPhysics(),
        mainAxisSpacing: landscape ? 6 : 16,
        crossAxisSpacing: landscape ? 6 : 16,
        children: [
          for (final (i, b) in _boxes.indexed)
            () {
              final sel = _selected.contains(i);
              final correct = _submitted && b.$2;
              final wrong = _submitted && sel && !b.$2;
              final missed = _submitted && b.$2 && !sel;
              final border = missed
                  ? const Color(0xFFF59E0B)
                  : correct
                      ? const Color(0xFF10B981)
                      : wrong
                          ? const Color(0xFFEF4444)
                          : sel
                              ? blue
                              : const Color(0xFFE2E8F0);
              final bg = missed
                  ? const Color(0x14F59E0B)
                  : correct
                      ? const Color(0x1410B981)
                      : wrong
                          ? const Color(0x14EF4444)
                          : sel
                              ? const Color(0x0D3B82F6)
                              : Colors.white;
              final fg = missed
                  ? const Color(0xFF92400E)
                  : correct
                      ? const Color(0xFF065F46)
                      : wrong
                          ? const Color(0xFF991B1B)
                          : sel
                              ? blue
                              : const Color(0xFF1E293B);
              return Pressable(
                onTap: _submitted ? null : () => setState(() => sel ? _selected.remove(i) : _selected.add(i)),
                scale: 1.05,
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 200),
                  decoration: BoxDecoration(
                    color: bg,
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(color: border, width: 2),
                    boxShadow: sel && !_submitted ? const [BoxShadow(color: Color(0x263B82F6), spreadRadius: 4)] : null,
                  ),
                  child: Stack(
                    children: [
                      Center(
                        child: FittedBox(
                          child: Padding(
                            padding: const EdgeInsets.all(4),
                            child: Text(b.$1, style: TextStyle(fontSize: landscape ? 18 : 35, fontWeight: FontWeight.w800, color: fg)),
                          ),
                        ),
                      ),
                      if (_submitted && (b.$2 || sel))
                        Positioned(
                          top: 6,
                          right: 6,
                          child: Icon(b.$2 ? Icons.check_circle : Icons.cancel, color: b.$2 ? Bs.success : Bs.danger, size: landscape ? 14 : 20),
                        ),
                    ],
                  ),
                ),
              );
            }(),
        ],
      ),
    );

    final header = QuestionText(str(a['question']), size: landscape ? 17.6 : 24);
    final actions = Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        SizedBox(
          width: double.infinity,
          child: !_submitted
              ? GameButton(
                  label: 'Check Answer',
                  gradient: _selected.isEmpty ? null : const LinearGradient(colors: [Color(0xFF3B82F6), Color(0xFF2563EB)]),
                  color: const Color(0xFF93C5FD),
                  padding: EdgeInsets.symmetric(vertical: landscape ? 8 : 16, horizontal: 40),
                  onTap: _selected.isEmpty ? null : _check,
                  shadow: shadowMd,
                )
              : OutlinedButton(
                  onPressed: () => setState(_reset),
                  style: OutlinedButton.styleFrom(
                    foregroundColor: Bs.secondary,
                    side: const BorderSide(color: Bs.secondary),
                    shape: const StadiumBorder(),
                    padding: EdgeInsets.symmetric(vertical: landscape ? 8 : 16),
                  ),
                  child: const Text('Retry', style: TextStyle(fontSize: 18)),
                ),
        ),
        if (_submitted && str(a['explanation']).isNotEmpty) ExplanationBox(str(a['explanation'])),
      ],
    );

    return Center(
      child: ConstrainedBox(
        constraints: BoxConstraints(maxWidth: landscape ? double.infinity : 600),
        child: Padding(
          padding: const EdgeInsets.only(top: 8, bottom: 24),
          child: landscape
              ? Row(
                  children: [
                    Expanded(flex: 6, child: Column(mainAxisSize: MainAxisSize.min, children: [header, const SizedBox(height: 8), actions])),
                    const SizedBox(width: 16),
                    Expanded(flex: 5, child: Center(child: grid)),
                  ],
                )
              : Column(mainAxisSize: MainAxisSize.min, children: [header, const SizedBox(height: 24), grid, const SizedBox(height: 24), actions]),
        ),
      ),
    );
  }
}
