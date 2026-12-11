import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../../../core/config/env.dart';
import '../../../core/utils/json.dart';
import '../../../shared/ui/bs.dart';
import '../activity_kit.dart';
import '../speech_input.dart';

/// Word-overlap score (0–100) of [spoken] against [target], as `evaluateSpeech`.
int speechMatchScore(String spoken, String target) {
  final punct = RegExp(r'[.,/#!$%^&*;:{}=\-_`~()?]');
  final s = spoken.trim().toLowerCase().replaceAll(punct, '');
  final t = target.trim().toLowerCase().replaceAll(punct, '');
  if (s == t) return 100;
  final sw = s.split(RegExp(r'\s+'));
  final tw = t.split(RegExp(r'\s+'));
  final matches = tw.where(sw.contains).length;
  return (matches / tw.length * 100).round();
}

/// `app-activity-speaking`: listen to the model sentence, record, get a score.
class SpeakingActivity extends ActivityWidget {
  const SpeakingActivity({super.key, required super.activity, required super.onAnswered});

  @override
  State<SpeakingActivity> createState() => _SpeakingActivityState();
}

class _SpeakingActivityState extends State<SpeakingActivity> {
  String _transcript = '';
  bool _recording = false;
  bool _playing = false;
  int? _score;
  bool _submitted = false;
  Timer? _mock;

  String get _target => stripHtml(str(widget.activity['targetText']));

  @override
  void dispose() {
    _mock?.cancel();
    Speech.stop();
    Recognizer.stop();
    super.dispose();
  }

  Future<void> _toggle() async {
    if (_recording) {
      await Recognizer.stop();
      if (mounted) setState(() => _recording = false);
      return;
    }
    setState(() {
      _transcript = '';
      _score = null;
      _recording = true;
    });
    final started = await Recognizer.listen(
      lang: 'en-US',
      onResult: (text) {
        if (!mounted) return;
        setState(() {
          _transcript = text;
          _score = _target.isEmpty ? 100 : speechMatchScore(text, _target);
        });
      },
      onEnd: () {
        if (mounted) setState(() => _recording = false);
      },
    );
    if (!started) {
      // No recogniser on this device: the Ionic mock result.
      _mock = Timer(const Duration(milliseconds: 2500), () {
        if (!mounted || !_recording) return;
        setState(() {
          _recording = false;
          _transcript = _target.isEmpty ? 'Sample recorded speech' : _target;
          _score = 85;
        });
      });
    }
  }

  Future<void> _playSample() async {
    if (_target.isEmpty) return;
    setState(() => _playing = true);
    await Speech.speak(_target, lang: 'en-US', rate: 1);
    // flutter_tts does not await completion here; release the button shortly.
    Future.delayed(Duration(milliseconds: 400 + 70 * _target.length), () {
      if (mounted) setState(() => _playing = false);
    });
  }

  void _submit() {
    if (_submitted) return;
    setState(() => _submitted = true);
    widget.onAnswered({'isCorrect': (_score ?? 0) >= 60, 'score': _score, 'transcript': _transcript});
  }

  @override
  Widget build(BuildContext context) {
    final a = widget.activity;
    final score = _score;
    final scoreColor = score == null ? Bs.secondary : (score >= 70 ? Bs.success : (score >= 40 ? Bs.warning : Bs.danger));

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
          if (_target.isNotEmpty)
            Align(
              alignment: Alignment.centerLeft,
              child: OutlinedButton.icon(
                onPressed: _playing ? null : _playSample,
                style: OutlinedButton.styleFrom(foregroundColor: Bs.danger, side: const BorderSide(color: Bs.danger), shape: const StadiumBorder()),
                icon: Icon(_playing ? Icons.graphic_eq : Icons.volume_up, size: 18),
                label: Text(_playing ? 'Listening...' : 'Model Speech'),
              ),
            ),
          const SizedBox(height: 12),
          QuestionText(str(a['question'], 'Listen and repeat the sentence:'), size: 19, align: TextAlign.left),
          if (str(a['imageUrl']).isNotEmpty)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 12),
              child: ClipRRect(
                borderRadius: BorderRadius.circular(16),
                child: Image.network(Env.resolveFileUrl(str(a['imageUrl'])), height: 250, fit: BoxFit.contain),
              ),
            ),
          if (_target.isNotEmpty)
            Container(
              margin: const EdgeInsets.only(top: 12, bottom: 16),
              padding: const EdgeInsets.all(24),
              decoration: BoxDecoration(color: Bs.light, borderRadius: BorderRadius.circular(16)),
              child: Column(
                children: [
                  const Text('SENTENCE TO SPEAK', style: TextStyle(fontSize: 12, letterSpacing: 1, fontWeight: FontWeight.w600, color: Bs.secondary)),
                  const SizedBox(height: 8),
                  Text('"$_target"', textAlign: TextAlign.center, style: const TextStyle(fontSize: 24, fontWeight: FontWeight.w800, color: Bs.dark, height: 1.3)),
                ],
              ),
            ),
          const SizedBox(height: 24),
          Center(child: MicButton(recording: _recording, onTap: _submitted ? null : _toggle)),
          const SizedBox(height: 16),
          Center(
            child: _recording
                ? const Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(Icons.fiber_manual_record, color: Bs.danger, size: 16),
                      SizedBox(width: 4),
                      Text('Recording... Speak now!', style: TextStyle(color: Bs.danger, fontWeight: FontWeight.w500)),
                    ],
                  )
                : Text(_transcript.isNotEmpty ? 'Tap to Re-record' : 'Tap Microphone to Start', style: const TextStyle(color: Bs.secondary, fontWeight: FontWeight.w500)),
          ),
          const SizedBox(height: 24),
          if (_transcript.isNotEmpty)
            FadeIn(
              child: Container(
                margin: const EdgeInsets.only(bottom: 24),
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(16), border: Border.all(color: Bs.border)),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Row(children: [
                      Icon(Icons.chat, color: Bs.primary, size: 14),
                      SizedBox(width: 6),
                      Text('Transcribed Speech:', style: TextStyle(color: Bs.secondary, fontWeight: FontWeight.w800, fontSize: 12.8)),
                    ]),
                    const SizedBox(height: 6),
                    Text('"$_transcript"', style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w500, color: Bs.dark)),
                  ],
                ),
              ),
            ),
          if (score != null)
            FadeIn(
              child: Container(
                margin: const EdgeInsets.only(bottom: 24),
                padding: const EdgeInsets.all(24),
                decoration: BoxDecoration(color: scoreColor.withValues(alpha: 0.1), borderRadius: BorderRadius.circular(16)),
                child: Column(
                  children: [
                    Text(
                      score >= 70 ? 'Great Job! Excellent Pronunciation' : (score >= 40 ? 'Nice try! Speak clearly and try again' : 'Needs improvement'),
                      textAlign: TextAlign.center,
                      style: TextStyle(color: scoreColor, fontWeight: FontWeight.w800, fontSize: 18),
                    ),
                    const SizedBox(height: 8),
                    Row(
                      children: [
                        Expanded(
                          child: ClipRRect(
                            borderRadius: BorderRadius.circular(5),
                            child: LinearProgressIndicator(value: score / 100, minHeight: 10, color: scoreColor, backgroundColor: Colors.white54),
                          ),
                        ),
                        const SizedBox(width: 16),
                        Text('$score% Match', style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 17.6)),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          if (_transcript.isNotEmpty && !_submitted)
            GameButton(
              label: 'Submit Answer',
              gradient: const LinearGradient(colors: [Color(0xFFEF4444), Color(0xFFB91C1C)]),
              padding: const EdgeInsets.symmetric(vertical: 16),
              expand: true,
              onTap: _submit,
            ),
          if (_submitted && str(a['explanation']).isNotEmpty) ExplanationBox(str(a['explanation']), title: 'Explanation / Tips'),
        ],
      ),
    );
  }
}
