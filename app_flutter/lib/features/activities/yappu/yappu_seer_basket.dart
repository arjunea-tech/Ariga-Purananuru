import 'dart:async';
import 'dart:math' as math;

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/audio/sfx.dart';
import '../../../core/utils/json.dart';
import '../../../shared/ui/bs.dart';
import '../../learning/data/learning_repository.dart';
import '../activity_kit.dart';
import 'yappu_common.dart';
import 'yappu_seer_data.dart';

class _Falling {
  _Falling(this.seer, this.word, this.hint);

  final Seer seer;
  final String word;
  final String hint;
  double y = 0;
  bool caught = false;
  String? basket;
}

const _baskets = [
  (id: 'மாச்சீர்', color: Color(0xFF10B981)),
  (id: 'விளச்சீர்', color: Color(0xFF3B82F6)),
  (id: 'காய்ச்சீர்', color: Color(0xFFF59E0B)),
  (id: 'கனிச்சீர்', color: Color(0xFFEF4444)),
];

String _expected(Seer s) {
  if (s.name.endsWith('மா')) return 'மாச்சீர்';
  if (s.name.endsWith('விளம்')) return 'விளச்சீர்';
  if (s.name.endsWith('காய்')) return 'காய்ச்சீர்';
  if (s.name.endsWith('கனி')) return 'கனிச்சீர்';
  return 'மாச்சீர்';
}

/// `app-yappu-seer-basket`: tap the right basket before the word hits the grass.
class YappuSeerBasketActivity extends ConsumerStatefulWidget {
  const YappuSeerBasketActivity({super.key, required this.activity, required this.onAnswered});

  final Map<String, dynamic> activity;
  final OnAnswered onAnswered;

  @override
  ConsumerState<YappuSeerBasketActivity> createState() => _YappuSeerBasketActivityState();
}

class _YappuSeerBasketActivityState extends ConsumerState<YappuSeerBasketActivity> {
  final _rand = math.Random();
  Map<String, dynamic>? _bank;
  int _level = 0;
  int _score = 0;
  int _total = 0;
  int _lives = 3;
  bool _over = false;
  bool _won = false;
  int _wrongTick = 0;
  String? _plusOne;
  _Falling? _item;
  Timer? _loop;
  double _speed = 0.4;

  @override
  void initState() {
    super.initState();
    ref.read(yappuSeerWordsProvider.future).then((b) => b, onError: (_) => <String, dynamic>{}).then((b) {
      if (!mounted) return;
      _bank = b;
      _init();
    });
  }

  @override
  void didUpdateWidget(YappuSeerBasketActivity old) {
    super.didUpdateWidget(old);
    if (!identical(old.activity, widget.activity) && _bank != null) _init();
  }

  @override
  void dispose() {
    _loop?.cancel();
    super.dispose();
  }

  void _init() {
    _loop?.cancel();
    final raw = widget.activity['level'];
    setState(() {
      _level = raw == null || raw == '' ? 0 : (asIntOrNull(raw) ?? 0);
      _score = _total = 0;
      _lives = 3;
      _over = _won = false;
      _speed = 0.4;
      _spawn();
    });
    _loop = Timer.periodic(const Duration(milliseconds: 30), (_) => _tick());
  }

  List<Seer> get _pool {
    final d = seersData(widget.activity);
    if (_level == 1 || _level == 2) return d.seers2;
    if (_level == 3) return d.seers3;
    return d.all;
  }

  List<({String id, Color color})> get _visible {
    if (_level == 1 || _level == 2) return _baskets.where((b) => b.id == 'மாச்சீர்' || b.id == 'விளச்சீர்').toList();
    if (_level == 3) return _baskets.where((b) => b.id == 'காய்ச்சீர்' || b.id == 'கனிச்சீர்').toList();
    return _baskets;
  }

  void _spawn() {
    final pool = _pool;
    if (pool.isEmpty) return;
    final q = pool[_rand.nextInt(pool.length)];
    final words = seerWords(_bank ?? const {}, q.name);
    if (words.isEmpty) return;
    final w = words[_rand.nextInt(words.length)];
    _item = _Falling(q, w.word, w.hint);
  }

  void _tick() {
    final item = _item;
    if (!mounted || item == null || item.caught || _over) return;
    final y = item.y + _speed;
    if (y >= 100) {
      _missed();
    } else {
      setState(() => item.y = y);
    }
  }

  void _missed() {
    Sfx.error();
    setState(() {
      _lives--;
      _total++;
      _wrongTick++;
      if (_lives <= 0) {
        _end(false);
      } else {
        _spawn();
      }
    });
  }

  void _after(int ms, VoidCallback fn) => Future.delayed(Duration(milliseconds: ms), () {
    if (mounted) setState(fn);
  });

  void _catch(String basket) {
    final item = _item;
    if (item == null || item.caught || _over) return;
    setState(() {
      item.caught = true;
      item.basket = basket;
      _total++;
    });
    if (basket == _expected(item.seer)) {
      Sfx.success();
      setState(() {
        _score++;
        _plusOne = basket;
        _speed = math.min(_speed + 0.15, 1.5);
      });
      _after(800, () => _plusOne = null);
      if (_score >= 10) {
        _after(800, () => _end(true));
      } else {
        _after(600, _spawn);
      }
    } else {
      Sfx.error();
      setState(() {
        _lives--;
        _wrongTick++;
      });
      _after(800, _lives <= 0 ? () => _end(false) : _spawn);
    }
  }

  void _end(bool won) {
    _loop?.cancel();
    _over = true;
    _won = won;
    _item = null;
    widget.onAnswered({'isCorrect': won, 'score': _score, 'total': _total});
  }

  @override
  Widget build(BuildContext context) {
    return Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 800),
        child: Padding(
          padding: const EdgeInsets.all(8),
          child: Column(
            children: [
              Wrap(
                alignment: WrapAlignment.center,
                spacing: 8,
                runSpacing: 8,
                children: [
                  const Badge2('🧺 சீர் கூடை (Seer Sorting Basket)', color: Color(0xFFFEF3C7), textColor: Color(0xFFD97706), fontSize: 13),
                  _outlined(Badge2('⭐ Score: $_score / 10', color: Bs.light, textColor: Bs.dark, fontSize: 13), Bs.border),
                  _outlined(Badge2('❤️ Lives: $_lives', color: Bs.dangerSubtle, textColor: Bs.danger, fontSize: 13), const Color(0xFFF1AEB5)),
                ],
              ),
              const SizedBox(height: 10),
              Expanded(child: _over ? _endScreen() : _playArea()),
            ],
          ),
        ),
      ),
    );
  }

  Widget _outlined(Widget child, Color border) => Container(
    decoration: BoxDecoration(border: Border.all(color: border), borderRadius: BorderRadius.circular(999), boxShadow: shadowSm),
    child: child,
  );

  Widget _endScreen() {
    return FadeIn(
      child: Container(
        width: double.infinity,
        margin: const EdgeInsets.only(top: 12),
        padding: const EdgeInsets.all(24),
        decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(32), border: Border.all(color: Bs.light, width: 2), boxShadow: shadowSm),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Floating(child: Icon(_won ? Icons.emoji_events : Icons.sentiment_dissatisfied, size: 80, color: _won ? Bs.warning : Bs.danger)),
            const SizedBox(height: 16),
            Text(
              _won ? 'அற்புதம்! (Awesome!)' : 'முயற்சி செய்! (Try Again!)',
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 28, fontWeight: FontWeight.w800, color: _won ? Bs.success : Bs.danger),
            ),
            const SizedBox(height: 8),
            Text(_won ? 'You successfully sorted all the Seers!' : 'You ran out of lives.', textAlign: TextAlign.center, style: const TextStyle(color: Bs.secondary, fontSize: 18)),
            const SizedBox(height: 24),
            GameButton(label: 'மீண்டும் விளையாடு (Play Again)', icon: Icons.refresh, padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 10), onTap: _init),
          ],
        ),
      ),
    );
  }

  Widget _playArea() {
    final item = _item;
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(8),
      decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(32), border: Border.all(color: Bs.light, width: 2), boxShadow: shadowSm),
      clipBehavior: Clip.antiAlias,
      child: Column(
        children: [
          Expanded(
            child: Shake(
              trigger: _wrongTick,
              distance: 4,
              duration: const Duration(milliseconds: 500),
              child: ClipRRect(
                borderRadius: BorderRadius.circular(16),
                child: LayoutBuilder(
                  builder: (context, box) {
                    return Stack(
                      children: [
                        const Positioned.fill(
                          child: DecoratedBox(
                            decoration: BoxDecoration(
                              gradient: LinearGradient(
                                colors: [Color(0xFF38BDF8), Color(0xFF60A5FA), Color(0xFF93C5FD)],
                                stops: [0, 0.7, 1],
                                begin: Alignment.topCenter,
                                end: Alignment.bottomCenter,
                              ),
                            ),
                          ),
                        ),
                        Positioned(
                          left: 0,
                          right: 0,
                          bottom: 0,
                          height: box.maxHeight * 0.25,
                          child: Container(
                            decoration: const BoxDecoration(
                              gradient: LinearGradient(
                                colors: [Color(0xFF4ADE80), Color(0xFF16A34A), Color(0xFF15803D)],
                                stops: [0, 0.1, 1],
                                begin: Alignment.topCenter,
                                end: Alignment.bottomCenter,
                              ),
                              border: Border(top: BorderSide(color: Color(0xFF22C55E), width: 4)),
                              borderRadius: BorderRadius.vertical(top: Radius.elliptical(400, 20)),
                            ),
                          ),
                        ),
                        _Cloud(top: box.maxHeight * 0.1, width: box.maxWidth, size: 64, opacity: 0.7, seconds: 25, startAt: 0),
                        _Cloud(top: box.maxHeight * 0.3, width: box.maxWidth, size: 80, opacity: 0.5, seconds: 35, startAt: 15 / 35),
                        if (item != null)
                          Positioned(
                            top: (item.y / 100) * box.maxHeight,
                            left: 0,
                            right: 0,
                            child: Center(
                              child: AnimatedScale(
                                duration: const Duration(milliseconds: 300),
                                scale: item.caught ? 0.1 : 1,
                                child: AnimatedOpacity(
                                  duration: const Duration(milliseconds: 300),
                                  opacity: item.caught ? 0 : 1,
                                  child: _Wobble(child: _fallingCard(item)),
                                ),
                              ),
                            ),
                          ),
                      ],
                    );
                  },
                ),
              ),
            ),
          ),
          Container(
            padding: const EdgeInsets.only(top: 8, bottom: 12),
            decoration: const BoxDecoration(
              gradient: LinearGradient(colors: [Color(0x66FFFFFF), Color(0xE6FFFFFF)], begin: Alignment.topCenter, end: Alignment.bottomCenter),
            ),
            child: Column(
              children: [
                const Text(
                  'Catch the fruit by tapping the correct basket!',
                  textAlign: TextAlign.center,
                  style: TextStyle(color: Bs.dark, fontWeight: FontWeight.w800, fontSize: 17.6, shadows: [Shadow(color: Color(0xCCFFFFFF), blurRadius: 3, offset: Offset(0, 1))]),
                ),
                const SizedBox(height: 8),
                Row(children: [for (final b in _visible) Expanded(child: _basket(b.id, b.color))]),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _fallingCard(_Falling item) {
    return Container(
      constraints: const BoxConstraints(minWidth: 120),
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      decoration: BoxDecoration(
        color: const Color(0xF2FFFFFF),
        border: Border.all(color: Colors.white, width: 4),
        borderRadius: BorderRadius.circular(40),
        boxShadow: const [BoxShadow(color: Color(0x26000000), blurRadius: 20, offset: Offset(0, 10))],
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Floating(child: Text(item.seer.fruit, style: const TextStyle(fontSize: 46, height: 1.1, shadows: [Shadow(color: Color(0x33000000), blurRadius: 6, offset: Offset(0, 4))]))),
          Text(item.word, style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w800, color: Bs.slate800)),
          Text(item.hint, style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: Bs.muted)),
        ],
      ),
    );
  }

  Widget _basket(String id, Color color) {
    final active = _item?.basket == id;
    final small = MediaQuery.sizeOf(context).width < 576;
    final w = small ? 60.0 : 80.0;
    final h = small ? 55.0 : 70.0;
    return Stack(
      clipBehavior: Clip.none,
      alignment: Alignment.topCenter,
      children: [
        _BasketButton(
          onTap: () => _catch(id),
          active: active,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              SizedBox(
                width: w,
                height: h,
                child: Stack(
                  clipBehavior: Clip.none,
                  children: [
                    Positioned.fill(
                      child: Container(
                        decoration: BoxDecoration(
                          borderRadius: const BorderRadius.vertical(top: Radius.circular(20), bottom: Radius.circular(40)),
                          boxShadow: const [BoxShadow(color: Color(0x33000000), blurRadius: 15, offset: Offset(0, 10))],
                          gradient: LinearGradient(colors: [color, Color.lerp(color, Colors.black, 0.3)!], begin: Alignment.topCenter, end: Alignment.bottomCenter),
                        ),
                      ),
                    ),
                    Positioned(
                      top: -10,
                      left: -w * 0.05,
                      width: w * 1.1,
                      height: 20,
                      child: Container(
                        decoration: BoxDecoration(
                          color: Colors.white.withValues(alpha: 0.3),
                          borderRadius: const BorderRadius.all(Radius.elliptical(100, 20)),
                          border: Border.all(color: Colors.black.withValues(alpha: 0.15), width: 4),
                        ),
                      ),
                    ),
                    Positioned(
                      top: -4,
                      left: w * 0.02,
                      width: w * 0.96,
                      height: 18,
                      child: Container(decoration: BoxDecoration(color: Colors.black.withValues(alpha: 0.35), borderRadius: const BorderRadius.all(Radius.elliptical(100, 18)))),
                    ),
                    Positioned(
                      top: small ? -5 : -10,
                      left: 0,
                      right: 0,
                      child: Icon(Icons.shopping_basket, color: Colors.white, size: small ? 24 : 32, shadows: const [Shadow(color: Color(0x66000000), blurRadius: 4, offset: Offset(0, 4))]),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 8),
              Container(
                padding: EdgeInsets.symmetric(horizontal: small ? 6 : 12, vertical: 4),
                decoration: BoxDecoration(color: const Color(0xE6FFFFFF), border: Border.all(color: color, width: 2), borderRadius: BorderRadius.circular(999), boxShadow: shadowSm),
                child: Text(id, maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(color: color, fontWeight: FontWeight.w700, fontSize: small ? 10.4 : 14)),
              ),
            ],
          ),
        ),
        if (_plusOne == id) const Positioned(top: -20, child: _PlusOne()),
      ],
    );
  }
}

/// `.basket-btn`: squashes the basket while pressed or just used.
class _BasketButton extends StatefulWidget {
  const _BasketButton({required this.child, required this.onTap, required this.active});

  final Widget child;
  final VoidCallback onTap;
  final bool active;

  @override
  State<_BasketButton> createState() => _BasketButtonState();
}

class _BasketButtonState extends State<_BasketButton> {
  bool _down = false;

  @override
  Widget build(BuildContext context) {
    final squash = _down || widget.active;
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTapDown: (_) => setState(() => _down = true),
      onTapUp: (_) => setState(() => _down = false),
      onTapCancel: () => setState(() => _down = false),
      onTap: widget.onTap,
      child: Padding(
        padding: const EdgeInsets.only(top: 20, left: 4, right: 4),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 150),
          transformAlignment: Alignment.bottomCenter,
          transform: squash ? (Matrix4.identity()..translateByDouble(0, 10, 0, 1)..scaleByDouble(1, 0.85, 1, 1)) : Matrix4.identity(),
          child: widget.child,
        ),
      ),
    );
  }
}

class _PlusOne extends StatelessWidget {
  const _PlusOne();

  @override
  Widget build(BuildContext context) {
    return IgnorePointer(
      child: TweenAnimationBuilder<double>(
        tween: Tween(begin: 0, end: 1),
        duration: const Duration(milliseconds: 800),
        builder: (context, t, child) {
          final opacity = t < 0.2 ? t / 0.2 : (t > 0.8 ? (1 - t) / 0.2 : 1.0);
          final dy = t < 0.2 ? 10 - t / 0.2 * 20 : (t < 0.8 ? -10 - (t - 0.2) / 0.6 * 20 : -30 - (t - 0.8) / 0.2 * 10);
          final scale = t < 0.2 ? 0.5 + t / 0.2 * 0.7 : (t < 0.8 ? 1.2 - (t - 0.2) / 0.6 * 0.2 : 1.0);
          return Opacity(opacity: opacity.clamp(0, 1), child: Transform.translate(offset: Offset(0, dy), child: Transform.scale(scale: scale, child: child)));
        },
        child: const Text(
          '+1 ⭐',
          style: TextStyle(
            fontSize: 24,
            fontWeight: FontWeight.w900,
            color: Color(0xFFFBBF24),
            shadows: [Shadow(color: Color(0x4D000000), blurRadius: 4, offset: Offset(0, 2)), Shadow(color: Color(0xFFF59E0B), blurRadius: 10)],
          ),
        ),
      ),
    );
  }
}

/// Gentle ±6° pendulum (`.wobble`).
class _Wobble extends StatefulWidget {
  const _Wobble({required this.child});

  final Widget child;

  @override
  State<_Wobble> createState() => _WobbleState();
}

class _WobbleState extends State<_Wobble> with SingleTickerProviderStateMixin {
  late final _c = AnimationController(vsync: this, duration: const Duration(milliseconds: 2500))..repeat();

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _c,
      builder: (context, child) => Transform.rotate(
        alignment: Alignment.topCenter,
        angle: -math.cos(_c.value * 2 * math.pi) * 6 * math.pi / 180,
        child: child,
      ),
      child: widget.child,
    );
  }
}

/// A ☁️ drifting left-to-right forever.
class _Cloud extends StatefulWidget {
  const _Cloud({required this.top, required this.width, required this.size, required this.opacity, required this.seconds, required this.startAt});

  final double top;
  final double width;
  final double size;
  final double opacity;
  final int seconds;
  final double startAt;

  @override
  State<_Cloud> createState() => _CloudState();
}

class _CloudState extends State<_Cloud> with SingleTickerProviderStateMixin {
  late final _c = AnimationController(vsync: this, duration: Duration(seconds: widget.seconds), value: widget.startAt)..repeat();

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _c,
      builder: (context, child) => Positioned(top: widget.top, left: -widget.width * 0.2 + _c.value * widget.width * 1.4, child: child!),
      child: IgnorePointer(child: Opacity(opacity: widget.opacity, child: Text('☁️', style: TextStyle(fontSize: widget.size)))),
    );
  }
}
