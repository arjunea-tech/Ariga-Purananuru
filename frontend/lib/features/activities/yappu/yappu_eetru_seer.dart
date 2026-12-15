import 'dart:async';
import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../../../core/audio/sfx.dart';
import '../../../core/utils/json.dart';
import '../../../shared/ui/bs.dart';
import '../activity_kit.dart';
import 'yappu_common.dart';

const _formulas = [
  (v: 'நாள்', asai: 'நேர்', icon: '☀️'),
  (v: 'மலர்', asai: 'நிரை', icon: '🌸'),
  (v: 'காசு', asai: 'நேர்பு', icon: '🪙'),
  (v: 'பிறப்பு', asai: 'நிரைபு', icon: '🌱'),
];

Map<String, dynamic> _q(int id, String seer, String br, String type, String v, int no, String line, String exp) =>
    {'id': id, 'seer': seer, 'asaiBreakdown': br, 'asaiType': type, 'vaibaadu': v, 'kuralNo': no, 'lineSnippet': line, 'explanation': exp};

final _defaults = [
  _q(1, 'உலகு', 'உ-லகு', 'நிரைபு', 'பிறப்பு', 1, 'பகவன் முதற்றே உலகு', "'உலகு' நிரை அசை + குற்றியலுகரம் இணைந்து 'நிரைபு' ஆகி 'பிறப்பு' வாய்ப்பாடு ஆகும்."),
  _q(2, 'நாள்', 'நாள்', 'நேர்', 'நாள்', 38, 'வீழ்நாள் படாஅமை', "'நாள்' நெடில் ஒற்று இணைந்து (நேர் அசை) 'நாள்' வாய்ப்பாடு ஆகும்."),
  _q(3, 'மலர்', 'ம-லர்', 'நிரை', 'மலர்', 3, 'மலர்மிசை ஏகினான்', "'மலர்' இரு குறில் இணைந்து ஒற்று பெற்று (நிரை அசை) 'மலர்' வாய்ப்பாடு ஆகும்."),
  _q(4, 'காசு', 'கா-சு', 'நேர்பு', 'காசு', 50, 'வகுத்தான் கூற்று', "'காசு' நேர் அசை + குற்றியலுகரம் இணைந்து 'நேர்பு' ஆகி 'காசு' வாய்ப்பாடு ஆகும்."),
  _q(5, 'பிறப்பு', 'பிறப்-பு', 'நிரைபு', 'பிறப்பு', 10, 'பிறவிப் பெருங்கடல்', "'பிறப்பு' நிரை அசை + குற்றியலுகரம் இணைந்து 'நிரைபு' ஆகி 'பிறப்பு' வாய்ப்பாடு ஆகும்."),
  _q(6, 'தக', 'த-க', 'நிரை', 'மலர்', 391, 'நிற்க அதற்குத் தக', "'தக' இரு குறில் இணைந்து (நிரை அசை) 'மலர்' வாய்ப்பாடு ஆகும்."),
  _q(7, 'தார்', 'தார்', 'நேர்', 'நாள்', 26, 'செயற்கரிய செய்கலா தார்', "'தார்' நெடில் ஒற்று பெற்று (நேர் அசை) 'நாள்' வாய்ப்பாடு ஆகும்."),
];

/// `app-yappu-eetru-seer`: pick the வெண்பா final-seer formula.
class YappuEetruSeerActivity extends ActivityWidget {
  const YappuEetruSeerActivity({super.key, required super.activity, required super.onAnswered});

  @override
  State<YappuEetruSeerActivity> createState() => _YappuEetruSeerActivityState();
}

class _YappuEetruSeerActivityState extends State<YappuEetruSeerActivity> with SingleTickerProviderStateMixin {
  static const _max = 5;
  late final _glow = AnimationController(vsync: this, duration: const Duration(seconds: 6))..repeat();
  List<Map<String, dynamic>> _questions = [];
  int _index = 0;
  int _score = 0;
  int _total = 0;
  Map<String, dynamic>? _cur;
  String? _selected;
  bool _completed = false;
  Timer? _auto;

  @override
  void initState() {
    super.initState();
    _init();
  }

  @override
  void didUpdateWidget(YappuEetruSeerActivity old) {
    super.didUpdateWidget(old);
    if (!identical(old.activity, widget.activity)) _init();
  }

  @override
  void dispose() {
    _auto?.cancel();
    _glow.dispose();
    super.dispose();
  }

  void _init() {
    _auto?.cancel();
    _score = _total = _index = 0;
    _completed = false;
    final raw = asMapList(widget.activity['questions']);
    _questions = shuffled(raw.isNotEmpty ? raw : _defaults).take(_max).toList();
    _load();
  }

  void _load() {
    _auto?.cancel();
    if (_index >= _questions.length) {
      _completed = true;
      widget.onAnswered({'isCorrect': true, 'score': _score, 'total': _total});
      return;
    }
    _cur = _questions[_index];
    _selected = null;
  }

  void _select(String v) {
    final q = _cur;
    if (_selected != null || q == null) return;
    final right = v == str(q['vaibaadu']);
    setState(() {
      _selected = v;
      _total++;
      if (right) _score++;
    });
    right ? Sfx.success() : Sfx.error();
    _auto = Timer(const Duration(milliseconds: 1200), () {
      if (!mounted) return;
      setState(() {
        _index++;
        _load();
      });
    });
  }

  @override
  Widget build(BuildContext context) {
    final q = _cur;
    return Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 720),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Wrap(
                alignment: WrapAlignment.center,
                spacing: 8,
                runSpacing: 8,
                children: [
                  const Badge2('🌱 ஈற்றுச்சீர் வாய்ப்பாடு (Final Word Formula)', fontSize: 15),
                  Badge2('🎯 Progress: ${_index + 1 > _max ? _max : _index + 1} / $_max', color: Bs.warningSubtle, textColor: Bs.warningEmphasis, fontSize: 15),
                ],
              ),
              const SizedBox(height: 16),
              if (_completed) _completion() else if (q != null) _game(q),
            ],
          ),
        ),
      ),
    );
  }

  Widget _game(Map<String, dynamic> q) {
    final snippet = str(q['lineSnippet']);
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: Bs.slate200),
        boxShadow: const [BoxShadow(color: Color(0x0F000000), blurRadius: 24, offset: Offset(0, 8))],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Container(
            decoration: BoxDecoration(
              gradient: const RadialGradient(colors: [Color(0xFFF0FDF4), Color(0xFFDCFCE7)]),
              border: Border.all(color: const Color(0xFF10B981), width: 3),
              borderRadius: BorderRadius.circular(20),
              boxShadow: const [BoxShadow(color: Color(0x4D10B981), blurRadius: 25, offset: Offset(0, 10))],
            ),
            clipBehavior: Clip.antiAlias,
            child: Stack(
              children: [
                Positioned.fill(
                  child: IgnorePointer(
                    child: AnimatedBuilder(
                      animation: _glow,
                      builder: (context, _) => OverflowBox(
                        maxWidth: double.infinity,
                        maxHeight: double.infinity,
                        child: Transform.rotate(
                          angle: _glow.value * 2 * math.pi,
                          child: Container(
                            width: 900,
                            height: 900,
                            decoration: const BoxDecoration(
                              gradient: SweepGradient(colors: [Colors.transparent, Color(0x99FFFFFF), Colors.transparent, Colors.transparent], stops: [0, 0.1, 0.2, 1]),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
                  child: Column(
                    children: [
                      if (snippet.isNotEmpty) ...[
                        Text('"$snippet"', textAlign: TextAlign.center, style: const TextStyle(fontSize: 13.6, color: Bs.slate600, fontStyle: FontStyle.italic)),
                        const SizedBox(height: 4),
                      ],
                      Text(str(q['seer']), style: const TextStyle(fontSize: 25.6, fontWeight: FontWeight.w900, color: Color(0xFF065F46), letterSpacing: 0.5)),
                      const SizedBox(height: 4),
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 2),
                        decoration: BoxDecoration(color: Colors.white, border: Border.all(color: const Color(0xFF6EE7B7)), borderRadius: BorderRadius.circular(10)),
                        child: Text.rich(
                          TextSpan(
                            style: const TextStyle(fontSize: 12.8, color: Color(0xFF047857)),
                            children: [const TextSpan(text: 'அசைப் பிரிப்பு: '), TextSpan(text: str(q['asaiBreakdown']), style: const TextStyle(fontWeight: FontWeight.w700))],
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 22),
          const Text('ஈற்றுச்சீர் வாய்ப்பாட்டைத் தேர்வு செய்க:', style: TextStyle(fontSize: 13.6, fontWeight: FontWeight.w700, color: Bs.slate700)),
          const SizedBox(height: 8),
          Grid2(gap: 8, children: [for (final f in _formulas) _option(q, f.v, f.asai, f.icon)]),
        ],
      ),
    );
  }

  Widget _option(Map<String, dynamic> q, String v, String asai, String icon) {
    final answered = _selected != null;
    final bloom = answered && v == str(q['vaibaadu']);
    final wrong = answered && _selected == v && !bloom;
    final colors = bloom
        ? const [Color(0xFFDCFCE7), Color(0xFFBBF7D0)]
        : (wrong ? const [Color(0xFFFEE2E2), Color(0xFFFECACA)] : const [Colors.white, Bs.slate50]);
    final border = bloom ? const Color(0xFF10B981) : (wrong ? const Color(0xFFEF4444) : Bs.slate300);
    final edge = bloom ? const Color(0xFF059669) : (wrong ? const Color(0xFFB91C1C) : Bs.slate400);
    final nameColor = bloom ? const Color(0xFF065F46) : (wrong ? const Color(0xFF991B1B) : Bs.slate900);
    final subColor = bloom ? const Color(0xFF065F46) : (wrong ? const Color(0xFF991B1B) : Bs.slate500);
    Widget tile = Press3d(
      onTap: answered ? null : () => _select(v),
      colors: colors,
      edge: edge,
      border: border,
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Text(icon, style: const TextStyle(fontSize: 19)),
          const SizedBox(height: 4),
          Text(v, style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800, color: nameColor)),
          const SizedBox(height: 2),
          Text('($asai)', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: subColor)),
        ],
      ),
    );
    if (bloom) {
      tile = TweenAnimationBuilder<double>(
        key: ValueKey('bloom$_index'),
        tween: Tween(begin: 0, end: 1),
        duration: const Duration(milliseconds: 1200),
        builder: (context, t, child) {
          final k = t < 0.3 ? t / 0.3 : (t < 0.7 ? 1.0 : (1 - t) / 0.3);
          return Transform.translate(offset: Offset(0, -10 * k), child: Transform.scale(scale: 1 + 0.15 * k, child: child));
        },
        child: tile,
      );
    } else if (wrong) {
      tile = Shake(trigger: _total, distance: 10, duration: const Duration(milliseconds: 500), child: tile);
    }
    return tile;
  }

  Widget _completion() => Container(
    padding: const EdgeInsets.symmetric(vertical: 30, horizontal: 16),
    decoration: BoxDecoration(
      color: Colors.white,
      borderRadius: BorderRadius.circular(18),
      border: Border.all(color: Bs.slate200),
      boxShadow: const [BoxShadow(color: Color(0x0F000000), blurRadius: 24, offset: Offset(0, 8))],
    ),
    child: Column(
      children: [
        const Text('🏆', style: TextStyle(fontSize: 48)),
        const SizedBox(height: 8),
        const Text('வாழ்த்துக்கள்!', style: TextStyle(fontSize: 28, fontWeight: FontWeight.w600, color: Bs.slate900)),
        const SizedBox(height: 8),
        const Text('ஈற்றுச்சீர் புதிர் விளையாட்டை வெற்றிகரமாக நிறைவு செய்துவிட்டீர்கள்!', textAlign: TextAlign.center, style: TextStyle(color: Bs.slate900)),
        const SizedBox(height: 12),
        Text.rich(
          TextSpan(
            style: const TextStyle(fontSize: 16.8, color: Bs.slate600),
            children: [const TextSpan(text: 'மொத்த புள்ளிகள்: '), TextSpan(text: '$_score / $_total', style: const TextStyle(fontWeight: FontWeight.w700))],
          ),
        ),
        const SizedBox(height: 12),
        GameButton(
          label: 'மீண்டும் விளையாடு 🔄',
          radius: 12,
          fontSize: 15,
          padding: const EdgeInsets.symmetric(horizontal: 22, vertical: 10),
          gradient: const LinearGradient(colors: [Color(0xFF10B981), Color(0xFF059669)]),
          onTap: () => setState(_init),
        ),
      ],
    ),
  );
}
