import 'package:material_ui/material_ui.dart';

import '../../../core/config/env.dart';
import '../../../core/utils/json.dart';
import '../../../shared/ui/bs.dart';
import '../activity_kit.dart';

class _Segment {
  _Segment.text(this.value)
      : blank = false,
        options = const [],
        index = -1;
  _Segment.blank(this.value, this.options, this.index) : blank = true;

  final bool blank;
  final String value;
  final List<String> options;
  final int index;
  bool get dropdown => options.isNotEmpty;
}

/// `app-activity-fill-blanks`: "The [cat] sat" gives a text box; "[a|b|c]"
/// gives a dropdown whose first option is correct.
class FillBlanksActivity extends ActivityWidget {
  const FillBlanksActivity({super.key, required super.activity, required super.onAnswered});

  @override
  State<FillBlanksActivity> createState() => _FillBlanksActivityState();
}

class _FillBlanksActivityState extends State<FillBlanksActivity> {
  final _segments = <_Segment>[];
  final _controllers = <TextEditingController>[];
  final _answers = <String>[];
  bool _submitted = false;

  @override
  void initState() {
    super.initState();
    final text = stripHtml(str(widget.activity['text']));
    var last = 0;
    var counter = 0;
    for (final m in RegExp(r'\[(.*?)\]').allMatches(text)) {
      if (m.start > last) _segments.add(_Segment.text(text.substring(last, m.start)));
      final answer = m.group(1)!;
      if (answer.contains('|') || answer.contains('/')) {
        final opts = answer.split(RegExp(r'[|/]')).map((o) => o.trim()).where((o) => o.isNotEmpty).toList();
        _segments.add(_Segment.blank(opts.isEmpty ? '' : opts.first, opts, counter));
      } else {
        _segments.add(_Segment.blank(answer, const [], counter));
      }
      _answers.add('');
      _controllers.add(TextEditingController());
      counter++;
      last = m.end;
    }
    if (last < text.length) _segments.add(_Segment.text(text.substring(last)));
  }

  @override
  void dispose() {
    for (final c in _controllers) {
      c.dispose();
    }
    super.dispose();
  }

  bool _isCorrect(_Segment s) => s.value.trim().toLowerCase() == _answers[s.index].trim().toLowerCase();

  void _check() {
    if (_submitted) return;
    setState(() => _submitted = true);
    final allCorrect = _segments.where((s) => s.blank).every(_isCorrect);
    widget.onAnswered({'answers': [..._answers], 'isCorrect': allCorrect});
  }

  @override
  Widget build(BuildContext context) {
    final a = widget.activity;
    final landscape = MediaQuery.orientationOf(context) == Orientation.landscape && MediaQuery.sizeOf(context).height <= 500;
    final fontSize = landscape ? 17.6 : 24.0;
    final sentenceStyle = TextStyle(
      fontSize: fontSize,
      color: const Color(0xFF1E293B),
      fontWeight: FontWeight.w600,
      shadows: const [Shadow(color: Color(0xB3FFFFFF), offset: Offset(1, 1))],
    );
    final anyAnswered = _answers.any((x) => x.trim().isNotEmpty);

    final pieces = <Widget>[];
    for (final s in _segments) {
      if (!s.blank) {
        for (final word in RegExp(r'\S+\s*|\s+').allMatches(s.value)) {
          pieces.add(Text(word.group(0)!, style: sentenceStyle));
        }
        continue;
      }
      pieces.add(Padding(
        padding: const EdgeInsets.symmetric(horizontal: 4),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            s.dropdown ? _dropdown(s) : _input(s, fontSize),
            if (_submitted) _mark(s),
          ],
        ),
      ));
    }

    return Padding(
      padding: const EdgeInsets.only(top: 8, bottom: 24),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (str(a['audioUrl']).isNotEmpty)
            Padding(padding: const EdgeInsets.only(bottom: 12), child: AudioButton(url: str(a['audioUrl']))),
          if (str(a['imageUrl']).isNotEmpty)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 12),
              child: ClipRRect(
                borderRadius: BorderRadius.circular(16),
                child: Image.network(Env.resolveFileUrl(str(a['imageUrl'])), height: landscape ? 80 : 220, fit: BoxFit.contain),
              ),
            ),
          Padding(
            padding: const EdgeInsets.only(bottom: 32, top: 8),
            child: Wrap(
              alignment: WrapAlignment.center,
              crossAxisAlignment: WrapCrossAlignment.center,
              runSpacing: landscape ? 6 : 14,
              children: pieces,
            ),
          ),
          if (!_submitted)
            GameButton(
              label: 'Check Answers',
              icon: Icons.verified_user,
              gradient: anyAnswered ? const LinearGradient(colors: [Color(0xFF3B82F6), Color(0xFF1D4ED8)]) : null,
              color: const Color(0xFFCBD5E1),
              padding: const EdgeInsets.symmetric(horizontal: 40, vertical: 16),
              shadow: [softShadow(const Color(0x4D3B82F6), blur: 14, y: 4)],
              onTap: anyAnswered ? _check : null,
            ),
          if (_submitted && str(a['explanation']).isNotEmpty) ExplanationBox(str(a['explanation'])),
        ],
      ),
    );
  }

  (Color, Color, Color) _colors(_Segment s) {
    if (!_submitted) return (const Color(0xFFCBD5E1), const Color(0x99F1F5F9), const Color(0xFF0F172A));
    return _isCorrect(s)
        ? (const Color(0xFF10B981), const Color(0x0D10B981), const Color(0xFF10B981))
        : (const Color(0xFFEF4444), const Color(0x0DEF4444), const Color(0xFFEF4444));
  }

  Widget _input(_Segment s, double fontSize) {
    final (border, bg, fg) = _colors(s);
    final chars = (_answers[s.index].isEmpty ? 3 : _answers[s.index].length + 0.5).clamp(4, 25);
    return AnimatedContainer(
      duration: const Duration(milliseconds: 200),
      width: chars * 13.0 + 12,
      decoration: BoxDecoration(
        color: bg,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(4)),
        border: Border(bottom: BorderSide(color: border, width: 2)),
      ),
      child: TextField(
        controller: _controllers[s.index],
        enabled: !_submitted,
        textAlign: TextAlign.center,
        onChanged: (v) => setState(() => _answers[s.index] = v),
        style: TextStyle(fontSize: 18.4, fontWeight: FontWeight.w600, color: fg),
        decoration: const InputDecoration(
          isDense: true,
          hintText: '...',
          border: InputBorder.none,
          contentPadding: EdgeInsets.symmetric(horizontal: 6, vertical: 4),
        ),
      ),
    );
  }

  Widget _dropdown(_Segment s) {
    final (border, bg, fg) = _colors(s);
    final value = _answers[s.index];
    return Container(
      constraints: const BoxConstraints(minWidth: 100),
      padding: const EdgeInsets.symmetric(horizontal: 8),
      decoration: BoxDecoration(color: _submitted ? bg : Colors.white, borderRadius: BorderRadius.circular(8), border: Border.all(color: border)),
      child: DropdownButtonHideUnderline(
        child: DropdownButton<String>(
          value: value.isEmpty ? null : value,
          hint: const Text('Select...', style: TextStyle(fontSize: 16)),
          style: TextStyle(fontSize: 16, color: fg, fontWeight: FontWeight.w600),
          onChanged: _submitted ? null : (v) => setState(() => _answers[s.index] = v ?? ''),
          items: [for (final o in s.options) DropdownMenuItem(value: o, child: Text(o))],
        ),
      ),
    );
  }

  Widget _mark(_Segment s) {
    if (_isCorrect(s)) return const Padding(padding: EdgeInsets.only(left: 4), child: Icon(Icons.check, color: Bs.success, size: 18));
    return Padding(
      padding: const EdgeInsets.only(left: 4),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Icon(Icons.close, color: Bs.danger, size: 18),
          const SizedBox(width: 4),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
            decoration: BoxDecoration(color: Bs.success.withValues(alpha: 0.1), borderRadius: BorderRadius.circular(6)),
            child: Text(s.value, style: const TextStyle(color: Bs.success, fontWeight: FontWeight.w800, fontSize: 12)),
          ),
        ],
      ),
    );
  }
}
