import 'dart:math' as math;

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/audio/sfx.dart';
import '../../../core/utils/json.dart';
import '../../../shared/ui/bs.dart';
import '../../../shared/ui/common.dart';
import '../../learning/data/learning_repository.dart';
import '../activity_kit.dart';
import 'yappu_common.dart';
import 'yappu_seer_build.dart';
import 'yappu_seer_data.dart';

class _Card {
  _Card(this.id, this.type, this.seer, this.matchId, {this.word = '', this.hint = ''});

  final String id;
  final String type;
  final Seer seer;
  final int matchId;
  final String word;
  final String hint;
}

/// `app-yappu-seer-match`: memory game pairing a word with its seer pattern.
class YappuSeerMatchActivity extends ConsumerStatefulWidget {
  const YappuSeerMatchActivity({super.key, required this.activity, required this.onAnswered});

  final Map<String, dynamic> activity;
  final OnAnswered onAnswered;

  @override
  ConsumerState<YappuSeerMatchActivity> createState() => _YappuSeerMatchActivityState();
}

class _YappuSeerMatchActivityState extends ConsumerState<YappuSeerMatchActivity> {
  final _rand = math.Random();
  Map<String, dynamic>? _bank;
  List<_Card> _cards = [];
  List<int> _flipped = [];
  final Set<int> _matched = {};
  List<int> _incorrect = [];
  int _moves = 0;
  bool _won = false;

  @override
  void initState() {
    super.initState();
    ref.read(yappuSeerWordsProvider.future).then((b) => b, onError: (_) => <String, dynamic>{}).then((b) {
      if (!mounted) return;
      setState(() {
        _bank = b;
        _setup();
      });
    });
  }

  @override
  void didUpdateWidget(YappuSeerMatchActivity old) {
    super.didUpdateWidget(old);
    if (!identical(old.activity, widget.activity) && _bank != null) _setup();
  }

  void _setup() {
    var pool = seerPool(widget.activity, seerLevel(widget.activity));
    if (pool.length > 10) pool = shuffled(pool).sublist(0, 10);
    final names = <_Card>[];
    for (final (i, s) in pool.indexed) {
      var words = seerWords(_bank ?? const {}, s.name);
      if (words.isEmpty) words = [(word: s.name, hint: s.mnemonic)];
      final w = words[_rand.nextInt(words.length)];
      names.add(_Card('n$i', 'name', s, i, word: w.word, hint: w.hint));
    }
    final patterns = [for (final (i, s) in pool.indexed) _Card('p$i', 'pattern', s, i)];
    _cards = shuffled([...names, ...patterns]);
    _flipped = [];
    _matched.clear();
    _incorrect = [];
    _moves = 0;
    _won = false;
  }

  void _flip(int idx) {
    final c = _cards[idx];
    if (_won || _matched.contains(c.matchId) || _flipped.contains(idx) || _flipped.length >= 2 || _incorrect.isNotEmpty) return;
    setState(() => _flipped = [..._flipped, idx]);
    if (_flipped.length != 2) return;
    _moves++;
    final a = _cards[_flipped[0]];
    final b = _cards[_flipped[1]];
    if (a.matchId == b.matchId && a.type != b.type) {
      setState(() => _matched.add(a.matchId));
      Sfx.success();
      if (_matched.length == _cards.length ~/ 2) {
        setState(() => _won = true);
        widget.onAnswered({'isCorrect': true, 'score': _matched.length, 'total': _moves});
      }
      Future.delayed(const Duration(milliseconds: 400), () {
        if (mounted) setState(() => _flipped = []);
      });
    } else {
      setState(() => _incorrect = [..._flipped]);
      Sfx.error();
      Future.delayed(const Duration(milliseconds: 800), () {
        if (mounted) {
          setState(() {
            _flipped = [];
            _incorrect = [];
          });
        }
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return SeerStage(
      colors: const [Color(0xFFF3E8FF), Color(0xFFFAF5FF)],
      maxWidth: 900,
      child: Column(
        children: [
          Wrap(
            alignment: WrapAlignment.center,
            spacing: 8,
            runSpacing: 8,
            children: [
              const Badge2('🧩 சீர்ப் புதிர் (Jigsaw Snap)', color: Color(0xFFF3E8FF), textColor: Color(0xFF7E22CE), fontSize: 13),
              Container(
                decoration: BoxDecoration(border: Border.all(color: Bs.border), borderRadius: BorderRadius.circular(999)),
                child: Badge2('🎯 Moves: $_moves', color: Bs.light, textColor: Bs.dark, fontSize: 13),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(32), border: Border.all(color: Bs.light, width: 2), boxShadow: shadowSm),
            child: Column(
              children: [
                const Text('அட்டை அட்டையாகத் தொட்டு சரியான சீர் ஜோடியைக் கண்டுபிடியுங்கள்! 🧩', textAlign: TextAlign.center, style: TextStyle(color: Bs.secondary, fontSize: 13, fontWeight: FontWeight.w700)),
                const SizedBox(height: 10),
                if (_won) _success(),
                LayoutBuilder(
                  builder: (context, box) {
                    final cols = box.maxWidth >= 720 ? 6 : (box.maxWidth >= 540 ? 4 : 3);
                    return Grid2(columns: cols, gap: 8, children: [for (var i = 0; i < _cards.length; i++) AspectRatio(aspectRatio: 1, child: _card(i))]);
                  },
                ),
              ],
            ),
          ),
          const SizedBox(height: 40),
        ],
      ),
    );
  }

  Widget _success() => PopIn(
    child: Container(
      width: double.infinity,
      margin: const EdgeInsets.only(bottom: 20),
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(color: Bs.successSubtle, borderRadius: BorderRadius.circular(16), border: Border.all(color: Bs.success.withValues(alpha: 0.25)), boxShadow: shadowSm),
      child: Column(
        children: [
          const Text('🎉 🏆', style: TextStyle(fontSize: 36)),
          const SizedBox(height: 8),
          const Text('அற்புதமான வெற்றி!', style: TextStyle(fontSize: 20, fontWeight: FontWeight.w800, color: Bs.success)),
          const SizedBox(height: 4),
          Text('$_moves நகர்வுகளில் அனைத்து ஜோடிகளையும் கண்டுபிடித்தீர்கள்!', textAlign: TextAlign.center, style: const TextStyle(fontSize: 13, color: Bs.muted)),
          const SizedBox(height: 14),
          GameButton(label: 'மீண்டும் விளையாடு', icon: Icons.refresh, color: Bs.success, padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 8), onTap: () => setState(_setup)),
        ],
      ),
    ),
  );

  Widget _card(int idx) {
    final c = _cards[idx];
    final matched = _matched.contains(c.matchId);
    final open = matched || _flipped.contains(idx);
    final wrong = _incorrect.contains(idx);

    BoxDecoration deco;
    if (wrong) {
      deco = BoxDecoration(gradient: const LinearGradient(colors: [Color(0xFFFEE2E2), Color(0xFFFCA5A5)]), border: Border.all(color: const Color(0xFFEF4444), width: 2), borderRadius: BorderRadius.circular(16));
    } else if (matched) {
      deco = BoxDecoration(
        gradient: const LinearGradient(colors: [Color(0xFFDCFCE7), Color(0xFFBBF7D0)]),
        border: Border.all(color: const Color(0xFF22C55E), width: 2),
        borderRadius: BorderRadius.circular(16),
        boxShadow: const [BoxShadow(color: Color(0x6622C55E), blurRadius: 16)],
      );
    } else if (open) {
      deco = BoxDecoration(color: Colors.white, border: Border.all(color: const Color(0xFFA855F7), width: 2), borderRadius: BorderRadius.circular(16), boxShadow: const [BoxShadow(color: Color(0x40A855F7), blurRadius: 16, offset: Offset(0, 4))]);
    } else {
      deco = BoxDecoration(color: const Color(0xFFFAF5FF), border: Border.all(color: const Color(0xFFDDD6FE), width: 2), borderRadius: BorderRadius.circular(16));
    }

    Widget face;
    if (!open) {
      face = const Opacity(opacity: 0.5, child: Text('❓', style: TextStyle(fontSize: 28, color: Color(0xFF7E22CE))));
    } else if (c.type == 'name') {
      face = Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Text(c.word, textAlign: TextAlign.center, style: const TextStyle(color: Color(0xFF581C87), fontWeight: FontWeight.w800, fontSize: 14, height: 1.1)),
          const SizedBox(height: 2),
          Text('(${c.hint})', textAlign: TextAlign.center, style: const TextStyle(fontSize: 10, fontWeight: FontWeight.w700, color: Bs.muted)),
        ],
      );
    } else {
      face = Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Text(c.seer.name, textAlign: TextAlign.center, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 11, color: Bs.dark)),
          const SizedBox(height: 4),
          Wrap(
            alignment: WrapAlignment.center,
            spacing: 3,
            runSpacing: 3,
            children: [
              for (final a in c.seer.pattern)
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 4),
                  decoration: BoxDecoration(color: a == neer ? const Color(0xFF4F46E5) : const Color(0xFF059669), borderRadius: BorderRadius.circular(999)),
                  child: Text(a, style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w700, fontSize: 10, height: 1)),
                ),
            ],
          ),
        ],
      );
    }

    final card = Pressable(
      onTap: matched ? null : () => _flip(idx),
      scale: 0.92,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 250),
        padding: const EdgeInsets.all(4),
        alignment: Alignment.center,
        decoration: deco,
        child: FittedBox(fit: BoxFit.scaleDown, child: SizedBox(width: 90, child: face)),
      ),
    );
    if (wrong) return Shake(trigger: _moves, distance: 5, child: card);
    if (matched) return PopIn(key: ValueKey('m${c.id}'), from: 1.15, duration: const Duration(milliseconds: 400), child: card);
    return card;
  }
}
