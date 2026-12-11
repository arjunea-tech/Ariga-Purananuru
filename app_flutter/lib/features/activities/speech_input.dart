import 'package:material_ui/material_ui.dart';
import 'package:speech_to_text/speech_to_text.dart';

/// `webkitSpeechRecognition` stand-in: one utterance per [listen] call.
class Recognizer {
  Recognizer._();

  static final SpeechToText _stt = SpeechToText();
  static bool? _available;

  static Future<bool> get available async {
    try {
      return _available ??= await _stt.initialize();
    } catch (_) {
      return _available = false;
    }
  }

  /// Listens for one phrase. [onResult] gets the final transcript; [onEnd]
  /// always runs once listening stops.
  static Future<bool> listen({required String lang, required ValueChanged<String> onResult, required VoidCallback onEnd}) async {
    if (!await available) return false;
    var ended = false;
    void end() {
      if (ended) return;
      ended = true;
      onEnd();
    }

    _stt.statusListener = (status) {
      if (status == SpeechToText.doneStatus || status == SpeechToText.notListeningStatus) end();
    };
    _stt.errorListener = (_) => end();
    try {
      await _stt.listen(
        listenOptions: SpeechListenOptions(localeId: lang.replaceAll('-', '_'), partialResults: false, cancelOnError: true, listenMode: ListenMode.dictation),
        onResult: (r) {
          if (r.finalResult) onResult(r.recognizedWords);
        },
      );
      return true;
    } catch (_) {
      end();
      return false;
    }
  }

  static Future<void> stop() async {
    try {
      await _stt.stop();
    } catch (_) {}
  }
}

/// The round red microphone with pulsing rings while recording.
class MicButton extends StatefulWidget {
  const MicButton({super.key, required this.recording, required this.onTap, this.size = 90, this.colors = const [Color(0xFFEF4444), Color(0xFFDC2626)]});

  final bool recording;
  final VoidCallback? onTap;
  final double size;
  final List<Color> colors;

  @override
  State<MicButton> createState() => _MicButtonState();
}

class _MicButtonState extends State<MicButton> with SingleTickerProviderStateMixin {
  late final _c = AnimationController(vsync: this, duration: const Duration(seconds: 2));

  @override
  void initState() {
    super.initState();
    if (widget.recording) _c.repeat();
  }

  @override
  void didUpdateWidget(MicButton old) {
    super.didUpdateWidget(old);
    if (widget.recording && !_c.isAnimating) _c.repeat();
    if (!widget.recording) _c.stop();
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final s = widget.size;
    return GestureDetector(
      onTap: widget.onTap,
      child: SizedBox(
        width: s,
        height: s,
        child: Stack(
          clipBehavior: Clip.none,
          alignment: Alignment.center,
          children: [
            if (widget.recording)
              for (final delay in const [0.0, 0.3, 0.6])
                AnimatedBuilder(
                  animation: _c,
                  builder: (_, _) {
                    final t = (_c.value + 1 - delay) % 1;
                    return Transform.scale(
                      scale: 1 + 1.2 * t,
                      child: Container(
                        width: s,
                        height: s,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          border: Border.all(color: const Color(0xFFDC2626).withValues(alpha: 0.5 * (1 - t)), width: 2),
                        ),
                      ),
                    );
                  },
                ),
            AnimatedScale(
              scale: widget.recording ? 1.1 : 1,
              duration: const Duration(milliseconds: 300),
              child: Opacity(
                opacity: widget.onTap == null ? 0.6 : 1,
                child: Container(
                  width: s,
                  height: s,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    gradient: LinearGradient(
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                      colors: widget.recording ? const [Color(0xFFDC2626), Color(0xFFB91C1C)] : widget.colors,
                    ),
                    boxShadow: [
                      BoxShadow(color: const Color(0xFFDC2626).withValues(alpha: widget.recording ? 0.6 : 0.25), blurRadius: widget.recording ? 30 : 12),
                    ],
                  ),
                  child: Icon(Icons.mic, color: Colors.white, size: s * 0.36),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
