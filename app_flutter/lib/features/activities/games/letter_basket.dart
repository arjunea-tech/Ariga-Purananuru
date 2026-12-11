import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../../../core/utils/json.dart';
import '../../../shared/ui/bs.dart';
import '../activity_kit.dart';

class _Letter {
  const _Letter(this.id, this.text, this.category);
  final String id;
  final String text;
  final String category;
}

const _categories = ['குறில்', 'நெடில்', 'மெய் / ஒற்று'];

/// `app-activity-letter-basket`: sort letters into the kuril / nedil / mei baskets,
/// by tapping a letter then a basket, or by dragging.
class LetterBasketActivity extends ActivityWidget {
  const LetterBasketActivity({super.key, required super.activity, required super.onAnswered});

  @override
  State<LetterBasketActivity> createState() => _LetterBasketActivityState();
}

class _LetterBasketActivityState extends State<LetterBasketActivity> {
  List<_Letter> _cloud = [];
  final Map<String, List<_Letter>> _placed = {for (final c in _categories) c: []};
  _Letter? _selected;
  bool _complete = false;
  String? _shake;
  Timer? _shakeTimer;

  @override
  void initState() {
    super.initState();
    final items = asMapList(widget.activity['items']);
    final real = items.isNotEmpty && !items.every((i) => str(i['text']).trim().isEmpty);
    // The Ionic dynamic letter pools are empty, so an empty activity has no letters.
    _cloud = real
        ? shuffled([
            for (final (i, it) in items.indexed)
              _Letter('item-$i', str(it['text']), const {'மெய்', 'ஒற்று'}.contains(str(it['category'])) ? 'மெய் / ஒற்று' : str(it['category'])),
          ])
        : [];
  }

  @override
  void dispose() {
    _shakeTimer?.cancel();
    super.dispose();
  }

  void _place(_Letter item, String category) {
    setState(() => _selected = null);
    if (_complete) return;
    if (item.category == category) {
      setState(() {
        _cloud.removeWhere((l) => l.id == item.id);
        _placed[category]!.add(item);
        if (_cloud.isEmpty) _complete = true;
      });
      if (_complete) widget.onAnswered({'isCorrect': true});
    } else {
      setState(() => _shake = item.id);
      _shakeTimer?.cancel();
      _shakeTimer = Timer(const Duration(milliseconds: 800), () {
        if (mounted && _shake == item.id) setState(() => _shake = null);
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final size = MediaQuery.sizeOf(context);
    final landscape = size.width > size.height && size.height <= 500;
    final twoCol = size.width >= 768 || landscape;

    final cloud = Container(
      constraints: BoxConstraints(minHeight: landscape ? 140 : 160),
      width: double.infinity,
      padding: EdgeInsets.all(landscape ? 8 : 24),
      decoration: BoxDecoration(
        gradient: const LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight, colors: [Color(0xFFE0F2FE), Color(0xFFF0F9FF)]),
        borderRadius: BorderRadius.circular(landscape ? 20 : 32),
        border: Border.all(color: const Color(0xFFBAE6FD), width: 3),
      ),
      child: Center(
        child: _cloud.isEmpty
            ? Floating(
                dy: 10,
                period: const Duration(milliseconds: 600),
                child: const Text.rich(
                  TextSpan(children: [
                    WidgetSpan(child: Icon(Icons.star, color: Bs.success, size: 18)),
                    TextSpan(text: ' வாழ்த்துகள்! அனைத்தும் சரியாகப் பொருத்தப்பட்டது! (Well done!)'),
                  ]),
                  textAlign: TextAlign.center,
                  style: TextStyle(color: Bs.success, fontWeight: FontWeight.w800),
                ),
              )
            : Wrap(
                alignment: WrapAlignment.center,
                spacing: 16,
                runSpacing: 16,
                children: [for (final l in _cloud) _bubble(l)],
              ),
      ),
    );

    final baskets = twoCol
        ? Column(children: [for (final c in _categories) Padding(padding: EdgeInsets.only(bottom: landscape ? 8 : 16), child: _basket(c, row: true, compact: landscape))])
        : GridView.count(
            crossAxisCount: size.width <= 576 ? 2 : 3,
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            mainAxisSpacing: 16,
            crossAxisSpacing: 16,
            childAspectRatio: 1,
            children: [for (final c in _categories) _basket(c, row: false, compact: false)],
          );

    return Center(
      child: ConstrainedBox(
        constraints: BoxConstraints(maxWidth: twoCol ? 1000 : 700),
        child: Padding(
          padding: const EdgeInsets.only(top: 8, bottom: 24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              QuestionText(str(widget.activity['question']), size: landscape ? 17.6 : 24),
              SizedBox(height: twoCol ? 16 : 24),
              if (twoCol)
                IntrinsicHeight(
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Expanded(flex: landscape ? 10 : 1, child: cloud),
                      SizedBox(width: landscape ? 12 : 24),
                      Expanded(flex: landscape ? 12 : 1, child: baskets),
                    ],
                  ),
                )
              else ...[
                cloud,
                const SizedBox(height: 24),
                baskets,
              ],
              if (_complete && str(widget.activity['explanation']).isNotEmpty) ExplanationBox(str(widget.activity['explanation'])),
            ],
          ),
        ),
      ),
    );
  }

  Widget _bubble(_Letter l) {
    final selected = _selected?.id == l.id;
    final shaking = _shake == l.id;
    final bubble = Shake(
      trigger: shaking ? l.id : null,
      child: AnimatedScale(
        scale: selected ? 1.1 : 1,
        duration: const Duration(milliseconds: 200),
        child: Container(
          width: 56,
          height: 56,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: selected ? const Color(0xFFF0F9FF) : Colors.white,
            shape: BoxShape.circle,
            border: Border.all(color: shaking ? const Color(0xFFEF4444) : (selected ? const Color(0xFF0284C7) : const Color(0xFF38BDF8)), width: 2),
            boxShadow: selected ? const [BoxShadow(color: Color(0x330284C7), spreadRadius: 4)] : shadowSm,
          ),
          child: Text(l.text, style: TextStyle(fontSize: 16.8, fontWeight: FontWeight.w800, color: shaking ? const Color(0xFFEF4444) : const Color(0xFF0369A1))),
        ),
      ),
    );
    return Draggable<_Letter>(
      data: l,
      onDragStarted: () => setState(() => _selected = l),
      feedback: Material(color: Colors.transparent, child: bubble),
      childWhenDragging: Opacity(opacity: 0.3, child: bubble),
      child: GestureDetector(onTap: _complete ? null : () => setState(() => _selected = l), child: bubble),
    );
  }

  Widget _basket(String cat, {required bool row, required bool compact}) {
    final placed = _placed[cat]!;
    final header = Text(cat, textAlign: row ? TextAlign.right : TextAlign.center, style: TextStyle(fontWeight: FontWeight.w800, color: Bs.dark, fontSize: compact ? 12 : (row ? 17.6 : 16)));
    final zone = Wrap(
      spacing: compact ? 4 : 8,
      runSpacing: compact ? 4 : 8,
      alignment: row ? WrapAlignment.start : WrapAlignment.center,
      children: placed.isEmpty
          ? [const Text('Drop here', style: TextStyle(fontSize: 12, color: Bs.muted))]
          : [
              for (final p in placed)
                PopIn(
                  key: ValueKey(p.id),
                  from: 0.3,
                  duration: const Duration(milliseconds: 300),
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                    decoration: BoxDecoration(color: Bs.success, borderRadius: BorderRadius.circular(999)),
                    child: Text(p.text, style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w800, fontSize: 16)),
                  ),
                ),
            ],
    );

    return DragTarget<_Letter>(
      onAcceptWithDetails: (d) => _place(d.data, cat),
      builder: (_, candidates, _) => GestureDetector(
        onTap: () {
          final s = _selected;
          if (s != null) _place(s, cat);
        },
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 200),
          constraints: BoxConstraints(minHeight: compact ? 48 : (row ? 80 : 140)),
          padding: compact ? const EdgeInsets.symmetric(horizontal: 8, vertical: 4) : (row ? const EdgeInsets.symmetric(horizontal: 16, vertical: 8) : const EdgeInsets.all(16)),
          decoration: BoxDecoration(
            color: candidates.isNotEmpty ? const Color(0xFFF1F5F9) : const Color(0xFFF8FAFC),
            borderRadius: BorderRadius.circular(compact ? 12 : 16),
            border: Border.all(color: candidates.isNotEmpty ? const Color(0xFF3B82F6) : const Color(0xFFCBD5E1), width: 2),
          ),
          child: row
              ? Row(
                  children: [
                    Container(
                      constraints: BoxConstraints(minWidth: compact ? 80 : 120),
                      padding: EdgeInsets.only(right: compact ? 6 : 16),
                      margin: EdgeInsets.only(right: compact ? 8 : 16),
                      decoration: const BoxDecoration(border: Border(right: BorderSide(color: Color(0xFFCBD5E1), width: 2))),
                      child: header,
                    ),
                    Expanded(child: zone),
                  ],
                )
              : Column(
                  children: [
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.only(bottom: 8),
                      margin: const EdgeInsets.only(bottom: 8),
                      decoration: const BoxDecoration(border: Border(bottom: BorderSide(color: Bs.border))),
                      child: header,
                    ),
                    Expanded(child: Center(child: zone)),
                  ],
                ),
        ),
      ),
    );
  }
}
