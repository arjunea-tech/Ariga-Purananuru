import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../../../core/config/env.dart';
import '../../../core/tamil/tamil_nlp.dart';
import '../../../core/utils/json.dart';
import '../../../shared/ui/bs.dart';
import '../activity_kit.dart';

class _Item {
  const _Item(this.id, this.text, this.index, [this.image = '']);
  final String id;
  final String text;
  final int index;
  final String image;
}

class _Pair {
  const _Pair(this.left, this.right, this.color);
  final String left;
  final String right;
  final int color;
}

const _pairColors = [Color(0xFF3B82F6), Color(0xFF10B981), Color(0xFFF59E0B), Color(0xFFEC4899), Color(0xFF8B5CF6), Color(0xFF14B8A6)];

/// `app-activity-match` with its standard and cloud boards. Pairs match by
/// index, by text, or (for asai formulas such as "நேர்+நிரை") by analysing the word.
class MatchActivity extends ActivityWidget {
  const MatchActivity({super.key, required super.activity, required super.onAnswered});

  @override
  State<MatchActivity> createState() => _MatchActivityState();
}

class _MatchActivityState extends State<MatchActivity> {
  List<_Item> _left = [];
  List<_Item> _right = [];
  String? _selLeft;
  String? _selRight;
  String? _shakeLeft;
  String? _shakeRight;
  List<_Pair> _matched = [];
  bool _complete = false;
  Timer? _shakeTimer;

  List<Map<String, dynamic>> get _pairs => asMapList(widget.activity['pairs']);
  bool get _cloud => widget.activity['theme'] == 'cloud';
  bool get _allowDrag => widget.activity['allowDragDrop'] != false;
  bool get _allowClick => widget.activity['allowClickMatch'] != false;
  bool get _audio => widget.activity['enableAudio'] == true;

  @override
  void initState() {
    super.initState();
    _init();
  }

  @override
  void dispose() {
    _shakeTimer?.cancel();
    super.dispose();
  }

  void _init() {
    final pairs = _pairs;
    _left = [for (final (i, p) in pairs.indexed) _Item('left-$i', str(p['left']), i)];
    final right = [for (final (i, p) in pairs.indexed) _Item('right-$i', str(p['right']), i, str(p['rightImage']))];
    var sh = shuffled(right);
    if (right.length > 1) {
      var attempts = 0;
      while (attempts < 100 && sh.indexed.any((e) => e.$2.index == e.$1)) {
        sh = shuffled(right);
        attempts++;
      }
    }
    _right = sh;
    _matched = [];
    _selLeft = null;
    _selRight = null;
    _complete = false;
  }

  bool _isMatched(String id) => _matched.any((p) => p.left == id || p.right == id);
  int? _colorOf(String id) => _matched.where((p) => p.left == id || p.right == id).firstOrNull?.color;

  void _speak(String text) => Speech.speak(text, lang: 'ta-IN', rate: 0.9);

  void _selectLeft(_Item item) {
    if (_isMatched(item.id) || _complete) return;
    if (_audio) _speak(item.text);
    if (_allowClick) {
      setState(() => _selLeft = item.id);
      _check();
    }
  }

  void _selectRight(_Item item) {
    if (_isMatched(item.id) || _complete) return;
    if (_allowClick) {
      setState(() => _selRight = item.id);
      _check();
    }
  }

  void _drop(String leftId, _Item target) {
    if (!_allowDrag || _complete || _isMatched(target.id)) return;
    setState(() {
      _selLeft = leftId;
      _selRight = target.id;
    });
    _check();
  }

  void _check() {
    final l = _left.where((i) => i.id == _selLeft).firstOrNull;
    final r = _right.where((i) => i.id == _selRight).firstOrNull;
    if (l == null || r == null) return;

    final expected = str(_pairs[l.index]['right']);
    var ok = l.index == r.index || (expected.isNotEmpty && r.text.trim() == expected.trim());
    if (!ok) {
      bool isFormula(String t) => t.contains('நேர்') || t.contains('நிரை');
      String clean(String t) => t.replaceAll(RegExp(r'\s+'), '');
      String calc(String word) => TamilNlp.identifyAsai(word).map((a) => a.type).join('+');
      final lt = l.text.trim();
      final rt = r.text.trim();
      if (isFormula(lt) && !isFormula(rt)) {
        ok = clean(lt) == clean(calc(rt));
      } else if (!isFormula(lt) && isFormula(rt)) {
        ok = clean(rt) == clean(calc(lt));
      }
    }

    if (ok) {
      setState(() {
        _matched = [..._matched, _Pair(l.id, r.id, _matched.length % _pairColors.length)];
        _selLeft = null;
        _selRight = null;
        if (_matched.length == _pairs.length) _complete = true;
      });
      if (_complete) widget.onAnswered({'isCorrect': true});
    } else {
      setState(() {
        _shakeLeft = l.id;
        _shakeRight = r.id;
      });
      _shakeTimer?.cancel();
      _shakeTimer = Timer(const Duration(milliseconds: 1200), () {
        if (!mounted) return;
        setState(() {
          _shakeLeft = null;
          _shakeRight = null;
          _selLeft = null;
          _selRight = null;
        });
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final explanation = str(widget.activity['explanation']);
    return Padding(
      padding: const EdgeInsets.only(top: 4, bottom: 8),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Align(
            alignment: Alignment.centerRight,
            child: OutlinedButton.icon(
              onPressed: () => setState(_init),
              style: OutlinedButton.styleFrom(
                backgroundColor: Colors.white,
                foregroundColor: Bs.secondary,
                shape: const StadiumBorder(),
                visualDensity: VisualDensity.compact,
              ),
              icon: const Icon(Icons.replay, size: 16),
              label: const Text('Reset', style: TextStyle(fontWeight: FontWeight.w800)),
            ),
          ),
          const SizedBox(height: 8),
          _cloud ? _cloudBoard() : _standardBoard(),
          if (_matched.isNotEmpty) _matchesMade(),
          Align(
            alignment: Alignment.centerLeft,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 8),
              child: Text(
                'PAIRS MATCHED: ${_matched.length} / ${_pairs.length}',
                style: const TextStyle(fontWeight: FontWeight.w800, color: Bs.secondary, fontSize: 12.8, letterSpacing: 0.6),
              ),
            ),
          ),
          if (_complete && explanation.isNotEmpty) ExplanationBox(explanation),
        ],
      ),
    );
  }

  Widget _rightContent(_Item item, {double imageHeight = 80}) {
    if (item.image.isNotEmpty) {
      return ClipRRect(
        borderRadius: BorderRadius.circular(6),
        child: Image.network(Env.resolveFileUrl(item.image), height: imageHeight, fit: BoxFit.contain),
      );
    }
    return Text(item.text, textAlign: TextAlign.center, style: const TextStyle(fontWeight: FontWeight.w800));
  }

  Widget _draggableLeft(_Item item, Widget child) {
    if (!_allowDrag || _isMatched(item.id) || _complete) return child;
    return LongPressDraggable<String>(
      data: item.id,
      delay: const Duration(milliseconds: 120),
      onDragStarted: () {
        if (_audio) _speak(item.text);
        setState(() => _selLeft = item.id);
      },
      feedback: Material(color: Colors.transparent, child: Opacity(opacity: 0.9, child: child)),
      childWhenDragging: Opacity(opacity: 0.4, child: child),
      child: child,
    );
  }

  Widget _dropTarget(_Item item, Widget Function(bool hovering) builder) {
    return DragTarget<String>(
      onWillAcceptWithDetails: (d) => _allowDrag && !_isMatched(item.id) && d.data.startsWith('left-'),
      onAcceptWithDetails: (d) => _drop(d.data, item),
      builder: (_, candidates, _) => builder(candidates.isNotEmpty),
    );
  }

  // ---- Standard board ------------------------------------------------------------

  Widget _standardBoard() {
    const header = TextStyle(fontSize: 12.8, fontWeight: FontWeight.w800, color: Bs.secondary, letterSpacing: 1);
    Widget column(String title, List<Widget> children) => Expanded(
          child: Column(
            children: [
              Container(
                width: double.infinity,
                padding: const EdgeInsets.only(bottom: 8),
                margin: const EdgeInsets.only(bottom: 16),
                decoration: BoxDecoration(border: Border(bottom: BorderSide(color: Bs.secondary.withValues(alpha: 0.1)))),
                child: Text(title, textAlign: TextAlign.center, style: header),
              ),
              for (final c in children) Padding(padding: const EdgeInsets.only(bottom: 16), child: c),
            ],
          ),
        );

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(color: Bs.light, borderRadius: BorderRadius.circular(16), border: Border.all(color: Bs.border)),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          column('LEFT COLUMN', [
            for (final item in _left)
              _draggableLeft(
                item,
                _standardCard(
                  item.id,
                  selected: _selLeft == item.id,
                  onTap: () => _selectLeft(item),
                  child: Row(
                    children: [
                      if (_audio && !_isMatched(item.id))
                        GestureDetector(
                          onTap: () => _speak(item.text),
                          child: const Padding(padding: EdgeInsets.only(right: 6), child: Icon(Icons.volume_up, color: Bs.primary, size: 18)),
                        ),
                      Expanded(child: Text(item.text, style: const TextStyle(fontWeight: FontWeight.w800))),
                    ],
                  ),
                ),
              ),
          ]),
          const SizedBox(width: 12),
          column('RIGHT COLUMN', [
            for (final item in _right)
              _dropTarget(
                item,
                (hover) => _standardCard(
                  item.id,
                  selected: _selRight == item.id || hover,
                  onTap: () => _selectRight(item),
                  child: Center(child: _rightContent(item)),
                ),
              ),
          ]),
        ],
      ),
    );
  }

  Widget _standardCard(String id, {required bool selected, required VoidCallback onTap, required Widget child}) {
    final matched = _isMatched(id);
    final color = _colorOf(id);
    final shaking = _shakeLeft == id || _shakeRight == id;
    final border = shaking
        ? const Color(0xFFEF4444)
        : color != null
            ? _pairColors[color]
            : selected
                ? const Color(0xFF3B82F6)
                : const Color(0xFFE2E8F0);
    final bg = shaking
        ? const Color(0x1AEF4444)
        : color != null
            ? _pairColors[color].withValues(alpha: 0.12)
            : selected
                ? const Color(0x0D3B82F6)
                : Colors.white;

    return Shake(
      trigger: shaking ? id : null,
      child: GestureDetector(
        onTap: onTap,
        child: Opacity(
          opacity: matched ? 0.7 : 1,
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 200),
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: bg,
              borderRadius: BorderRadius.circular(8),
              border: Border.all(color: border, width: 1.5),
              boxShadow: selected && !matched ? const [BoxShadow(color: Color(0x263B82F6), spreadRadius: 3)] : null,
            ),
            child: Row(
              children: [
                Expanded(child: child),
                if (matched) const Padding(padding: EdgeInsets.only(left: 4), child: Icon(Icons.check_circle, color: Bs.success, size: 20)),
              ],
            ),
          ),
        ),
      ),
    );
  }

  // ---- Cloud board ---------------------------------------------------------------

  Widget _cloudBoard() {
    final leftOpen = _left.where((i) => !_isMatched(i.id)).toList();
    final rightOpen = _right.where((i) => !_isMatched(i.id)).toList();

    Widget allDone(String text) => FadeIn(
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 16),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                const Icon(Icons.cloud_done, color: Bs.success, size: 20),
                const SizedBox(width: 6),
                Flexible(child: Text(text, style: const TextStyle(color: Bs.success, fontWeight: FontWeight.w800, fontSize: 13))),
              ],
            ),
          ),
        );

    return Container(
      constraints: const BoxConstraints(minHeight: 320),
      padding: const EdgeInsets.all(8),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            child: Wrap(
              alignment: WrapAlignment.center,
              spacing: 24,
              children: [
                for (final (i, item) in leftOpen.indexed)
                  _draggableLeft(
                    item,
                    _cloudBubble(
                      item.id,
                      phase: i,
                      selected: _selLeft == item.id,
                      onTap: () => _selectLeft(item),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Flexible(child: Text(item.text, textAlign: TextAlign.center, style: const TextStyle(fontWeight: FontWeight.w800))),
                          if (_audio)
                            GestureDetector(
                              onTap: () => _speak(item.text),
                              child: const Padding(padding: EdgeInsets.only(left: 6), child: Icon(Icons.volume_up, color: Bs.primary, size: 18)),
                            ),
                        ],
                      ),
                    ),
                  ),
                if (leftOpen.isEmpty) allDone('All words matched!'),
              ],
            ),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Wrap(
              alignment: WrapAlignment.center,
              spacing: 24,
              children: [
                for (final (i, item) in rightOpen.indexed)
                  _dropTarget(
                    item,
                    (hover) => _cloudBubble(
                      item.id,
                      phase: i + 1,
                      selected: _selRight == item.id || hover,
                      onTap: () => _selectRight(item),
                      child: _rightContent(item, imageHeight: 60),
                    ),
                  ),
                if (rightOpen.isEmpty) allDone('All matched!'),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _cloudBubble(String id, {required int phase, required bool selected, required VoidCallback onTap, required Widget child}) {
    final shaking = _shakeLeft == id || _shakeRight == id;
    final outline = shaking ? const Color(0xFFEF4444) : (selected ? const Color(0xFFF59E0B) : const Color(0xFF3B82F6));
    return Padding(
      padding: const EdgeInsets.only(top: 32),
      child: Shake(
        trigger: shaking ? id : null,
        child: _Bob(
          delay: Duration(milliseconds: 400 * phase),
          child: GestureDetector(
            onTap: onTap,
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 250),
              constraints: const BoxConstraints(minWidth: 140, minHeight: 64),
              padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 16),
              decoration: BoxDecoration(
                color: shaking ? const Color(0xFFFEE2E2) : (selected ? const Color(0xFFFEF3C7) : Colors.white),
                borderRadius: BorderRadius.circular(48),
                border: Border.all(color: outline, width: 3),
                boxShadow: const [BoxShadow(color: Color(0x26000000), blurRadius: 10, offset: Offset(0, 8))],
              ),
              child: DefaultTextStyle.merge(
                style: TextStyle(color: selected ? const Color(0xFFB45309) : const Color(0xFF1E293B)),
                child: Center(widthFactor: 1, child: child),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _matchesMade() {
    String textOf(String id, List<_Item> items) => items.where((i) => i.id == id).firstOrNull?.text ?? '';
    return FadeIn(
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 16, horizontal: 8),
        child: Column(
          children: [
            const Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(Icons.auto_awesome, color: Bs.warning, size: 16),
                SizedBox(width: 6),
                Text('MATCHES MADE', style: TextStyle(color: Bs.secondary, fontWeight: FontWeight.w800, fontSize: 14, letterSpacing: 0.7)),
              ],
            ),
            const SizedBox(height: 12),
            Wrap(
              alignment: WrapAlignment.center,
              spacing: 12,
              runSpacing: 12,
              children: [
                for (final p in _matched)
                  FadeIn(
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 8),
                      decoration: BoxDecoration(
                        color: _pairColors[p.color].withValues(alpha: 0.12),
                        borderRadius: BorderRadius.circular(999),
                        border: Border.all(color: _pairColors[p.color], width: 1.5),
                        boxShadow: shadowSm,
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(textOf(p.left, _left), style: const TextStyle(fontWeight: FontWeight.w800)),
                          const Padding(padding: EdgeInsets.symmetric(horizontal: 12), child: Icon(Icons.swap_horiz, color: Bs.muted, size: 16)),
                          () {
                            final r = _right.firstWhere((i) => i.id == p.right);
                            return r.image.isNotEmpty
                                ? Image.network(Env.resolveFileUrl(r.image), height: 28, fit: BoxFit.contain)
                                : Text(r.text, style: const TextStyle(fontWeight: FontWeight.w800));
                          }(),
                        ],
                      ),
                    ),
                  ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

/// `floatItem`: a gentle 8 px bob, started with a per-item delay.
class _Bob extends StatefulWidget {
  const _Bob({required this.child, required this.delay});
  final Widget child;
  final Duration delay;

  @override
  State<_Bob> createState() => _BobState();
}

class _BobState extends State<_Bob> with SingleTickerProviderStateMixin {
  late final _c = AnimationController(vsync: this, duration: const Duration(milliseconds: 3500));

  @override
  void initState() {
    super.initState();
    Future.delayed(widget.delay, () {
      if (mounted) _c.repeat(reverse: true);
    });
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
        animation: _c,
        builder: (_, child) => Transform.translate(offset: Offset(0, -8 * Curves.easeInOut.transform(_c.value)), child: child),
        child: widget.child,
      );
}
