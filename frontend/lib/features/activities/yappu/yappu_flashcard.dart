import 'package:material_ui/material_ui.dart';

import '../../../core/tamil/tamil_nlp.dart';
import '../../../core/utils/json.dart';
import '../../../shared/ui/bs.dart';
import '../../../shared/ui/common.dart';
import '../activity_kit.dart';
import 'yappu_common.dart';

/// `app-yappu-flashcard`: a 30-second race naming each word's asai formula.
class YappuFlashcardActivity extends ActivityWidget {
  const YappuFlashcardActivity({super.key, required super.activity, required super.onAnswered});

  @override
  State<YappuFlashcardActivity> createState() => _YappuFlashcardActivityState();
}

class _YappuFlashcardActivityState extends State<YappuFlashcardActivity> with Countdown {
  bool _started = false;
  bool _ended = false;
  String _word = '';
  int _correct = 0;
  int _total = 0;
  String? _selected;
  bool _processing = false;

  List<String> _words = [];
  List<String> _queue = [];
  List<String> _options = [];
  String _formula = '';

  int get _syllables => asInt(widget.activity['syllableCount'], 1) == 0 ? 1 : asInt(widget.activity['syllableCount'], 1);

  @override
  void initState() {
    super.initState();
    _setup();
  }

  @override
  void didUpdateWidget(YappuFlashcardActivity old) {
    super.didUpdateWidget(old);
    if (!identical(old.activity, widget.activity)) _setup();
  }

  void _setup() {
    stopCountdown();
    _started = false;
    _ended = false;
    timeLeft = 30;
    _correct = 0;
    _total = 0;
    _selected = null;
    _processing = false;
    final raw = str(widget.activity['text']).split(',').map((w) => w.trim()).where((w) => w.isNotEmpty).toList();
    _words = raw.where((w) => TamilNlp.identifyAsai(w).length == _syllables).toList();
    if (_words.isEmpty) _words = raw;
    _options = asaiFormulas(_syllables);
    _queue = shuffled(_words);
  }

  void _start() {
    setState(() {
      _started = true;
      _ended = false;
      _correct = 0;
      _total = 0;
      _selected = null;
      _processing = false;
      _next();
    });
    startCountdown(30, _end);
  }

  void _next() {
    if (_queue.isEmpty) _queue = shuffled(_words);
    _word = _queue.isEmpty ? '' : _queue.removeLast();
    _selected = null;
    _processing = false;
    _formula = TamilNlp.identifyAsai(_word).map((a) => a.type).join(' + ');
  }

  void _select(String opt) {
    if (_processing || _ended || !_started) return;
    setState(() {
      _selected = opt;
      _processing = true;
      _total++;
      if (opt == _formula) _correct++;
    });
    later(800, () {
      if (_started && !_ended) setState(_next);
    });
  }

  void _end() {
    stopCountdown();
    _ended = true;
    widget.onAnswered({'isCorrect': _correct > 0, 'score': _correct, 'total': _total});
  }

  @override
  Widget build(BuildContext context) {
    final q = str(widget.activity['question'], '30 வினாடிகளில் சரியான அசை வாய்பாட்டைத் தேர்ந்தெடுக்கவும்:');
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(color: Bs.warningSubtle, borderRadius: BorderRadius.circular(10)),
                child: const Icon(Icons.bolt, color: Bs.warning, size: 26),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text('யாப்பு அட்டை (Yappu Flashcard)', style: TextStyle(fontWeight: FontWeight.w700, fontSize: 18, color: Bs.dark)),
                    Text(stripHtml(q), style: const TextStyle(color: Bs.secondary, fontSize: 13)),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 20),
          if (!_started && !_ended) _startScreen(),
          if (_started && !_ended) _game(),
          if (_ended) _result(),
        ],
      ),
    );
  }

  Widget _panel(List<Widget> children) => Container(
    padding: const EdgeInsets.symmetric(vertical: 40, horizontal: 16),
    decoration: BoxDecoration(color: Bs.light, borderRadius: BorderRadius.circular(16), border: Border.all(color: Bs.border)),
    child: Column(children: children),
  );

  Widget _startScreen() => _panel([
    const Floating(dy: 0, scale: 0.08, child: Icon(Icons.bolt, color: Bs.warning, size: 64)),
    const SizedBox(height: 20),
    const Text('யாப்பு அசை வேகப் போட்டி!', style: TextStyle(fontWeight: FontWeight.w700, fontSize: 20, color: Bs.dark)),
    const SizedBox(height: 8),
    const Text(
      '30 வினாடிகளில் காட்டப்படும் சொற்களுக்குரிய சரியான அசை வாய்பாட்டைத் தேர்ந்தெடுங்கள். நீங்கள் எத்தனை சொற்களுக்குச் சரியாகப் பதிலளிக்கிறீர்கள் என்று பார்ப்போம்!',
      textAlign: TextAlign.center,
      style: TextStyle(color: Bs.secondary),
    ),
    const SizedBox(height: 20),
    Badge2('அசை எண்ணிக்கை (Syllables): ${widget.activity['syllableCount'] ?? 1}', fontSize: 15),
    const SizedBox(height: 20),
    GameButton(label: 'தொடங்கு (Start Race)', icon: Icons.play_arrow, color: Bs.warning, fontSize: 18, padding: const EdgeInsets.symmetric(horizontal: 32, vertical: 16), shadow: shadowMd, onTap: _start),
  ]);

  Widget _game() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            const Icon(Icons.history, color: Bs.danger, size: 24),
            const SizedBox(width: 10),
            Expanded(child: Bar(value: timeLeft / 30, height: 12, color: Bs.danger)),
            const SizedBox(width: 10),
            Text('${timeLeft}s', style: const TextStyle(fontFamily: 'monospace', fontWeight: FontWeight.w700, color: Bs.danger, fontSize: 18)),
            const SizedBox(width: 16),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              decoration: BoxDecoration(color: Bs.dark, borderRadius: BorderRadius.circular(8)),
              child: Row(
                children: [
                  const Icon(Icons.emoji_events, color: Bs.warning, size: 16),
                  const SizedBox(width: 6),
                  Text('$_correct / $_total', style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w700)),
                ],
              ),
            ),
          ],
        ),
        const SizedBox(height: 20),
        Container(
          constraints: const BoxConstraints(minHeight: 120),
          padding: const EdgeInsets.symmetric(vertical: 24, horizontal: 16),
          alignment: Alignment.center,
          decoration: BoxDecoration(
            gradient: const LinearGradient(colors: [Color(0xFFEFF6FF), Color(0xFFF8FAFC)], begin: Alignment.topLeft, end: Alignment.bottomRight),
            border: Border.all(color: const Color(0xFFDBEAFE), width: 2),
            borderRadius: BorderRadius.circular(24),
            boxShadow: shadowSm,
          ),
          child: Text(_word, textAlign: TextAlign.center, style: const TextStyle(fontSize: 40, fontWeight: FontWeight.w700, color: Bs.primary)),
        ),
        const SizedBox(height: 20),
        const Text('சரியான வாய்பாட்டைத் தேர்ந்தெடுக்கவும்:', textAlign: TextAlign.center, style: TextStyle(color: Bs.secondary, fontWeight: FontWeight.w700, fontSize: 13)),
        const SizedBox(height: 12),
        for (final opt in _options) Padding(padding: const EdgeInsets.only(bottom: 12), child: _option(opt)),
      ],
    );
  }

  Widget _option(String opt) {
    var bg = Colors.white;
    var border = Bs.slate300;
    var fg = Bs.slate700;
    if (_selected == opt && opt == _formula) {
      bg = border = const Color(0xFF22C55E);
      fg = Colors.white;
    } else if (_selected == opt) {
      bg = border = const Color(0xFFEF4444);
      fg = Colors.white;
    } else if (_selected != null && opt == _formula) {
      bg = border = const Color(0xFF86EFAC);
      fg = const Color(0xFF14532D);
    }
    return Pressable(
      onTap: _processing ? null : () => _select(opt),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 200),
        padding: const EdgeInsets.symmetric(vertical: 16, horizontal: 20),
        decoration: BoxDecoration(color: bg, border: Border.all(color: border, width: 2), borderRadius: BorderRadius.circular(10)),
        child: Text(opt, textAlign: TextAlign.center, style: TextStyle(color: fg, fontWeight: FontWeight.w700, fontSize: 17)),
      ),
    );
  }

  Widget _result() {
    final (label, color, text) = _correct >= 10
        ? ('அதிவேக சாதனையாளர்! 🏆🌟', Bs.success, Colors.white)
        : _correct >= 5
        ? ('அருமையான முயற்சி! 👏⭐', Bs.primary, Colors.white)
        : ('மீண்டும் முயற்சி செய்க! 👍', Bs.warning, Bs.dark);
    return _panel([
      const PopIn(child: Icon(Icons.verified, color: Bs.success, size: 72)),
      const SizedBox(height: 20),
      const Text('சவால் முடிந்தது! (Race Completed)', textAlign: TextAlign.center, style: TextStyle(fontWeight: FontWeight.w700, fontSize: 20, color: Bs.dark)),
      const SizedBox(height: 8),
      const Text('நேரம் முடிந்துவிட்டது. உங்களது மதிப்பெண்:', style: TextStyle(color: Bs.secondary)),
      const SizedBox(height: 16),
      Text('$_correct', style: const TextStyle(fontSize: 72, fontWeight: FontWeight.w700, color: Bs.success, fontFamily: 'monospace', height: 1)),
      const SizedBox(height: 8),
      Text('சரியான பதில்கள் (மொத்தம் $_total கேள்விகளில்)', style: const TextStyle(color: Bs.muted)),
      const SizedBox(height: 20),
      Badge2(label, color: color, textColor: text, fontSize: 15),
      const SizedBox(height: 24),
      Wrap(
        alignment: WrapAlignment.center,
        spacing: 12,
        runSpacing: 12,
        children: [
          GameButton(label: 'மறுதொடக்கம் (Reset)', icon: Icons.restart_alt, color: Colors.white, textColor: Bs.secondary, border: Border.all(color: Bs.secondary), shadow: const [], onTap: () => setState(_setup)),
          GameButton(label: 'மீண்டும் விளையாடு (Play Again)', icon: Icons.play_arrow, color: Bs.warning, shadow: shadowMd, onTap: _start),
        ],
      ),
    ]);
  }
}
