import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/scheduler.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/utils/json.dart';
import '../../../shared/ui/bs.dart';
import '../activity_kit.dart';

const _colors = [Color(0xFFFF5964), Color(0xFF35A7FF), Color(0xFF38B000), Color(0xFFFFB703), Color(0xFF9D4EDD), Color(0xFFFF70A6), Color(0xFF06D6A0)];

const _l1Ner = ['தா', 'பூ', 'தீ', 'கூ', 'தே', 'மா', 'யா', 'வா', 'ஓ', 'நா', 'வாழ்', 'தேன்', 'வான்', 'நாள்', 'கால்', 'தேர்', 'வேர்', 'மாண்', 'தூண்', 'பாண்', 'நீள்', 'சூல்', 'மூல்', 'தோள்', 'கோள்', 'வேல்', 'தாள்', 'கீழ்', 'மேல்', 'பால்', 'நீர்', 'தார்', 'மார்', 'சேர்', 'ஏர்', 'வீர்', 'தூர்', 'கூர்', 'பேர்', 'சீர்', 'கல்', 'மண்', 'பல்', 'வில்', 'சொல்', 'புல்', 'தண்', 'கண்', 'பண்', 'வன்'];
const _l1Nirai = ['மகிழ்', 'பசு', 'பலா', 'வரார்', 'மழை', 'குடை', 'நிலா', 'மனை', 'தமிழ்', 'சிலை', 'நடை', 'கிளி', 'குரல்', 'மலர்', 'கடல்', 'கயல்', 'நகர்', 'கமல்', 'மனம்', 'தலை', 'வளை', 'கிளை', 'விளை', 'மலை', 'சிரல்', 'சிறை', 'அரண்', 'கனி', 'பழு', 'கவி', 'நதி', 'வழி', 'மொழி', 'பொழி', 'கழி', 'விழி', 'முகில்', 'அணில்', 'மணி', 'பனி', 'தினை', 'நிழல்', 'அமல்', 'தவம்', 'நகை', 'மகள்', 'மகன்', 'தினம்', 'வலை', 'கிளர்'];
const _l2Ner = ['அம்', 'மா', 'அப்', 'பா', 'தம்', 'பி', 'கண்', 'ணன்', 'கல்', 'வி', 'செல்', 'வம்', 'பள்', 'ளி', 'நா', 'டு', 'வீ', 'டு', 'கா', 'டு', 'தோட்', 'டம்', 'வா', 'னம்', 'பூ', 'மி', 'நீ', 'தி', 'நன்', 'மை', 'உண்', 'மை', 'பா', 'டல்', 'ஆ', 'டல்', 'பேச்', 'சு', 'பாட்', 'டு', 'காற்', 'றோ', 'வாழ்', 'க', 'வெற்', 'றி', 'வீ', 'ரம்', 'கா', 'லம்', 'பல்', 'கு', 'மே', 'கம்', 'வு', 'தான்', 'பெய்', 'நீ', 'நல்', 'சை', 'வா', 'பேர்', 'வான்', 'கார்', 'நூல்', 'தேன்', 'நீர்', 'பூ', 'கோ', 'மா', 'புன்', 'வெண்', 'செம்', 'தன்', 'பொன்', 'கीழ்', 'பாற்', 'நீள்', 'தே', 'வாய்', 'மெய்', 'கான்', 'பால்'];
const _l2Nirai = ['புலிப்', 'அழ', 'மன', 'உல', 'நில', 'மழை', 'கன', 'நினை', 'பண', 'இட', 'அற', 'தவ', 'குண', 'சின', 'மர', 'புனல்', 'வழி', 'மொழி', 'விழிப்', 'நெறி', 'உயி', 'புய', 'அலை', 'மல', 'அழகு', 'முகில்', 'நிலா', 'கனல்', 'வனம்', 'மகன்', 'மரம்', 'நகை', 'மலர்', 'மணி', 'மனம்', 'நகர்', 'வயல்', 'கடல்', 'அணி', 'முடி', 'மழைத்', 'துளி', 'இள', 'புது', 'மற', 'குடி', 'உயிர்', 'நிலை', 'அடி', 'திரு', 'மகள்', 'தனி', 'மதி', 'முகம்', 'குரு', 'குலம்', 'இன', 'வகை', 'சுடர்', 'விழி', 'புகழ்', 'தமிழ்', 'திசை', 'தொடர்', 'பல', 'கலை', 'வளர்'];
const _l3Ner = ['கண்', 'ணந்', 'தான்', 'கல்', 'வி', 'நல்', 'அம்', 'மா', 'கை', 'நா', 'டு', 'வா', 'நம்', 'பார்', 'வீ', 'ரம்', 'காண்', 'பா', 'டல்', 'கேள்', 'தம்', 'பி', 'வா', 'தோட்', 'டம்', 'போ', 'நன்', 'மை', 'செய்', 'உண்', 'பேச்', 'பூ', 'மி', 'மேல்', 'கா', 'லம்', 'கந்', 'கம்', 'வு', 'மெய்', 'மே', 'தான்', 'பெய்', 'யே', 'நீ', 'யின்', 'பல்', 'யோ', 'சை', 'ரோ', 'ரே', 'தேன்', 'காண்', 'கார்', 'போ', 'மா', 'செல்', 'புன்', 'செம்', 'பன்', 'சூழ்', 'பேர்', 'வெண்', 'தார்', 'நீர்', 'சூட்', 'வாழ்', 'வீழ்', 'உயிர்', 'தேர்', 'ணன்', 'நெறி', 'அது', 'இனி', 'கன்', 'கலை', 'மர'];
const _l3Nirai = ['அழ', 'உல', 'கன', 'நில', 'மழை', 'பண', 'மொழி', 'நெறி', 'புலி', 'அலை', 'மல', 'உயி', 'பொழில்', 'முகில்', 'வனம்', 'மரம்', 'நகை', 'மணி', 'நகர்', 'அழகு', 'மலர்', 'வழி', 'அணி', 'முடி', 'கடல்', 'வள', 'மழைத்', 'துளி', 'மதி', 'முகம்', 'திரு', 'மகள்', 'புது', 'இள', 'நிலை', 'பல', 'கலை', 'மனம்', 'அடி', 'விழி', 'தமிழ்', 'வகை', 'சுடர்', 'புகழ்', 'திசை', 'தொடர்', 'வளர்', 'முழுது', 'நிலா', 'குலம்', 'நுரை', 'உடல்', 'இதழ்', 'நதி', 'அழகு', 'அருள்'];

class _Balloon {
  _Balloon(this.id, this.text, this.ner, this.left, this.speed, this.color, this.born);
  final int id;
  final String text;
  final bool ner;
  final double left;
  final double speed;
  final Color color;
  final Duration born;
  bool popped = false;
  bool blasted = false;
  Duration? poppedAt;
}

class _Point {
  _Point(this.id, this.text, this.left, this.color, this.born);
  final int id;
  final String text;
  final double left;
  final Color color;
  final Duration born;
}

enum _State { start, playing, over }

/// `app-activity-balloon-pop`: pop the balloons carrying the target asai
/// (நேர் / நிரை) before the timer runs out; 40 points passes.
class BalloonPopActivity extends ActivityWidget {
  const BalloonPopActivity({super.key, required super.activity, required super.onAnswered});

  @override
  State<BalloonPopActivity> createState() => _BalloonPopActivityState();
}

class _BalloonPopActivityState extends State<BalloonPopActivity> with SingleTickerProviderStateMixin {
  final _rng = math.Random();
  late final Ticker _ticker = createTicker(_tick);
  Duration _now = Duration.zero;
  _State _state = _State.start;
  int _score = 0;
  int _timeLeft = 30;
  int _correct = 0;
  int _wrong = 0;
  int _missed = 0;
  int _ids = 0;
  final _balloons = <_Balloon>[];
  final _points = <_Point>[];
  Timer? _spawn;
  Timer? _clock;
  double _fieldHeight = 600;

  bool get _targetNer => widget.activity['target'] != 'nirai';
  int get _level => asInt(widget.activity['level'], 1);

  @override
  void dispose() {
    _clear();
    _ticker.dispose();
    super.dispose();
  }

  void _clear() {
    _spawn?.cancel();
    _clock?.cancel();
    _spawn = null;
    _clock = null;
  }

  void _start() {
    _clear();
    setState(() {
      _state = _State.playing;
      _score = 0;
      _timeLeft = asInt(widget.activity['timer'], 30);
      _balloons.clear();
      _points.clear();
      _correct = 0;
      _wrong = 0;
      _missed = 0;
    });
    if (!_ticker.isActive) _ticker.start();
    _spawnBalloon();
    _spawn = Timer.periodic(const Duration(milliseconds: 1200), (_) => _spawnBalloon());
    _clock = Timer.periodic(const Duration(seconds: 1), (_) {
      if (_timeLeft <= 1) {
        setState(() => _timeLeft = 0);
        _end();
      } else {
        setState(() => _timeLeft--);
      }
    });
  }

  String _word(bool ner) {
    final customNer = asList(widget.activity['nerWords']).map((e) => str(e)).toList();
    final customNirai = asList(widget.activity['niraiWords']).map((e) => str(e)).toList();
    if (customNer.isNotEmpty || customNirai.isNotEmpty) {
      final pool = ner ? customNer : customNirai;
      if (pool.isNotEmpty) return pool[_rng.nextInt(pool.length)];
    }
    final pool = switch (_level) {
      1 => ner ? _l1Ner : _l1Nirai,
      2 => ner ? _l2Ner : _l2Nirai,
      _ => ner ? _l3Ner : _l3Nirai,
    };
    return pool[_rng.nextInt(pool.length)];
  }

  void _spawnBalloon() {
    if (_state != _State.playing) return;
    final ner = _rng.nextDouble() < 0.5;
    setState(() => _balloons.add(_Balloon(
          ++_ids,
          _word(ner),
          ner,
          (_rng.nextInt(75) + 10).toDouble(),
          _rng.nextDouble() * 3 + 4,
          _colors[_rng.nextInt(_colors.length)],
          _now,
        )));
  }

  void _tick(Duration elapsed) {
    _now = elapsed;
    if (!mounted) return;
    for (final b in [..._balloons]) {
      final t = (elapsed - b.born).inMilliseconds / 1000 / b.speed;
      if (b.popped && b.poppedAt != null && elapsed - b.poppedAt! > const Duration(milliseconds: 500)) {
        _balloons.remove(b);
      } else if (t >= 1 && !b.popped && !b.blasted && _state == _State.playing) {
        b
          ..blasted = true
          ..poppedAt = elapsed;
        if (b.ner == _targetNer) _missed++;
      } else if (b.blasted && b.poppedAt != null && elapsed - b.poppedAt! > const Duration(milliseconds: 400)) {
        _balloons.remove(b);
      }
    }
    _points.removeWhere((p) => elapsed - p.born > const Duration(milliseconds: 1200));
    setState(() {});
  }

  void _pop(_Balloon b) {
    if (_state != _State.playing || b.popped || b.blasted) return;
    final ok = b.ner == _targetNer;
    setState(() {
      b
        ..popped = true
        ..poppedAt = _now;
      if (ok) {
        _score += 10;
        _correct++;
      } else {
        _score = math.max(0, _score - 5);
        _wrong++;
      }
      _points.add(_Point(++_ids, ok ? '+10' : '-5', b.left, ok ? const Color(0xFF2EC4B6) : const Color(0xFFE63946), _now));
    });
  }

  void _end() {
    _clear();
    _ticker.stop();
    _now = Duration.zero;
    setState(() => _state = _State.over);
    widget.onAnswered({'isCorrect': _score >= 40, 'score': _score});
  }

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, c) {
        final h = c.maxHeight.isFinite ? c.maxHeight : math.max(520.0, MediaQuery.sizeOf(context).height * 0.75);
        _fieldHeight = math.max(520, h);
        return SizedBox(
          height: _fieldHeight,
          width: double.infinity,
          child: ClipRRect(
            borderRadius: BorderRadius.circular(24),
            child: DecoratedBox(
              decoration: const BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  stops: [0, 0.35, 0.7, 1],
                  colors: [Color(0xFF0284C7), Color(0xFF38BDF8), Color(0xFF818CF8), Color(0xFFC084FC)],
                ),
                boxShadow: [BoxShadow(color: Color(0x26000000), blurRadius: 30, offset: Offset(0, 10))],
              ),
              child: Stack(
                clipBehavior: Clip.hardEdge,
                children: [
                  const Positioned.fill(child: IgnorePointer(child: _Sky())),
                  if (_state == _State.playing) ..._field(c.maxWidth),
                  if (_state == _State.playing) Positioned(top: 12, left: 12, right: 12, child: _hud()),
                  if (_state != _State.playing) Positioned.fill(child: _overlay()),
                ],
              ),
            ),
          ),
        );
      },
    );
  }

  List<Widget> _field(double width) {
    final travel = math.max(780.0, _fieldHeight + 140);
    return [
      for (final b in _balloons)
        () {
          final t = ((_now - b.born).inMilliseconds / 1000 / b.speed).clamp(0.0, 1.0);
          final y = -travel * t;
          final rot = (t < 0.5 ? -4 + 16 * t : 4 - 14 * (t - 0.5)) * math.pi / 180;
          final popT = b.poppedAt == null ? 0.0 : ((_now - b.poppedAt!).inMilliseconds / 400).clamp(0.0, 1.0);
          return Positioned(
            left: width * b.left / 100,
            bottom: -120 - y,
            child: Transform.rotate(
              angle: rot,
              child: GestureDetector(
                onTapDown: (_) => _pop(b),
                child: _BalloonView(balloon: b, popT: popT),
              ),
            ),
          );
        }(),
      for (final p in _points)
        () {
          final t = ((_now - p.born).inMilliseconds / 1200).clamp(0.0, 1.0);
          final dy = t < 0.5 ? -90 * t : -45 - 100 * (t - 0.5);
          final scale = t < 0.5 ? 0.8 + t : 1.3 - 0.6 * (t - 0.5);
          return Positioned(
            left: width * p.left / 100,
            top: _fieldHeight * 0.45 + dy,
            child: IgnorePointer(
              child: Opacity(
                opacity: 1 - t,
                child: Transform.scale(
                  scale: scale,
                  child: Text(p.text,
                      style: TextStyle(fontSize: 32, fontWeight: FontWeight.w900, color: p.color, shadows: const [Shadow(color: Color(0x66000000), blurRadius: 8, offset: Offset(0, 3))])),
                ),
              ),
            ),
          );
        }(),
    ];
  }

  Widget _hud() {
    final total = asInt(widget.activity['timer'], 30);
    final critical = _timeLeft <= 10;
    Widget widgetBox({required String icon, required String label, required Widget value, required Gradient? gradient, required Color border, Color? bg}) => Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
          decoration: BoxDecoration(
            color: bg ?? const Color(0xFFF8FAFC),
            gradient: gradient,
            borderRadius: BorderRadius.circular(18),
            border: Border.all(color: border, width: 2),
          ),
          child: Row(mainAxisSize: MainAxisSize.min, children: [
            Text(icon, style: const TextStyle(fontSize: 22)),
            const SizedBox(width: 8),
            Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
              Text(label, style: const TextStyle(fontSize: 10.4, fontWeight: FontWeight.w800, color: Color(0xFF64748B), height: 1)),
              const SizedBox(height: 2),
              value,
            ]),
          ]),
        );

    return Container(
      padding: const EdgeInsets.fromLTRB(14, 10, 14, 12),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.95),
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: Colors.white, width: 3.5),
        boxShadow: const [BoxShadow(color: Color(0x38000000), blurRadius: 30, offset: Offset(0, 14))],
      ),
      child: Column(
        children: [
          Row(
            children: [
              widgetBox(
                icon: '⭐',
                label: 'புள்ளிகள்',
                value: Text('$_score', style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w900, color: Color(0xFFB45309), height: 1)),
                gradient: const LinearGradient(colors: [Color(0xFFFEF08A), Color(0xFFFEF3C7)]),
                border: const Color(0xFFF59E0B),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Center(
                  child: Container(
                    constraints: const BoxConstraints(maxWidth: 260),
                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                    decoration: BoxDecoration(
                      gradient: LinearGradient(colors: _targetNer ? const [Color(0xFF4F46E5), Color(0xFF7C3AED)] : const [Color(0xFF059669), Color(0xFF10B981)]),
                      borderRadius: BorderRadius.circular(20),
                      border: Border.all(color: Colors.white, width: 3),
                      boxShadow: [softShadow(_targetNer ? const Color(0x594F46E5) : const Color(0x59059669))],
                    ),
                    child: Row(mainAxisSize: MainAxisSize.min, children: [
                      const Text('🎯', style: TextStyle(fontSize: 22)),
                      const SizedBox(width: 6),
                      Flexible(
                        child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
                          const Text('உடைக்க வேண்டியது:', overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 10.9, fontWeight: FontWeight.w800, color: Colors.white70, height: 1)),
                          const SizedBox(height: 2),
                          Text(_targetNer ? 'நேர் அசை' : 'நிரை அசை',
                              style: const TextStyle(fontSize: 18.4, fontWeight: FontWeight.w900, color: Colors.white, height: 1, shadows: [Shadow(color: Color(0x4D000000), blurRadius: 3)])),
                        ]),
                      ),
                    ]),
                  ),
                ),
              ),
              const SizedBox(width: 8),
              _CriticalPulse(
                active: critical,
                child: widgetBox(
                  icon: '⏱️',
                  label: 'மீதி நேரம்',
                  value: Text.rich(
                    TextSpan(children: [TextSpan(text: '$_timeLeft'), const TextSpan(text: 'வி', style: TextStyle(fontSize: 12))]),
                    style: TextStyle(fontSize: 20, fontWeight: FontWeight.w900, color: critical ? const Color(0xFFDC2626) : const Color(0xFF0F172A), height: 1),
                  ),
                  gradient: null,
                  bg: critical ? const Color(0xFFFEF2F2) : null,
                  border: critical ? const Color(0xFFEF4444) : const Color(0xFFE2E8F0),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Container(
            height: 14,
            decoration: BoxDecoration(color: const Color(0xFFE2E8F0), borderRadius: BorderRadius.circular(12), border: Border.all(color: Colors.white, width: 2)),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(10),
              child: Align(
                alignment: Alignment.centerLeft,
                child: AnimatedFractionallySizedBox(
                  duration: const Duration(milliseconds: 300),
                  widthFactor: (total == 0 ? 0.0 : _timeLeft / 30).clamp(0.0, 1.0).toDouble(),
                  child: Container(
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        colors: critical ? const [Color(0xFFEF4444), Color(0xFFDC2626)] : const [Color(0xFF10B981), Color(0xFFF59E0B), Color(0xFFEF4444)],
                        stops: critical ? null : const [0, 0.65, 1],
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _overlay() {
    final over = _state == _State.over;
    return Container(
      color: const Color(0x730F172A),
      padding: const EdgeInsets.all(16),
      alignment: Alignment.center,
      child: PopIn(
        child: Container(
          constraints: const BoxConstraints(maxWidth: 460),
          padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 28),
          decoration: BoxDecoration(
            color: Colors.white.withValues(alpha: 0.96),
            borderRadius: BorderRadius.circular(28),
            border: Border.all(color: Colors.white.withValues(alpha: 0.85), width: 3),
            boxShadow: const [BoxShadow(color: Color(0x40000000), blurRadius: 45, offset: Offset(0, 20))],
          ),
          child: SingleChildScrollView(child: over ? _gameOver() : _startCard()),
        ),
      ),
    );
  }

  Widget _startButton(String label, List<Color> colors) => SizedBox(
        width: double.infinity,
        child: GameButton(
          label: label,
          gradient: LinearGradient(colors: colors),
          radius: 20,
          fontSize: 18.4,
          padding: const EdgeInsets.symmetric(vertical: 14, horizontal: 24),
          shadow: [softShadow(colors.first.withValues(alpha: 0.4), blur: 25, y: 10)],
          onTap: _start,
        ),
      );

  Widget _startCard() {
    Widget decor(String text, List<Color> colors, int i) => Floating(
          dy: 8,
          period: Duration(milliseconds: 3000 + 400 * i),
          child: Container(
            width: 44,
            height: 54,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              gradient: LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight, colors: colors),
              borderRadius: const BorderRadius.all(Radius.elliptical(22, 24)),
              boxShadow: const [BoxShadow(color: Color(0x26000000), blurRadius: 15, offset: Offset(0, 6))],
            ),
            child: Text(text, style: const TextStyle(color: Colors.white, fontSize: 12.8, fontWeight: FontWeight.w900)),
          ),
        );

    const li = TextStyle(fontSize: 13.6, color: Color(0xFF334155), fontWeight: FontWeight.w600, height: 1.5);
    Widget bullet(InlineSpan span) => Padding(
          padding: const EdgeInsets.only(bottom: 4),
          child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [const Text('•  ', style: li), Expanded(child: Text.rich(span, style: li))]),
        );
    Widget badge(String t, Color c) => Container(
          padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
          decoration: BoxDecoration(color: c, borderRadius: BorderRadius.circular(6)),
          child: Text(t, style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w800, fontSize: 12)),
        );

    return Column(
      children: [
        Row(mainAxisAlignment: MainAxisAlignment.center, children: [
          decor('நேர்', const [Color(0xFFFF4B4B), Color(0xFFDC2626)], 0),
          const SizedBox(width: 18),
          decor('நிரை', const [Color(0xFFFBBF24), Color(0xFFD97706)], 1),
          const SizedBox(width: 18),
          decor('நேர்', const [Color(0xFF38BDF8), Color(0xFF0284C7)], 2),
        ]),
        const SizedBox(height: 14),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
          decoration: BoxDecoration(
            gradient: const LinearGradient(colors: [Color(0xFF6366F1), Color(0xFFA855F7)]),
            borderRadius: BorderRadius.circular(20),
            boxShadow: [softShadow(const Color(0x4D6366F1), blur: 12, y: 4)],
          ),
          child: const Text('🎈 அசை விளையாட்டு', style: TextStyle(color: Colors.white, fontSize: 12, fontWeight: FontWeight.w900, letterSpacing: 1)),
        ),
        const SizedBox(height: 8),
        const Text('பலூன் உடைக்கும் சவால்!', textAlign: TextAlign.center, style: TextStyle(fontSize: 28, fontWeight: FontWeight.w900, color: Color(0xFF0F172A))),
        const Text('Balloon Pop Syllables Game', style: TextStyle(fontSize: 14.4, color: Color(0xFF64748B), fontWeight: FontWeight.w700)),
        const SizedBox(height: 18),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
          decoration: BoxDecoration(color: const Color(0xFFF8FAFC), borderRadius: BorderRadius.circular(18), border: Border.all(color: const Color(0xFFCBD5E1), width: 2)),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Row(children: [
                Icon(Icons.sports_esports, size: 16, color: Color(0xFF1E293B)),
                SizedBox(width: 4),
                Text('விளையாடும் முறை:', style: TextStyle(fontSize: 15.2, fontWeight: FontWeight.w800, color: Color(0xFF1E293B))),
              ]),
              const SizedBox(height: 8),
              bullet(const TextSpan(children: [
                TextSpan(text: 'மிதந்து வரும் பலூன்களில் தமிழ் '),
                TextSpan(text: 'அசைகள்', style: TextStyle(fontWeight: FontWeight.w900)),
                TextSpan(text: ' தோன்றும்.'),
              ])),
              bullet(const TextSpan(text: 'கேட்கப்படும் இலக்கு அசைக்குரிய பலூன்களை மட்டும் தட்டி உடைக்கவும்!')),
              bullet(TextSpan(children: [
                const TextSpan(text: 'சரியான பலூனுக்கு '),
                WidgetSpan(alignment: PlaceholderAlignment.middle, child: badge('+10', const Color(0xFF10B981))),
                const TextSpan(text: ' புள்ளிகள்!'),
              ])),
              bullet(TextSpan(children: [
                const TextSpan(text: 'தவறான பலூனுக்கு '),
                WidgetSpan(alignment: PlaceholderAlignment.middle, child: badge('-5', const Color(0xFFEF4444))),
                const TextSpan(text: ' புள்ளிகள் குறையும்.'),
              ])),
            ],
          ),
        ),
        const SizedBox(height: 18),
        Wrap(
          alignment: WrapAlignment.center,
          spacing: 10,
          runSpacing: 10,
          children: [
            _pill(Icons.speed, 'நிலை $_level', const Color(0xFFE2E8F0), const Color(0xFF334155), null),
            _pill(
              Icons.gps_fixed,
              'இலக்கு: ${_targetNer ? 'நேர் அசை (Ner)' : 'நிரை அசை (Nirai)'}',
              _targetNer ? const Color(0xFFE0E7FF) : const Color(0xFFD1FAE5),
              _targetNer ? const Color(0xFF4338CA) : const Color(0xFF047857),
              _targetNer ? const Color(0xFF818CF8) : const Color(0xFF34D399),
            ),
          ],
        ),
        const SizedBox(height: 20),
        _startButton('விளையாட்டைத் தொடங்கு 🚀', const [Color(0xFF10B981), Color(0xFF059669)]),
      ],
    );
  }

  Widget _pill(IconData icon, String text, Color bg, Color fg, Color? border) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
        decoration: BoxDecoration(
          color: bg,
          borderRadius: BorderRadius.circular(20),
          border: border == null ? null : Border.all(color: border, width: 1.5),
          boxShadow: const [BoxShadow(color: Color(0x0F000000), blurRadius: 10, offset: Offset(0, 4))],
        ),
        child: Row(mainAxisSize: MainAxisSize.min, children: [
          Icon(icon, size: 14, color: fg),
          const SizedBox(width: 4),
          Flexible(child: Text(text, style: TextStyle(color: fg, fontWeight: FontWeight.w800, fontSize: 13.6))),
        ]),
      );

  Widget _gameOver() {
    final passed = _score >= 40;
    Widget stat(IconData icon, Color color, int value, String label) => Expanded(
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 8),
            decoration: BoxDecoration(color: color.withValues(alpha: 0.08), borderRadius: BorderRadius.circular(14), border: Border.all(color: color.withValues(alpha: 0.3))),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(icon, color: color, size: 18),
                const SizedBox(width: 6),
                Column(mainAxisSize: MainAxisSize.min, children: [
                  Text('$value', style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w900, color: Color(0xFF0F172A))),
                  Text(label, style: const TextStyle(fontSize: 10.4, fontWeight: FontWeight.w700, color: Color(0xFF64748B))),
                ]),
              ],
            ),
          ),
        );

    final (feedback, fbColor) = _score >= 80
        ? ('🌟 அற்புதம்! யாப்பிலக்கண அசைப் பிரித்தலில் மிகச் சிறந்த தேர்ச்சி பெற்றுள்ளீர்கள்!', Bs.success)
        : _score >= 40
            ? ('👏 நன்று! அசைகளைச் சரியாகப் பிரித்து வெற்றிப் புள்ளிகளைப் பெற்றுள்ளீர்கள்!', Bs.primary)
            : ('💪 தொடர்ந்து பயிற்சி செய்யுங்கள். நேரசை, நிரையசை விதிகளை மீண்டும் படியுங்கள்!', Bs.warning);

    return Column(
      children: [
        passed
            ? Floating(dy: 12, period: const Duration(milliseconds: 600), child: const Text('🏆', style: TextStyle(fontSize: 64)))
            : Shake(trigger: _state, child: const Text('🎯', style: TextStyle(fontSize: 64))),
        const SizedBox(height: 8),
        Text(passed ? 'வெற்றி! 🎉' : 'மீண்டும் முயற்சி செய்க! 👍',
            textAlign: TextAlign.center,
            style: TextStyle(fontSize: 26, fontWeight: FontWeight.w900, color: passed ? const Color(0xFF059669) : const Color(0xFFDC2626))),
        const Text('விளையாட்டு முடிந்தது (Game Over)', style: TextStyle(fontSize: 14, color: Color(0xFF64748B), fontWeight: FontWeight.w700)),
        const SizedBox(height: 16),
        Container(
          width: double.infinity,
          padding: const EdgeInsets.all(14),
          margin: const EdgeInsets.only(bottom: 16),
          decoration: BoxDecoration(
            gradient: const LinearGradient(colors: [Color(0xFFF8FAFC), Color(0xFFF1F5F9)]),
            borderRadius: BorderRadius.circular(20),
            border: Border.all(color: const Color(0xFFE2E8F0), width: 2),
          ),
          child: Column(children: [
            Text('$_score', style: const TextStyle(fontSize: 40, fontWeight: FontWeight.w900, color: Color(0xFF059669))),
            const Text('பெற்ற புள்ளிகள் (POINTS)', style: TextStyle(fontSize: 12.8, fontWeight: FontWeight.w800, color: Color(0xFF64748B))),
          ]),
        ),
        Row(children: [
          stat(Icons.check_circle, Bs.success, _correct, 'சரியானவை'),
          const SizedBox(width: 8),
          stat(Icons.cancel, Bs.danger, _wrong, 'தவறானவை'),
          const SizedBox(width: 8),
          stat(Icons.remove_circle, Bs.muted, _missed, 'தவறியவை'),
        ]),
        const SizedBox(height: 16),
        Container(
          width: double.infinity,
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(color: const Color(0xFFF8FAFC), borderRadius: BorderRadius.circular(14)),
          child: Text(feedback, textAlign: TextAlign.center, style: TextStyle(color: fbColor, fontWeight: FontWeight.w800)),
        ),
        const SizedBox(height: 16),
        _startButton('மீண்டும் விளையாடு 🔄', const [Color(0xFF6366F1), Color(0xFF4338CA)]),
      ],
    );
  }
}

class _BalloonView extends StatelessWidget {
  const _BalloonView({required this.balloon, required this.popT});
  final _Balloon balloon;
  final double popT;

  @override
  Widget build(BuildContext context) {
    final burst = balloon.popped || balloon.blasted;
    final bodyT = burst ? (popT * 3.3).clamp(0.0, 1.0) : 0.0;
    return SizedBox(
      width: 86,
      height: 150,
      child: Stack(
        clipBehavior: Clip.none,
        alignment: Alignment.topCenter,
        children: [
          Opacity(
            opacity: 1 - bodyT,
            child: Transform.scale(
              scale: 1 + 0.35 * bodyT,
              child: Column(
                children: [
                  Container(
                    width: 86,
                    height: 104,
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      color: balloon.color,
                      borderRadius: const BorderRadius.vertical(top: Radius.elliptical(43, 44), bottom: Radius.elliptical(43, 60)),
                      boxShadow: const [BoxShadow(color: Color(0x38000000), blurRadius: 28, offset: Offset(0, 12))],
                      gradient: RadialGradient(
                        center: const Alignment(-0.3, -0.4),
                        radius: 0.9,
                        colors: [balloon.color, Color.lerp(balloon.color, Colors.black, 0.28)!],
                      ),
                    ),
                    child: Stack(
                      children: [
                        Positioned(
                          top: 14,
                          left: 15,
                          child: Transform.rotate(
                            angle: -0.52,
                            child: Container(
                              width: 24,
                              height: 30,
                              decoration: BoxDecoration(color: Colors.white.withValues(alpha: 0.72), borderRadius: const BorderRadius.all(Radius.elliptical(12, 15))),
                            ),
                          ),
                        ),
                        Center(
                          child: Padding(
                            padding: const EdgeInsets.symmetric(horizontal: 4),
                            child: FittedBox(
                              child: Text(
                                balloon.text,
                                style: const TextStyle(
                                  color: Colors.white,
                                  fontSize: 24.8,
                                  fontWeight: FontWeight.w900,
                                  shadows: [Shadow(color: Color(0x99000000), blurRadius: 5, offset: Offset(0, 2)), Shadow(color: Color(0xB3000000), blurRadius: 3)],
                                ),
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  CustomPaint(size: const Size(16, 11), painter: _KnotPainter(balloon.color)),
                  const CustomPaint(size: Size(14, 34), painter: _StringPainter()),
                ],
              ),
            ),
          ),
          if (burst)
            Positioned(
              top: 52,
              child: SizedBox(
                width: 0,
                height: 0,
                child: Stack(
                  clipBehavior: Clip.none,
                  children: [
                    for (final o in const [Offset(-50, -50), Offset(50, -50), Offset(-55, 25), Offset(55, 25), Offset(0, -65), Offset(0, 55)])
                      Positioned(
                        left: o.dx * popT - 6,
                        top: o.dy * popT - 6,
                        child: Opacity(
                          opacity: 1 - popT,
                          child: Transform.scale(
                            scale: 1 - popT,
                            child: Container(width: 12, height: 12, decoration: BoxDecoration(color: balloon.color, shape: BoxShape.circle)),
                          ),
                        ),
                      ),
                  ],
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class _KnotPainter extends CustomPainter {
  const _KnotPainter(this.color);
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final path = Path()
      ..moveTo(0, 0)
      ..lineTo(size.width, 0)
      ..lineTo(size.width / 2, size.height)
      ..close();
    canvas.drawPath(path, Paint()..color = color);
  }

  @override
  bool shouldRepaint(_KnotPainter old) => old.color != color;
}

class _StringPainter extends CustomPainter {
  const _StringPainter();

  @override
  void paint(Canvas canvas, Size size) {
    final path = Path()
      ..moveTo(7, 0)
      ..cubicTo(3, size.height * 0.33, 11, size.height * 0.67, 7, size.height);
    canvas.drawPath(
      path,
      Paint()
        ..color = Colors.white.withValues(alpha: 0.75)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.5
        ..strokeCap = StrokeCap.round,
    );
  }

  @override
  bool shouldRepaint(_StringPainter old) => false;
}

/// Sun glow and drifting clouds behind the balloons.
class _Sky extends StatefulWidget {
  const _Sky();

  @override
  State<_Sky> createState() => _SkyState();
}

class _SkyState extends State<_Sky> with SingleTickerProviderStateMixin {
  late final _c = AnimationController(vsync: this, duration: const Duration(seconds: 180))..repeat();

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(builder: (_, c) {
      Widget cloud(double w, double h, double top, double period, double offset) => AnimatedBuilder(
            animation: _c,
            builder: (_, _) {
              final t = ((_c.value * 180 / period) + offset) % 1;
              return Positioned(
                top: c.maxHeight * top,
                left: -220 + 1020 * t,
                child: Container(
                  width: w,
                  height: h,
                  decoration: BoxDecoration(
                    color: Colors.white.withValues(alpha: 0.65),
                    borderRadius: BorderRadius.circular(100),
                    boxShadow: [BoxShadow(color: Colors.white.withValues(alpha: 0.65), blurRadius: 2, spreadRadius: h * 0.2)],
                  ),
                ),
              );
            },
          );
      return Stack(
        children: [
          Positioned(
            top: -60,
            right: -60,
            child: Container(
              width: 220,
              height: 220,
              decoration: const BoxDecoration(
                shape: BoxShape.circle,
                gradient: RadialGradient(colors: [Color(0x73FDE047), Color(0x00FDE047)], stops: [0, 0.7]),
              ),
            ),
          ),
          cloud(130, 44, 0.18, 32, 0),
          cloud(190, 54, 0.42, 45, 12 / 45),
          cloud(110, 38, 0.68, 36, 6 / 36),
        ],
      );
    });
  }
}

class _CriticalPulse extends StatefulWidget {
  const _CriticalPulse({required this.child, required this.active});
  final Widget child;
  final bool active;

  @override
  State<_CriticalPulse> createState() => _CriticalPulseState();
}

class _CriticalPulseState extends State<_CriticalPulse> with SingleTickerProviderStateMixin {
  late final _c = AnimationController(vsync: this, duration: const Duration(milliseconds: 600))..repeat(reverse: true);

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (!widget.active) return widget.child;
    return ScaleTransition(scale: Tween(begin: 1.0, end: 1.05).animate(_c), child: widget.child);
  }
}
