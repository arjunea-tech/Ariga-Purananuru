import 'dart:math' as math;

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/utils/json.dart';
import '../../../shared/ui/bs.dart';
import '../activity_kit.dart';

class _Cell {
  _Cell(this.row, this.col);
  final int row;
  final int col;
  bool active = false;
  String correct = '';
  String user = '';
  int? number;
  int? across;
  int? down;
  bool validated = false;
  bool isCorrect = false;
  final controller = TextEditingController();
  final focus = FocusNode();
}

class _Clue {
  _Clue(this.index, this.number, this.clue, this.across, this.cells);
  final int index;
  final int number;
  final String clue;
  final bool across;
  final List<(int, int)> cells;
}

/// `app-activity-crossword`: words carry their 1-based row/col and direction.
class CrosswordActivity extends ActivityWidget {
  const CrosswordActivity({super.key, required super.activity, required super.onAnswered});

  @override
  State<CrosswordActivity> createState() => _CrosswordActivityState();
}

class _CrosswordActivityState extends State<CrosswordActivity> {
  late int _size;
  late List<List<_Cell>> _grid;
  final _acrossClues = <_Clue>[];
  final _downClues = <_Clue>[];
  _Clue? _clue;
  _Cell? _focused;
  bool _submitted = false;
  bool _solved = false;

  @override
  void initState() {
    super.initState();
    _build();
  }

  @override
  void dispose() {
    for (final row in _grid) {
      for (final c in row) {
        c.controller.dispose();
        c.focus.dispose();
      }
    }
    super.dispose();
  }

  void _build() {
    _size = asInt(widget.activity['gridSize'], 10);
    if (_size <= 0) _size = 10;
    _grid = [for (var r = 0; r < _size; r++) [for (var c = 0; c < _size; c++) _Cell(r + 1, c + 1)]];
    final words = asMapList(widget.activity['words']);
    final sorted = [...words]..sort((a, b) {
        final dr = asInt(a['row']) - asInt(b['row']);
        return dr != 0 ? dr : asInt(a['col']) - asInt(b['col']);
      });
    final numbers = <String, int>{};
    var seq = 1;
    for (final w in sorted) {
      numbers.putIfAbsent('${asInt(w['row'])}-${asInt(w['col'])}', () => seq++);
    }

    for (final (index, w) in words.indexed) {
      final row = asInt(w['row']);
      final col = asInt(w['col']);
      final across = w['direction'] == 'across';
      final number = numbers['$row-$col'] ?? 0;
      final word = str(w['word']).toUpperCase().replaceAll(RegExp(r'\s'), '');
      final chars = word.characters.toList();
      final cells = <(int, int)>[];
      for (var i = 0; i < chars.length; i++) {
        final r = across ? row - 1 : row - 1 + i;
        final c = across ? col - 1 + i : col - 1;
        if (r < 0 || r >= _size || c < 0 || c >= _size) continue;
        final cell = _grid[r][c]
          ..active = true
          ..correct = chars[i];
        if (i == 0) cell.number = number;
        if (across) {
          cell.across = index;
        } else {
          cell.down = index;
        }
        cells.add((r + 1, c + 1));
      }
      (across ? _acrossClues : _downClues).add(_Clue(index, number, str(w['clue']), across, cells));
    }
    _acrossClues.sort((a, b) => a.number - b.number);
    _downClues.sort((a, b) => a.number - b.number);
  }

  _Cell? _at(int row, int col) => row < 1 || row > _size || col < 1 || col > _size ? null : _grid[row - 1][col - 1];
  _Clue? _clueBy(int idx, bool across) => (across ? _acrossClues : _downClues).where((c) => c.index == idx).firstOrNull;

  void _focus(_Cell cell) {
    setState(() => _focused = cell);
    cell.focus.requestFocus();
    cell.controller.selection = TextSelection(baseOffset: 0, extentOffset: cell.controller.text.length);
  }

  void _cellTap(_Cell cell) {
    final hasA = cell.across != null;
    final hasD = cell.down != null;
    setState(() {
      _focused = cell;
      if (hasA && hasD) {
        _clue = _clue != null && _clue!.across ? _clueBy(cell.down!, false) : _clueBy(cell.across!, true);
      } else if (hasA) {
        _clue = _clueBy(cell.across!, true);
      } else if (hasD) {
        _clue = _clueBy(cell.down!, false);
      }
    });
  }

  void _advance(_Cell cell, int delta) {
    final clue = _clue;
    if (clue == null) return;
    final idx = clue.cells.indexWhere((c) => c.$1 == cell.row && c.$2 == cell.col);
    if (idx == -1) return;
    final next = idx + delta;
    if (next >= 0 && next < clue.cells.length) {
      final n = _at(clue.cells[next].$1, clue.cells[next].$2);
      if (n != null) _focus(n);
    }
  }

  void _travel(int row, int col) {
    final cell = _at(row, col);
    if (cell == null || !cell.active) return;
    _focus(cell);
    setState(() {
      if (_clue?.across == true && cell.across != null) {
        _clue = _clueBy(cell.across!, true);
      } else if (_clue?.across == false && cell.down != null) {
        _clue = _clueBy(cell.down!, false);
      }
    });
  }

  void _input(_Cell cell, String value) {
    final v = value.characters.isEmpty ? '' : value.characters.last.toUpperCase();
    cell.user = v;
    cell.controller.value = TextEditingValue(text: v, selection: TextSelection.collapsed(offset: v.length));
    setState(() {});
    if (v.isNotEmpty) _advance(cell, 1);
  }

  KeyEventResult _key(_Cell cell, KeyEvent e) {
    if (e is! KeyDownEvent) return KeyEventResult.ignored;
    final k = e.logicalKey;
    if (k == LogicalKeyboardKey.backspace) {
      setState(() => _submitted = false);
      if (cell.user.isEmpty) {
        _advance(cell, -1);
        return KeyEventResult.handled;
      }
      return KeyEventResult.ignored;
    }
    if (k == LogicalKeyboardKey.arrowRight) _travel(cell.row, cell.col + 1);
    if (k == LogicalKeyboardKey.arrowLeft) _travel(cell.row, cell.col - 1);
    if (k == LogicalKeyboardKey.arrowDown) _travel(cell.row + 1, cell.col);
    if (k == LogicalKeyboardKey.arrowUp) _travel(cell.row - 1, cell.col);
    return {
      LogicalKeyboardKey.arrowRight,
      LogicalKeyboardKey.arrowLeft,
      LogicalKeyboardKey.arrowDown,
      LogicalKeyboardKey.arrowUp,
    }.contains(k)
        ? KeyEventResult.handled
        : KeyEventResult.ignored;
  }

  void _selectClue(_Clue clue) {
    setState(() => _clue = clue);
    if (clue.cells.isNotEmpty) {
      final cell = _at(clue.cells.first.$1, clue.cells.first.$2);
      if (cell != null) _focus(cell);
    }
  }

  bool _clueSolved(_Clue clue) => clue.cells.every((c) {
        final cell = _at(c.$1, c.$2);
        return cell != null && cell.user.toUpperCase() == cell.correct.toUpperCase();
      });

  void _check() {
    var all = true;
    for (final row in _grid) {
      for (final c in row.where((c) => c.active)) {
        c.validated = true;
        c.isCorrect = c.user.trim().toUpperCase() == c.correct;
        if (!c.isCorrect) all = false;
      }
    }
    setState(() {
      _submitted = true;
      if (all) _solved = true;
    });
    if (all) widget.onAnswered({'isCorrect': true});
  }

  void _reset() {
    setState(() {
      for (final row in _grid) {
        for (final c in row) {
          c.user = '';
          c.controller.clear();
          c.validated = false;
          c.isCorrect = false;
        }
      }
      _submitted = false;
      _solved = false;
      _clue = null;
      _focused = null;
    });
  }

  @override
  Widget build(BuildContext context) {
    final screen = MediaQuery.sizeOf(context);
    final gridSide = math.min(screen.width - 48, screen.height * 0.6);
    final wide = screen.width >= 1200;

    final grid = SizedBox(
      width: gridSide,
      height: gridSide,
      child: GridView.count(
        crossAxisCount: _size,
        mainAxisSpacing: 3,
        crossAxisSpacing: 3,
        physics: const NeverScrollableScrollPhysics(),
        children: [for (final row in _grid) for (final c in row) c.active ? _cellView(c, gridSide / _size) : const SizedBox.shrink()],
      ),
    );

    final clues = Flex(
      direction: screen.width >= 992 ? Axis.horizontal : Axis.vertical,
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        _clueList('ACROSS', Icons.arrow_right_alt, _acrossClues, screen.width >= 992),
        const SizedBox(width: 24, height: 24),
        _clueList('DOWN', Icons.south, _downClues, screen.width >= 992),
      ],
    );

    return Padding(
      padding: const EdgeInsets.only(bottom: 24),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(
            children: [
              const Expanded(
                child: Text(
                  'Fill in the grid based on the clues below',
                  textAlign: TextAlign.center,
                  style: TextStyle(fontSize: 22, fontWeight: FontWeight.w800, color: Bs.dark, shadows: [Shadow(color: Color(0x80FFFFFF), offset: Offset(1, 1))]),
                ),
              ),
              OutlinedButton.icon(
                onPressed: _reset,
                style: OutlinedButton.styleFrom(foregroundColor: Bs.secondary, shape: const StadiumBorder(), visualDensity: VisualDensity.compact),
                icon: const Icon(Icons.replay, size: 16),
                label: const Text('Reset', style: TextStyle(fontWeight: FontWeight.w800)),
              ),
            ],
          ),
          const SizedBox(height: 24),
          if (wide)
            Row(crossAxisAlignment: CrossAxisAlignment.start, children: [grid, const SizedBox(width: 24), Expanded(child: clues)])
          else ...[
            grid,
            const SizedBox(height: 24),
            clues,
          ],
          const SizedBox(height: 24),
          if (!_solved)
            GameButton(
              label: 'Check Answers',
              icon: Icons.verified_user,
              color: const Color(0xFF10B981),
              radius: 12,
              padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 16),
              onTap: _check,
            ),
          if (_solved)
            FadeIn(
              child: Container(
                width: double.infinity,
                margin: const EdgeInsets.only(top: 16),
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: Bs.success.withValues(alpha: 0.1),
                  borderRadius: BorderRadius.circular(8),
                  border: const Border(left: BorderSide(color: Bs.success, width: 4)),
                ),
                child: const Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(children: [
                      Icon(Icons.emoji_events, color: Bs.success, size: 18),
                      SizedBox(width: 8),
                      Text('Splendid! Puzzle Solved Perfectly!', style: TextStyle(color: Bs.success, fontWeight: FontWeight.w800)),
                    ]),
                    SizedBox(height: 6),
                    Text(
                      'Great job on matching all translations and completing the crossword successfully.',
                      style: TextStyle(color: Color(0xBF198754), fontSize: 14),
                    ),
                  ],
                ),
              ),
            ),
          if (_submitted && str(widget.activity['explanation']).isNotEmpty) ExplanationBox(str(widget.activity['explanation']), title: 'Explanation / Hints'),
        ],
      ),
    );
  }

  Widget _cellView(_Cell c, double side) {
    final highlighted = _clue?.cells.any((x) => x.$1 == c.row && x.$2 == c.col) ?? false;
    final focused = _focused == c;
    final correct = _submitted && c.validated && c.isCorrect;
    final wrong = _submitted && c.validated && !c.isCorrect;
    final border = correct
        ? const Color(0xFF10B981)
        : wrong
            ? const Color(0xFFEF4444)
            : focused
                ? const Color(0xFF3B82F6)
                : highlighted
                    ? const Color(0xFF93C5FD)
                    : const Color(0xFF94A3B8);
    final bg = correct
        ? const Color(0x1F10B981)
        : wrong
            ? const Color(0x1FEF4444)
            : focused
                ? const Color(0x263B82F6)
                : highlighted
                    ? const Color(0x143B82F6)
                    : Colors.white;

    return Shake(
      trigger: wrong ? _submitted : null,
      distance: 3,
      duration: const Duration(milliseconds: 300),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 200),
        decoration: BoxDecoration(
          color: bg,
          borderRadius: BorderRadius.circular(4),
          border: Border.all(color: border, width: 2),
          boxShadow: focused ? const [BoxShadow(color: Color(0x333B82F6), spreadRadius: 2)] : shadowSm,
        ),
        child: Stack(
          children: [
            Focus(
              onKeyEvent: (_, e) => _key(c, e),
              child: TextField(
                controller: c.controller,
                focusNode: c.focus,
                enabled: !(_submitted && c.isCorrect),
                textAlign: TextAlign.center,
                textAlignVertical: TextAlignVertical.center,
                textCapitalization: TextCapitalization.characters,
                onTap: () => _cellTap(c),
                onChanged: (v) => _input(c, v),
                style: TextStyle(
                  fontSize: math.min(19.2, side * 0.5),
                  fontWeight: FontWeight.w800,
                  color: correct ? const Color(0xFF059669) : (wrong ? const Color(0xFFDC2626) : Bs.dark),
                ),
                decoration: const InputDecoration(border: InputBorder.none, isCollapsed: true, contentPadding: EdgeInsets.zero),
                expands: true,
                maxLines: null,
              ),
            ),
            if (c.number != null)
              Positioned(
                top: 2,
                left: 3,
                child: IgnorePointer(
                  child: Text('${c.number}', style: TextStyle(fontSize: math.min(10.4, side * 0.28), fontWeight: FontWeight.w800, color: Bs.secondary, height: 1)),
                ),
              ),
          ],
        ),
      ),
    );
  }

  Widget _clueList(String title, IconData icon, List<_Clue> clues, bool expand) {
    final list = Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.75),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: Colors.white, width: 2),
        boxShadow: shadowSm,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            padding: const EdgeInsets.only(bottom: 8),
            margin: const EdgeInsets.only(bottom: 12),
            decoration: BoxDecoration(border: Border(bottom: BorderSide(color: Bs.secondary.withValues(alpha: 0.25)))),
            child: Row(children: [
              Icon(icon, color: Bs.secondary),
              const SizedBox(width: 4),
              Text(title, style: const TextStyle(color: Bs.secondary, fontWeight: FontWeight.w800, fontSize: 14.4, letterSpacing: 0.7)),
            ]),
          ),
          for (final clue in clues) _clueButton(clue),
        ],
      ),
    );
    return expand ? Expanded(child: list) : list;
  }

  Widget _clueButton(_Clue clue) {
    final active = _clue?.index == clue.index && _clue?.across == clue.across;
    final solved = _clueSolved(clue);
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Material(
        color: active ? const Color(0x1A3B82F6) : Colors.transparent,
        borderRadius: BorderRadius.circular(6),
        child: InkWell(
          borderRadius: BorderRadius.circular(6),
          onTap: () => _selectClue(clue),
          child: Padding(
            padding: const EdgeInsets.all(8),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  constraints: const BoxConstraints(minWidth: 28),
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                  decoration: BoxDecoration(color: active ? const Color(0xFF3B82F6) : Bs.light, borderRadius: BorderRadius.circular(4)),
                  child: Text('${clue.number}',
                      textAlign: TextAlign.center,
                      style: TextStyle(fontSize: 12, fontWeight: FontWeight.w800, color: active ? Colors.white : Bs.secondary)),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Text(
                    clue.clue,
                    style: TextStyle(
                      fontSize: 14,
                      height: 1.4,
                      fontWeight: FontWeight.w500,
                      color: solved ? Bs.muted : Bs.dark,
                      decoration: solved ? TextDecoration.lineThrough : null,
                    ),
                  ),
                ),
                if (solved) const Padding(padding: EdgeInsets.only(left: 8), child: Icon(Icons.check_circle, color: Bs.success, size: 20)),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
