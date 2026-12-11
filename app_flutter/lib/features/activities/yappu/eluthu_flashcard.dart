import 'package:material_ui/material_ui.dart';

import '../../../core/utils/json.dart';
import '../../../shared/ui/bs.dart';
import '../../../shared/ui/common.dart';
import '../activity_kit.dart';
import 'yappu_common.dart';

const _vowels = {'அ', 'ஆ', 'இ', 'ஈ', 'உ', 'ஊ', 'எ', 'ஏ', 'ஐ', 'ஒ', 'ஓ', 'ஔ'};
const _vallina = {'க்', 'ச்', 'ட்', 'த்', 'ப்', 'ற்'};
const _mellina = {'ங்', 'ஞ்', 'ண்', 'ந்', 'ம்', 'ன்'};
const _idaiyina = {'ய்', 'ர்', 'ல்', 'வ்', 'ழ்', 'ள்'};
const _options = ['உயிர் எழுத்து', 'வல்லின மெய்', 'மெல்லின மெய்', 'இடையின மெய்'];
const _allLetters = [
  'அ', 'ஆ', 'இ', 'ஈ', 'உ', 'ஊ', 'எ', 'ஏ', 'ஐ', 'ஒ', 'ஓ', 'ஔ',
  'க்', 'ங்', 'ச்', 'ஞ்', 'ட்', 'ண்', 'த்', 'ந்', 'ப்', 'ம்',
  'ய்', 'ர்', 'ல்', 'வ்', 'ழ்', 'ள்', 'ற்', 'ன்',
];

String _category(String letter) {
  final l = letter.trim();
  if (_vowels.contains(l)) return 'உயிர் எழுத்து';
  if (_vallina.contains(l)) return 'வல்லின மெய்';
  if (_mellina.contains(l)) return 'மெல்லின மெய்';
  if (_idaiyina.contains(l)) return 'இடையின மெய்';
  return 'உயிர் எழுத்து';
}

String _icon(String opt) => switch (opt) {
  'உயிர் எழுத்து' => '🌟',
  'வல்லின மெய்' => '💪',
  'மெல்லின மெய்' => '🌸',
  _ => '🌿',
};

const _purple = Color(0xFF6D28D9);

/// `app-eluthu-flashcard`: classify Tamil letters for 30 seconds.
class EluthuFlashcardActivity extends ActivityWidget {
  const EluthuFlashcardActivity({super.key, required super.activity, required super.onAnswered});

  @override
  State<EluthuFlashcardActivity> createState() => _EluthuFlashcardActivityState();
}

class _EluthuFlashcardActivityState extends State<EluthuFlashcardActivity> with Countdown {
  bool _started = false;
  bool _ended = false;
  String _letter = '';
  String _correctCategory = '';
  int _score = 0;
  int _total = 0;
  int _streak = 0;
  String? _selected;
  bool _processing = false;
  bool? _lastCorrect;
  List<String> _letters = [];
  List<String> _queue = [];

  @override
  void initState() {
    super.initState();
    _setup();
  }

  @override
  void didUpdateWidget(EluthuFlashcardActivity old) {
    super.didUpdateWidget(old);
    if (!identical(old.activity, widget.activity)) _setup();
  }

  void _setup() {
    stopCountdown();
    _started = _ended = false;
    timeLeft = 30;
    _score = _total = _streak = 0;
    _selected = null;
    _processing = false;
    _lastCorrect = null;
    _letters = str(widget.activity['text']).split(',').map((l) => l.trim()).where((l) => l.isNotEmpty).toList();
    if (_letters.isEmpty) _letters = [..._allLetters];
    _queue = shuffled(_letters);
  }

  void _start() {
    setState(() {
      _started = true;
      _ended = false;
      _score = _total = _streak = 0;
      _next();
    });
    startCountdown(30, _end);
  }

  void _next() {
    if (_queue.isEmpty) _queue = shuffled(_letters);
    _letter = _queue.isEmpty ? 'அ' : _queue.removeLast();
    _correctCategory = _category(_letter);
    _selected = null;
    _processing = false;
    _lastCorrect = null;
  }

  void _select(String opt) {
    if (_processing || _ended || !_started) return;
    final ok = opt == _correctCategory;
    setState(() {
      _selected = opt;
      _processing = true;
      _total++;
      _lastCorrect = ok;
      if (ok) {
        _score += 10;
        _streak++;
      } else {
        _streak = 0;
      }
    });
    widget.onAnswered({'isCorrect': ok, 'score': _score, 'total': _total});
    later(700, () {
      if (_started && !_ended) setState(_next);
    });
  }

  void _end() {
    stopCountdown();
    _ended = true;
    widget.onAnswered({'isCorrect': _score > 0, 'score': _score, 'total': _total});
  }

  @override
  Widget build(BuildContext context) {
    return Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 480),
        child: Padding(
          padding: const EdgeInsets.all(4),
          child: _ended ? _endScreen() : (_started ? _game() : _startScreen()),
        ),
      ),
    );
  }

  Widget _startScreen() {
    const li = TextStyle(color: Color(0xFF374151), fontSize: 14, height: 1.5);
    Widget rule(String text, [String? bold]) => Padding(
      padding: const EdgeInsets.only(bottom: 2),
      child: Text.rich(
        TextSpan(style: li, children: [
          const TextSpan(text: '•  '),
          if (bold != null) TextSpan(text: bold, style: const TextStyle(fontWeight: FontWeight.w700)),
          TextSpan(text: text),
        ]),
      ),
    );
    return Column(
      children: [
        const SizedBox(height: 12),
        const Floating(dy: 12, child: Text('📖', style: TextStyle(fontSize: 56))),
        const SizedBox(height: 20),
        const Text('எழுத்து மின்னட்டை சவால்', style: TextStyle(fontSize: 24, fontWeight: FontWeight.w800, color: Bs.slate800)),
        const SizedBox(height: 12),
        const Text('தமிழ் எழுத்துகளை வகைப்படுத்துங்கள்!\n30 வினாடியில் அதிக மதிப்பெண் பெறுங்கள்.', textAlign: TextAlign.center, style: TextStyle(color: Bs.slate500, fontSize: 15, height: 1.5)),
        const SizedBox(height: 20),
        Container(
          width: double.infinity,
          padding: const EdgeInsets.fromLTRB(20, 16, 20, 16),
          decoration: BoxDecoration(
            color: const Color(0xFFF0FDF4),
            borderRadius: BorderRadius.circular(12),
            border: const Border(left: BorderSide(color: Color(0xFF22C55E), width: 4)),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text('🎯 விளையாட்டு விதிகள்:', style: TextStyle(color: Color(0xFF15803D), fontWeight: FontWeight.w700)),
              const SizedBox(height: 8),
              rule('திரையில் ஒரு தமிழ் எழுத்து தோன்றும்'),
              rule('அது எந்த வகை எழுத்து என்று தேர்வு செய்யுங்கள்'),
              rule(': அ, ஆ, இ, ஈ, உ, ஊ, எ, ஏ, ஐ, ஒ, ஓ, ஔ', 'உயிர்'),
              rule(': க், ச், ட், த், ப், ற்', 'வல்லினம்'),
              rule(': ங், ஞ், ண், ந், ம், ன்', 'மெல்லினம்'),
              rule(': ய், ர், ல், வ், ழ், ள்', 'இடையினம்'),
            ],
          ),
        ),
        const SizedBox(height: 24),
        GameButton(
          label: 'விளையாட்டு தொடங்கு!',
          icon: Icons.play_arrow,
          gradient: const LinearGradient(colors: [Color(0xFF8B5CF6), _purple], begin: Alignment.topLeft, end: Alignment.bottomRight),
          fontSize: 18,
          padding: const EdgeInsets.symmetric(horizontal: 40, vertical: 12),
          shadow: const [BoxShadow(color: Color(0x596D28D9), blurRadius: 20, offset: Offset(0, 6))],
          onTap: _start,
        ),
      ],
    );
  }

  Widget _game() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
          decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(16), boxShadow: const [BoxShadow(color: Color(0x12000000), blurRadius: 12, offset: Offset(0, 2))]),
          child: Row(
            children: [
              _pill(Icons.star, '$_score', const Color(0xFFF59E0B), const Color(0xFFFEF9C3)),
              if (_streak >= 2) ...[const SizedBox(width: 12), _pill(null, '🔥 $_streak', const Color(0xFFF97316), const Color(0xFFFFEDD5))],
              const SizedBox(width: 12),
              Expanded(
                child: Bar(
                  value: timeLeft / 30,
                  gradient: const LinearGradient(colors: [Color(0xFF10B981), Color(0xFFF59E0B), Color(0xFFEF4444)]),
                ),
              ),
              const SizedBox(width: 8),
              SizedBox(
                width: 34,
                child: Text(
                  '${timeLeft}s',
                  textAlign: TextAlign.right,
                  style: TextStyle(fontWeight: FontWeight.w800, fontSize: 15, color: timeLeft <= 8 ? const Color(0xFFEF4444) : Bs.dark),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 16),
        Container(
          padding: const EdgeInsets.symmetric(vertical: 24, horizontal: 16),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(24),
            boxShadow: const [BoxShadow(color: Color(0x268B5CF6), blurRadius: 32, offset: Offset(0, 8))],
          ),
          child: Stack(
            clipBehavior: Clip.none,
            children: [
              Column(
                children: [
                  const Text('இந்த எழுத்து எந்த வகை?', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600, letterSpacing: 1.2, color: Bs.slate400)),
                  const SizedBox(height: 8),
                  Text(
                    _letter,
                    style: const TextStyle(
                      fontSize: 80,
                      fontWeight: FontWeight.w800,
                      color: _purple,
                      height: 1,
                      shadows: [Shadow(color: Color(0x336D28D9), blurRadius: 12, offset: Offset(0, 4))],
                    ),
                  ),
                  const SizedBox(height: 8),
                  if (_lastCorrect == true)
                    Text('சரி! $_correctCategory', style: const TextStyle(fontSize: 13, color: Color(0xFF16A34A), fontWeight: FontWeight.w700))
                  else if (_lastCorrect == false)
                    Text('சரியான விடை: $_correctCategory', style: const TextStyle(fontSize: 13, color: Color(0xFFDC2626), fontWeight: FontWeight.w700))
                  else
                    const Text('தேர்வு செய்யுங்கள்...', style: TextStyle(fontSize: 13, color: Bs.slate500, fontWeight: FontWeight.w600)),
                ],
              ),
              if (_lastCorrect != null)
                Positioned(top: -14, right: 0, child: PopIn(from: 0, duration: const Duration(milliseconds: 300), child: Text(_lastCorrect! ? '✅' : '❌', style: const TextStyle(fontSize: 24)))),
            ],
          ),
        ),
        const SizedBox(height: 16),
        const Text('⬇ சரியான வகையைத் தேர்ந்தெடுக்கவும்', textAlign: TextAlign.center, style: TextStyle(fontWeight: FontWeight.w700, color: Color(0xFF374151), fontSize: 15)),
        const SizedBox(height: 12),
        Grid2(children: [for (final o in _options) _option(o)]),
      ],
    );
  }

  Widget _pill(IconData? icon, String text, Color fg, Color bg) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
    decoration: BoxDecoration(color: bg, borderRadius: BorderRadius.circular(999)),
    child: Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        if (icon != null) ...[Icon(icon, size: 15, color: fg), const SizedBox(width: 4)],
        Text(text, style: TextStyle(color: fg, fontWeight: FontWeight.w700, fontSize: 14)),
      ],
    ),
  );

  Widget _option(String opt) {
    var bg = Colors.white;
    var border = Bs.slate200;
    var fg = const Color(0xFF374151);
    var opacity = 1.0;
    if (_processing && (opt == _correctCategory || (_selected == opt && _lastCorrect == true))) {
      bg = const Color(0xFFDCFCE7);
      border = const Color(0xFF22C55E);
      fg = const Color(0xFF15803D);
    } else if (_processing && _selected == opt && _lastCorrect == false) {
      bg = const Color(0xFFFEE2E2);
      border = const Color(0xFFEF4444);
      fg = const Color(0xFF991B1B);
    } else if (_processing) {
      opacity = 0.5;
    }
    return Pressable(
      onTap: _processing ? null : () => _select(opt),
      child: AnimatedOpacity(
        duration: const Duration(milliseconds: 150),
        opacity: opacity,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 150),
          padding: const EdgeInsets.symmetric(vertical: 14, horizontal: 8),
          decoration: BoxDecoration(color: bg, border: Border.all(color: border, width: 2), borderRadius: BorderRadius.circular(16)),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Text(_icon(opt), style: const TextStyle(fontSize: 22)),
              const SizedBox(height: 4),
              Text(opt, textAlign: TextAlign.center, style: TextStyle(fontSize: 14, fontWeight: FontWeight.w700, color: fg, height: 1.3)),
            ],
          ),
        ),
      ),
    );
  }

  Widget _endScreen() {
    final msg = _score >= _total * 8
        ? '🌟 அற்புதம்! நீங்கள் மிகச் சிறப்பாக விளையாடினீர்கள்!'
        : _score >= _total * 5
        ? '👍 நன்றாக விளையாடினீர்கள்! மீண்டும் முயற்சிக்கவும்.'
        : '💪 மீண்டும் முயற்சிக்கவும்! வெற்றி நிச்சயம்!';
    return Column(
      children: [
        const SizedBox(height: 16),
        const PopIn(from: 0, child: Text('🏆', style: TextStyle(fontSize: 64))),
        const SizedBox(height: 16),
        const Text('விளையாட்டு முடிந்தது!', style: TextStyle(fontSize: 24, fontWeight: FontWeight.w800, color: Bs.slate800)),
        const SizedBox(height: 16),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 40, vertical: 20),
          decoration: BoxDecoration(
            gradient: const LinearGradient(colors: [Color(0xFFF5F3FF), Color(0xFFEDE9FE)]),
            borderRadius: BorderRadius.circular(20),
            border: Border.all(color: const Color(0xFFDDD6FE), width: 2),
          ),
          child: Column(
            children: [
              Text('$_score', style: const TextStyle(fontSize: 56, fontWeight: FontWeight.w800, color: _purple, height: 1)),
              const SizedBox(height: 6),
              Text('$_total வினாக்களில் ${(_score / 10).round()} சரியான விடைகள்', style: const TextStyle(color: Bs.slate500, fontSize: 14, fontWeight: FontWeight.w600)),
            ],
          ),
        ),
        const SizedBox(height: 16),
        Text(msg, textAlign: TextAlign.center, style: const TextStyle(color: Bs.slate500, fontSize: 14.4)),
        const SizedBox(height: 20),
        GameButton(
          label: 'மீண்டும் விளையாடு',
          icon: Icons.refresh,
          gradient: const LinearGradient(colors: [Color(0xFF8B5CF6), _purple]),
          fontSize: 17,
          padding: const EdgeInsets.symmetric(horizontal: 36, vertical: 12),
          onTap: () => setState(_setup),
        ),
      ],
    );
  }
}
