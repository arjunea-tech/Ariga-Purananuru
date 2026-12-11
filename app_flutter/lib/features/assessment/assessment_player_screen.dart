import 'dart:async';
import 'dart:math' as math;

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/network/api_exception.dart';
import '../../core/utils/json.dart';
import '../../shared/ui/bs.dart';
import '../../shared/ui/common.dart';
import '../activities/activity_kit.dart';
import '../activities/activity_renderer.dart';
import '../auth/state/auth_controller.dart';
import '../learning/data/learning_repository.dart';

enum _State { start, active, results, error }

const _page = Color(0xFF212529);
const _glass = Color(0xB31E293B);
const _muted = Color(0xFF94A3B8);

/// `/assessment/:id`: the dark standalone exam player.
class AssessmentPlayerScreen extends ConsumerStatefulWidget {
  const AssessmentPlayerScreen({super.key, required this.assessmentId});

  final String assessmentId;

  @override
  ConsumerState<AssessmentPlayerScreen> createState() => _AssessmentPlayerScreenState();
}

class _AssessmentPlayerScreenState extends ConsumerState<AssessmentPlayerScreen> {
  Map<String, dynamic>? _exam;
  List<Map<String, dynamic>> _questions = [];
  _State _state = _State.start;
  String? _error;
  int _idx = 0;
  final Map<Object?, Object?> _answers = {};
  int _timeLeft = 0;
  Timer? _timer;
  Map<String, dynamic>? _results;
  bool _submitting = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  Future<void> _load() async {
    try {
      final data = await ref.read(learningRepositoryProvider).assessment(widget.assessmentId);
      if (!mounted) return;
      setState(() {
        _exam = data;
        _questions = asMapList(data['questions']);
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _error = e is ApiException && e.statusCode == 404 ? 'Assessment not found.' : 'Failed to load assessment details. Please try again.';
        _state = _State.error;
      });
    }
  }

  int get _duration => asInt(_exam?['duration_minutes']);

  void _start() {
    final exam = _exam;
    if (exam == null) return;
    var qs = shuffled(asMapList(exam['questions']));
    if (qs.length > 10) qs = qs.sublist(0, 10);
    _questions = [for (final q in qs) {...q, 'options': shuffled(asMapList(q['options']))}];
    setState(() {
      _state = _State.active;
      _idx = 0;
      _answers.clear();
    });
    if (_duration > 0) {
      _timeLeft = _duration * 60;
      _timer?.cancel();
      _timer = Timer.periodic(const Duration(seconds: 1), (_) {
        if (!mounted) return;
        setState(() {
          if (_timeLeft <= 1) {
            _timeLeft = 0;
            _timer?.cancel();
            _submit();
          } else {
            _timeLeft--;
          }
        });
      });
    }
  }

  String get _clock => '${_timeLeft ~/ 60}:${(_timeLeft % 60).toString().padLeft(2, '0')}';

  void _onAnswered(Map<String, dynamic> e) {
    if (e['type'] == 'mcq' && e['selectedOptionId'] != null) _answers[e['questionId']] = e['selectedOptionId'];
  }

  Future<void> _submit() async {
    _timer?.cancel();
    final exam = _exam;
    if (exam == null || _submitting) return;
    _submitting = true;
    final auth = ref.read(authControllerProvider);
    final body = {
      'user_id': auth is SignedIn ? auth.user.id : 1,
      'answers': [for (final q in _questions) {'question_id': q['id'], 'selected_option_id': _answers[q['id']] ?? 0}],
    };
    try {
      final res = await ref.read(learningRepositoryProvider).submitAssessment(exam['id'] ?? widget.assessmentId, body);
      if (!mounted) return;
      setState(() {
        _results = {
          'score': asInt(res['score']),
          'passed': truthy(res['passed']),
          'total_questions': asInt(res['total_questions']),
          'correct_answers': asInt(res['correct_answers']),
          'pass_percentage': asInt(res['pass_percentage']),
        };
        _state = _State.results;
      });
    } catch (_) {
      if (mounted) _localFallback();
    } finally {
      _submitting = false;
    }
  }

  void _localFallback() {
    var correct = 0;
    for (final q in _questions) {
      final opt = asMapList(q['options']).where((o) => truthy(o['is_correct'])).firstOrNull;
      if (opt != null && opt['id'] == _answers[q['id']]) correct++;
    }
    final total = _questions.length;
    final score = total > 0 ? (correct / total * 100).round() : 0;
    final pass = asInt(_exam?['pass_percentage']);
    setState(() {
      _results = {'score': score, 'passed': score >= pass, 'total_questions': total, 'correct_answers': correct, 'pass_percentage': pass};
      _state = _State.results;
    });
  }

  void _backToCourse() => context.go('/learn');

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: _page,
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 40),
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 800),
              child: DefaultTextStyle.merge(
                style: const TextStyle(color: Colors.white),
                child: switch (_state) {
                  _State.start => _exam == null ? const Padding(padding: EdgeInsets.only(top: 80), child: Center(child: CircularProgressIndicator())) : _startView(_exam!),
                  _State.active => _activeView(),
                  _State.error => _errorView(),
                  _State.results => _resultsView(_results!),
                },
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _glassBox({required Widget child, EdgeInsets padding = const EdgeInsets.all(40)}) => FadeIn(
    offset: 15,
    duration: const Duration(milliseconds: 400),
    child: Container(
      width: double.infinity,
      padding: padding,
      decoration: BoxDecoration(
        color: _glass,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: Bs.secondary),
        boxShadow: const [BoxShadow(color: Color(0x40000000), blurRadius: 40, offset: Offset(0, 10))],
      ),
      child: child,
    ),
  );

  Widget _circleIcon(IconData icon, Color color, double size) => Container(
    width: size,
    height: size,
    decoration: BoxDecoration(color: color.withValues(alpha: 0.25), shape: BoxShape.circle),
    child: Icon(icon, color: color, size: size * 0.45),
  );

  Widget _startView(Map<String, dynamic> exam) {
    Widget stat(String label, String value, Color color) => Container(
      width: 150,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(color: _page.withValues(alpha: 0.5), borderRadius: BorderRadius.circular(8), border: Border.all(color: Bs.secondary)),
      child: Column(
        children: [
          Text(label.toUpperCase(), style: const TextStyle(color: Bs.secondary, fontSize: 12, fontWeight: FontWeight.w700, letterSpacing: 1)),
          const SizedBox(height: 4),
          Text(value, style: TextStyle(color: color, fontSize: 22, fontWeight: FontWeight.w700)),
        ],
      ),
    );
    final desc = str(exam['description'],
        'Welcome to the evaluation. Complete this timed standalone test to assess your fluency and unlock subsequent chapters.');
    return _glassBox(
      child: Column(
        children: [
          _circleIcon(Icons.verified_outlined, Bs.primary, 80),
          const SizedBox(height: 24),
          Text(str(exam['title']), textAlign: TextAlign.center, style: const TextStyle(fontSize: 32, fontWeight: FontWeight.w700)),
          const SizedBox(height: 16),
          Text(desc, textAlign: TextAlign.center, style: const TextStyle(color: Bs.secondary, fontSize: 19)),
          const SizedBox(height: 40),
          Wrap(
            alignment: WrapAlignment.center,
            spacing: 16,
            runSpacing: 16,
            children: [
              stat('Questions', '${asList(exam['questions']).length}', Bs.primary),
              stat('Duration', _duration > 0 ? '$_duration min' : 'Untimed', Bs.warning),
              stat('Passing Score', '${asInt(exam['pass_percentage'])}%', Bs.success),
            ],
          ),
          const SizedBox(height: 40),
          GameButton(
            label: 'Start Attempt',
            icon: Icons.play_arrow,
            trailingIcon: true,
            fontSize: 19,
            padding: const EdgeInsets.symmetric(horizontal: 48, vertical: 16),
            gradient: const LinearGradient(colors: [Color(0xFF3B82F6), Color(0xFF1D4ED8)]),
            shadow: shadowLg,
            onTap: _start,
          ),
        ],
      ),
    );
  }

  Widget _activeView() {
    if (_questions.isEmpty) return const SizedBox.shrink();
    final q = _questions[_idx];
    final last = _idx >= _questions.length - 1;
    return FadeIn(
      offset: 15,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(
                child: Text.rich(
                  TextSpan(
                    style: const TextStyle(color: Bs.secondary, fontWeight: FontWeight.w500),
                    children: [
                      const TextSpan(text: 'Question '),
                      TextSpan(text: '${_idx + 1}', style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w700)),
                      TextSpan(text: ' of ${_questions.length}'),
                    ],
                  ),
                ),
              ),
              if (_duration > 0) _timerPill(),
            ],
          ),
          const SizedBox(height: 24),
          Container(
            height: 8,
            decoration: BoxDecoration(color: _page, borderRadius: BorderRadius.circular(999)),
            alignment: Alignment.centerLeft,
            child: AnimatedFractionallySizedBox(
              duration: const Duration(milliseconds: 400),
              widthFactor: (_idx + 1) / _questions.length,
              child: Container(decoration: BoxDecoration(borderRadius: BorderRadius.circular(999), gradient: const LinearGradient(colors: [Color(0xFF3B82F6), Color(0xFF10B981)]))),
            ),
          ),
          const SizedBox(height: 24),
          _glassBox(
            padding: const EdgeInsets.all(24),
            child: ActivityRenderer(key: ValueKey('q${q['id']}-$_idx'), activity: q, onAnswered: _onAnswered),
          ),
          const SizedBox(height: 24),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              _navButton('Back', Icons.arrow_back, _idx == 0 ? null : () => setState(() => _idx--), leading: true),
              if (!last)
                _navButton('Next', Icons.arrow_forward, () => setState(() => _idx++))
              else
                GameButton(
                  label: 'Submit Exam',
                  icon: Icons.send,
                  trailingIcon: true,
                  padding: const EdgeInsets.symmetric(horizontal: 40, vertical: 16),
                  gradient: const LinearGradient(colors: [Color(0xFF10B981), Color(0xFF059669)]),
                  onTap: _submit,
                ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _timerPill() {
    final warn = _timeLeft < 60;
    final color = warn ? const Color(0xFFEF4444) : const Color(0xFF3B82F6);
    final pill = Container(
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 8),
      decoration: BoxDecoration(color: const Color(0xCC1E293B), borderRadius: BorderRadius.circular(50), border: Border.all(color: warn ? color : Colors.white.withValues(alpha: 0.15))),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(Icons.schedule, size: 16, color: color),
          const SizedBox(width: 8),
          Text(_clock, style: TextStyle(color: color, fontWeight: FontWeight.w700)),
        ],
      ),
    );
    return warn ? Floating(dy: 0, scale: 0.05, period: const Duration(seconds: 1), child: pill) : pill;
  }

  Widget _navButton(String label, IconData icon, VoidCallback? onTap, {bool leading = false}) => Opacity(
    opacity: onTap == null ? 0.4 : 1,
    child: Pressable(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 10),
        decoration: BoxDecoration(color: const Color(0xCC1E293B), borderRadius: BorderRadius.circular(999), border: Border.all(color: Colors.white.withValues(alpha: 0.1))),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (leading) ...[Icon(icon, color: Colors.white, size: 18), const SizedBox(width: 8)],
            Text(label, style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w600)),
            if (!leading) ...[const SizedBox(width: 8), Icon(icon, color: Colors.white, size: 18)],
          ],
        ),
      ),
    ),
  );

  Widget _errorView() => _glassBox(
    child: Column(
      children: [
        _circleIcon(Icons.warning_rounded, Bs.danger, 80),
        const SizedBox(height: 24),
        const Text('Error', style: TextStyle(fontSize: 32, fontWeight: FontWeight.w700)),
        const SizedBox(height: 16),
        Text(_error ?? 'The requested assessment could not be loaded.', textAlign: TextAlign.center, style: const TextStyle(color: Bs.secondary, fontSize: 19)),
        const SizedBox(height: 40),
        GameButton(
          label: 'Back to Course',
          icon: Icons.arrow_back,
          color: Colors.transparent,
          border: Border.all(color: Bs.light),
          fontSize: 19,
          padding: const EdgeInsets.symmetric(horizontal: 40, vertical: 16),
          onTap: _backToCourse,
        ),
      ],
    ),
  );

  Widget _resultsView(Map<String, dynamic> r) {
    final score = asInt(r['score']);
    final passed = truthy(r['passed']);
    Widget summary(String label, String value, Color color) => Expanded(
      child: Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(color: _page.withValues(alpha: 0.4), borderRadius: BorderRadius.circular(8), border: Border.all(color: Bs.secondary)),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(label, style: const TextStyle(color: Bs.secondary, fontSize: 13)),
            Text(value, style: TextStyle(color: color, fontSize: 20, fontWeight: FontWeight.w700)),
          ],
        ),
      ),
    );
    return _glassBox(
      child: Column(
        children: [
          SizedBox(
            width: 160,
            height: 160,
            child: Stack(
              alignment: Alignment.center,
              children: [
                TweenAnimationBuilder<double>(
                  tween: Tween(begin: 0, end: score / 100),
                  duration: const Duration(milliseconds: 1000),
                  curve: Curves.easeOut,
                  builder: (context, v, _) => CustomPaint(size: const Size(160, 160), painter: _Ring(v, passed ? const Color(0xFF10B981) : const Color(0xFFF59E0B))),
                ),
                Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text('$score%', style: const TextStyle(fontSize: 36, fontWeight: FontWeight.w800)),
                    const Text('SCORE', style: TextStyle(fontSize: 12, color: _muted, letterSpacing: 1.6)),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(height: 24),
          PopIn(
            from: 0.9,
            child: Column(
              children: [
                _circleIcon(passed ? Icons.emoji_events : Icons.assignment_late_outlined, passed ? Bs.success : Bs.warning, 70),
                const SizedBox(height: 16),
                Text(passed ? 'Congratulations!' : 'Keep Practicing!', style: TextStyle(fontSize: 32, fontWeight: FontWeight.w700, color: passed ? Bs.success : Bs.warning)),
                const SizedBox(height: 8),
                Text(
                  passed
                      ? 'Outstanding job! You passed the evaluation with flying colors. Keep up the amazing work!'
                      : "You're making progress, but you haven't quite met the passing score of ${asInt(r['pass_percentage'])}% yet. Review your answers and try again!",
                  textAlign: TextAlign.center,
                  style: const TextStyle(color: Bs.secondary, fontSize: 19),
                ),
              ],
            ),
          ),
          const SizedBox(height: 40),
          const Divider(color: Bs.secondary),
          const SizedBox(height: 24),
          const Align(alignment: Alignment.centerLeft, child: Text('Summary of Attempt', style: TextStyle(fontSize: 22, fontWeight: FontWeight.w700))),
          const SizedBox(height: 24),
          Row(
            children: [
              summary('Total Questions', '${asInt(r['total_questions'])}', Colors.white),
              const SizedBox(width: 16),
              summary('Correct Answers', '${asInt(r['correct_answers'])}', Bs.success),
            ],
          ),
          const SizedBox(height: 40),
          Wrap(
            alignment: WrapAlignment.center,
            spacing: 16,
            runSpacing: 16,
            children: [
              GameButton(
                label: 'Retry Attempt',
                icon: Icons.refresh,
                padding: const EdgeInsets.symmetric(horizontal: 40, vertical: 16),
                gradient: const LinearGradient(colors: [Color(0xFFF59E0B), Color(0xFFD97706)]),
                onTap: () => setState(() {
                  _state = _State.start;
                  _questions = asMapList(_exam?['questions']);
                }),
              ),
              GameButton(
                label: 'Back to Course',
                icon: Icons.home_outlined,
                color: Colors.white.withValues(alpha: 0.1),
                border: Border.all(color: Colors.white.withValues(alpha: 0.1)),
                shadow: const [],
                padding: const EdgeInsets.symmetric(horizontal: 40, vertical: 16),
                onTap: _backToCourse,
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _Ring extends CustomPainter {
  _Ring(this.value, this.color);

  final double value;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final stroke = size.width * 8 / 100;
    final rr = size.width * 45 / 100;
    final c = size.center(Offset.zero);
    canvas.drawCircle(c, rr, Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = stroke
      ..color = Colors.white.withValues(alpha: 0.05));
    canvas.drawArc(Rect.fromCircle(center: c, radius: rr), -math.pi / 2, 2 * math.pi * value, false, Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = stroke
      ..strokeCap = StrokeCap.round
      ..color = color);
  }

  @override
  bool shouldRepaint(covariant _Ring old) => old.value != value || old.color != color;
}
