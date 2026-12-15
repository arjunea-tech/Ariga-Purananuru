import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../../../core/utils/json.dart';
import '../../../shared/ui/bs.dart';
import '../activity_kit.dart';
import '../speech_input.dart';

class _Bubble {
  _Bubble({required this.system, required this.name, required this.text, this.pending = false});
  final bool system;
  final String name;
  final String text;
  bool pending;
  String spoken = '';

  Map<String, dynamic> toJson() => {
        'role': system ? 'system' : 'student',
        'name': name,
        'text': text,
        'isPendingSpeech': pending,
        if (!system) 'spokenText': spoken,
      };
}

/// `app-activity-role-play`: system lines are read aloud; the student speaks theirs.
class RolePlayActivity extends ActivityWidget {
  const RolePlayActivity({super.key, required super.activity, required super.onAnswered});

  @override
  State<RolePlayActivity> createState() => _RolePlayActivityState();
}

class _RolePlayActivityState extends State<RolePlayActivity> {
  final _bubbles = <_Bubble>[];
  int _line = 0;
  bool _recording = false;
  bool _submitted = false;
  int _session = 0;
  final _scroll = ScrollController();

  List<Map<String, dynamic>> get _lines => asMapList(widget.activity['dialogue']);

  @override
  void initState() {
    super.initState();
    _start();
  }

  @override
  void dispose() {
    _session++;
    Speech.stop();
    Recognizer.stop();
    _scroll.dispose();
    super.dispose();
  }

  void _start() {
    _session++;
    _bubbles.clear();
    _line = 0;
    _submitted = false;
    _recording = false;
    _playNext();
  }

  void _scrollDown() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_scroll.hasClients) _scroll.animateTo(_scroll.position.maxScrollExtent, duration: const Duration(milliseconds: 250), curve: Curves.easeOut);
    });
  }

  Future<void> _playNext() async {
    final lines = _lines;
    if (_line >= lines.length) return;
    final l = lines[_line];
    final session = _session;
    if (l['role'] == 'system') {
      setState(() => _bubbles.add(_Bubble(system: true, name: str(l['name']), text: str(l['text']))));
      _scrollDown();
      await Speech.speak(str(l['text']), lang: 'en-US', rate: 0.95, wait: true);
      if (!mounted || session != _session) return;
      _line++;
      await Future<void>.delayed(const Duration(milliseconds: 600));
      if (mounted && session == _session) _playNext();
    } else {
      setState(() => _bubbles.add(_Bubble(system: false, name: str(l['name']), text: str(l['text']), pending: true)));
      _scrollDown();
    }
  }

  Future<void> _toggle() async {
    if (_recording) {
      await Recognizer.stop();
      if (mounted) setState(() => _recording = false);
      return;
    }
    setState(() => _recording = true);
    final session = _session;
    final started = await Recognizer.listen(
      lang: 'en-US',
      onResult: (text) {
        if (mounted && session == _session) _handleSpeech(text);
      },
      onEnd: () {
        if (mounted) setState(() => _recording = false);
      },
    );
    if (!started) {
      Future.delayed(const Duration(seconds: 2), () {
        if (!mounted || !_recording || session != _session) return;
        final lines = _lines;
        final target = _line < lines.length ? str(lines[_line]['text']) : 'Hello';
        _handleSpeech(target.isEmpty ? 'Greetings' : target);
      });
    }
  }

  void _handleSpeech(String text) {
    setState(() {
      _recording = false;
      if (_bubbles.isNotEmpty && !_bubbles.last.system) {
        _bubbles.last
          ..pending = false
          ..spoken = text;
      }
      _line++;
    });
    final session = _session;
    Future.delayed(const Duration(milliseconds: 800), () {
      if (mounted && session == _session && _line < _lines.length) _playNext();
    });
  }

  bool get _complete => _lines.isNotEmpty && _line >= _lines.length;

  void _submit() {
    if (_submitted) return;
    setState(() => _submitted = true);
    widget.onAnswered({'isCorrect': true, 'log': _bubbles.map((b) => b.toJson()).toList()});
  }

  @override
  Widget build(BuildContext context) {
    final a = widget.activity;
    final pending = _bubbles.any((b) => !b.system && b.pending);
    return Container(
      margin: const EdgeInsets.only(bottom: 24),
      padding: const EdgeInsets.all(24),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.7),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: Colors.white.withValues(alpha: 0.4)),
        boxShadow: const [BoxShadow(color: Color(0x141F2687), blurRadius: 32, offset: Offset(0, 8))],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: [
          Align(
            alignment: Alignment.centerRight,
            child: OutlinedButton.icon(
              onPressed: () {
                Speech.stop();
                Recognizer.stop();
                setState(_start);
              },
              style: OutlinedButton.styleFrom(foregroundColor: Bs.secondary, shape: const StadiumBorder(), visualDensity: VisualDensity.compact),
              icon: const Icon(Icons.replay, size: 16),
              label: const Text('Restart'),
            ),
          ),
          const SizedBox(height: 12),
          QuestionText(str(a['question'], 'Complete the following role play script:'), size: 19, align: TextAlign.left),
          const SizedBox(height: 16),
          Container(
            constraints: const BoxConstraints(maxHeight: 400),
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(color: Bs.light, borderRadius: BorderRadius.circular(16), border: Border.all(color: Bs.border)),
            child: ListView.separated(
              controller: _scroll,
              shrinkWrap: true,
              itemCount: _bubbles.length,
              separatorBuilder: (_, _) => const SizedBox(height: 16),
              itemBuilder: (_, i) => _bubble(_bubbles[i]),
            ),
          ),
          const SizedBox(height: 16),
          if (!_complete)
            if (pending)
              Center(
                child: _Pulsing(
                  active: _recording,
                  child: GameButton(
                    label: _recording ? 'Stop Recording' : 'Press to Speak',
                    icon: _recording ? Icons.stop : Icons.mic,
                    color: _recording ? Bs.danger : Bs.success,
                    onTap: _toggle,
                  ),
                ),
              )
            else
              const SizedBox.shrink()
          else
            FadeIn(
              child: Column(
                children: [
                  const Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Icon(Icons.check_circle, color: Bs.success),
                      SizedBox(width: 6),
                      Flexible(child: Text('Dialogue Conversation Finished!', style: TextStyle(color: Bs.success, fontWeight: FontWeight.w800, fontSize: 18))),
                    ],
                  ),
                  const SizedBox(height: 16),
                  if (!_submitted)
                    GameButton(
                      label: 'Complete and Submit',
                      gradient: const LinearGradient(colors: [Color(0xFF0EA5E9), Color(0xFF0284C7)]),
                      padding: const EdgeInsets.symmetric(vertical: 16),
                      expand: true,
                      onTap: _submit,
                    ),
                ],
              ),
            ),
          if (_submitted && str(a['explanation']).isNotEmpty) ExplanationBox(str(a['explanation']), title: 'Conversation Practice Explanation'),
        ],
      ),
    );
  }

  Widget _bubble(_Bubble b) {
    final done = !b.system && !b.pending;
    final avatar = Container(
      width: 38,
      height: 38,
      alignment: Alignment.center,
      decoration: BoxDecoration(color: b.system ? Bs.primary : Bs.success, shape: BoxShape.circle, boxShadow: shadowSm),
      child: Text(b.name.isEmpty ? '?' : b.name.characters.first, style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w800)),
    );

    final content = Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: b.system ? Colors.white : (b.pending ? const Color(0xFFD1FAE5) : Bs.success),
        borderRadius: BorderRadius.circular(16),
        border: b.system ? Border.all(color: Bs.border) : (b.pending ? Border.all(color: const Color(0xFF10B981)) : null),
        boxShadow: const [BoxShadow(color: Color(0x0D000000), blurRadius: 3, offset: Offset(0, 1))],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(b.name.toUpperCase(), style: TextStyle(fontSize: 11, fontWeight: FontWeight.w800, color: done ? Colors.white54 : Bs.secondary)),
          const SizedBox(height: 4),
          if (b.system)
            Text('"${b.text}"', style: const TextStyle(fontWeight: FontWeight.w500, fontSize: 15.2, height: 1.4, color: Bs.dark))
          else if (b.pending)
            _recording
                ? Row(children: [
                    const SizedBox(width: 14, height: 14, child: CircularProgressIndicator(strokeWidth: 2, color: Bs.success)),
                    const SizedBox(width: 8),
                    Flexible(child: Text('Speak now... "${b.text}"', style: const TextStyle(color: Bs.success, fontWeight: FontWeight.w800))),
                  ])
                : Text.rich(
                    TextSpan(children: [
                      const WidgetSpan(child: Icon(Icons.mic, color: Bs.success, size: 16)),
                      const TextSpan(text: ' Read: '),
                      TextSpan(text: '"${b.text}"', style: const TextStyle(fontWeight: FontWeight.w800)),
                    ]),
                    style: const TextStyle(color: Bs.muted, fontSize: 15.2),
                  )
          else ...[
            Text('"${b.spoken}"', style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w800, fontSize: 15.2)),
            const SizedBox(height: 4),
            Text('Model: "${b.text}"', style: const TextStyle(color: Colors.white54, fontSize: 12, decoration: TextDecoration.lineThrough)),
          ],
        ],
      ),
    );

    return Row(
      mainAxisAlignment: b.system ? MainAxisAlignment.start : MainAxisAlignment.end,
      children: [
        Flexible(
          child: FractionallySizedBox(
            widthFactor: 0.75,
            alignment: b.system ? Alignment.centerLeft : Alignment.centerRight,
            child: Row(
              textDirection: b.system ? TextDirection.ltr : TextDirection.rtl,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                avatar,
                const SizedBox(width: 8),
                Flexible(child: Directionality(textDirection: TextDirection.ltr, child: content)),
              ],
            ),
          ),
        ),
      ],
    );
  }
}

class _Pulsing extends StatefulWidget {
  const _Pulsing({required this.child, required this.active});
  final Widget child;
  final bool active;

  @override
  State<_Pulsing> createState() => _PulsingState();
}

class _PulsingState extends State<_Pulsing> with SingleTickerProviderStateMixin {
  late final _c = AnimationController(vsync: this, duration: const Duration(milliseconds: 1500))..repeat(reverse: true);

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
