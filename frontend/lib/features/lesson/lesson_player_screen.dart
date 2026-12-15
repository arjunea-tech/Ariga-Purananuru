import 'dart:async';
import 'dart:math' as math;

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/audio/sfx.dart';
import '../../core/config/env.dart';
import '../../core/network/api_exception.dart';
import '../../core/utils/json.dart';
import '../../shared/ui/bs.dart';
import '../../shared/ui/common.dart';
import '../../shared/ui/video_dialog.dart';
import '../activities/activity_renderer.dart';
import '../learning/data/learning_providers.dart';
import '../learning/data/learning_repository.dart';
import 'lesson_builder.dart';

enum _Feedback { correct, incorrect }

/// The course player in its lesson views (`course-player` + `kids-lesson-player`):
/// `view=content` plays a chapter's reading pages, `view=game-mode` plays a
/// level's activities of one game type.
class LessonPlayerScreen extends ConsumerStatefulWidget {
  const LessonPlayerScreen({super.key, required this.courseId, this.chapterId, this.view = 'content', this.moduleId, this.gameType});

  final int courseId;
  final int? chapterId;
  final String view;
  final String? moduleId;
  final String? gameType;

  bool get isGameMode => view == 'game-mode';

  @override
  ConsumerState<LessonPlayerScreen> createState() => _LessonPlayerScreenState();
}

class _LessonPlayerScreenState extends ConsumerState<LessonPlayerScreen> {
  List<LessonStep> _sequence = [];
  bool _loading = true;
  int _index = 0;
  int _page = 0;
  bool _finished = false;
  bool _gameOver = false;
  int _hearts = 5;
  int _refill = 0;
  Timer? _refillTimer;
  _Feedback? _feedback;
  bool _desert = false;
  int? _chapterId;

  /// Bumped on every step change so activity widgets start fresh.
  int _stepVersion = 0;

  LearningRepository get _repo => ref.read(learningRepositoryProvider);

  LessonStep? get _step => _index >= 0 && _index < _sequence.length ? _sequence[_index] : null;

  @override
  void initState() {
    super.initState();
    _chapterId = widget.chapterId;
    _load();
  }

  @override
  void dispose() {
    _refillTimer?.cancel();
    super.dispose();
  }

  Future<void> _load() async {
    try {
      final structure = await _repo.playerStructure(widget.courseId);
      final levels = asMapList(structure['levels']);

      if (widget.isGameMode) {
        final level = levels.where((l) => str(l['id']) == widget.moduleId || str(l['name']) == widget.moduleId || str(l['id']) == '101').firstOrNull ??
            levels.firstOrNull;
        _desert = level != null && levels.indexOf(level).isOdd;
        final chapterIds = asMapList(level?['chapters']).map((c) => asInt(c['id'])).toList();
        final chapters = await Future.wait(chapterIds.map((id) async {
          try {
            return await ref.read(resolvedChapterProvider(id).future);
          } catch (_) {
            return null;
          }
        }));
        _sequence = gameModeSequence(chapters.whereType<ResolvedChapter>().toList(), widget.gameType ?? '');
      } else if (_chapterId != null) {
        final idx = levels.indexWhere((l) => asMapList(l['chapters']).any((c) => asInt(c['id']) == _chapterId));
        _desert = idx >= 0 && idx.isOdd;
        final chapter = await ref.read(resolvedChapterProvider(_chapterId!).future);
        final contents = widget.view == 'content' ? filterLessonContents(chapter.contents) : chapter.contents;
        _sequence = generateLessonSequence(contents, chapter.assessments, contentView: widget.view == 'content');
      }
    } catch (_) {
      _sequence = [];
    }
    if (mounted) setState(() => _loading = false);
  }

  // ---- Navigation ---------------------------------------------------------

  void _next() {
    setState(() {
      if (_index < _sequence.length - 1) {
        _index++;
        _stepVersion++;
      } else {
        _finished = true;
      }
      _page = 0;
      _feedback = null;
    });
  }

  void _prev() {
    if (_index <= 0) return;
    setState(() {
      _index--;
      _stepVersion++;
      _page = 0;
      _finished = false;
      _feedback = null;
    });
  }

  void _nextPage() {
    final step = _step;
    if (step != null && step.type == StepType.reading && _page < step.pages.length - 1) {
      setState(() => _page++);
    } else {
      _next();
    }
  }

  void _prevPage() {
    if (_page > 0) {
      setState(() => _page--);
    } else if (_index > 0) {
      _prev();
    }
  }

  void _quit() => context.pop();

  // ---- Activities -------------------------------------------------------------

  void _onAnswered(Map<String, dynamic> event) {
    if (!event.containsKey('isCorrect')) return;
    final correct = event['isCorrect'] == true;
    setState(() => _feedback = correct ? _Feedback.correct : _Feedback.incorrect);

    if (correct) {
      Sfx.success();
      fireConfetti(context, origin: const Alignment(0, 0.6), colors: const [Color(0xFF4ADE80), Color(0xFFFCD34D), Color(0xFF3B82F6)], particles: 60);
    } else {
      Sfx.error();
      setState(() => _hearts = math.max(0, _hearts - 1));
      if (_hearts == 0) {
        setState(() {
          _gameOver = true;
          _refill = 30;
        });
        _refillTimer?.cancel();
        _refillTimer = Timer.periodic(const Duration(seconds: 1), (t) {
          if (!mounted) return t.cancel();
          if (_refill > 0) {
            setState(() => _refill--);
          } else {
            t.cancel();
          }
        });
      }
    }

    _repo.recordActivity({
      'activity_type': 'activity',
      'mode': 'lesson',
      'course_id': widget.courseId,
      'content_id': _step?.chapterId ?? _chapterId,
      'activity_id': _step?.activityId ?? '$_index',
      'score': correct ? 1 : 0,
      'total': 1,
    }).then((res) {
      if (!mounted) return;
      final xp = asInt(res['xp_earned']);
      if (xp > 0) _showXpFloat(xp);
      if (truthy(res['streak_extended'])) {
        Sfx.success();
        fireSideConfetti(context, colors: const [Color(0xFFFF9900), Color(0xFFFF0000), Color(0xFFFFFF00)], duration: const Duration(seconds: 3));
      }
    }).catchError((_) {});
  }

  void _showXpFloat(int xp) {
    final overlay = Overlay.maybeOf(context, rootOverlay: true);
    if (overlay == null) return;
    late OverlayEntry entry;
    entry = OverlayEntry(
      builder: (_) => IgnorePointer(
        child: Align(
          alignment: const Alignment(0, 0.6),
          child: TweenAnimationBuilder<double>(
            tween: Tween(begin: 0, end: 1),
            duration: const Duration(milliseconds: 1500),
            curve: Curves.easeOut,
            onEnd: () => entry.remove(),
            builder: (_, t, child) => Transform.translate(offset: Offset(0, -100 * t), child: Opacity(opacity: 1 - t, child: child)),
            child: Text(
              '⭐ +$xp XP',
              style: const TextStyle(
                color: Color(0xFFFBBF24),
                fontWeight: FontWeight.w800,
                fontSize: 32,
                decoration: TextDecoration.none,
                shadows: [Shadow(color: Color(0x4D000000), blurRadius: 6, offset: Offset(0, 4))],
              ),
            ),
          ),
        ),
      ),
    );
    overlay.insert(entry);
  }

  void _continueFromFeedback() {
    final state = _feedback;
    setState(() => _feedback = null);
    final current = _step;

    if (state == _Feedback.incorrect && _hearts > 0 && current != null) {
      final clone = current.retry();
      setState(() {
        final seq = [..._sequence];
        final firstAssessment = seq.indexWhere((s) => s.type == StepType.assessment);
        final end = firstAssessment == -1 ? seq.length : firstAssessment;
        final hasRemediation = seq.sublist(0, end).any((s) => s.title == remediationTitle);
        seq.insertAll(end, [if (!hasRemediation) remediationStep(), clone]);
        _sequence = seq;
      });
    }
    if (_hearts > 0) _next();
  }

  void _retry() {
    if (_refill > 0) return;
    setState(() {
      _hearts = 5;
      _gameOver = false;
      _feedback = null;
      _stepVersion++;
    });
  }

  // ---- Finish -------------------------------------------------------------------

  Future<void> _finish() async {
    Sfx.success();
    fireSideConfetti(context);
    final router = GoRouter.of(context);
    final rootContext = Navigator.of(context, rootNavigator: true).context;

    Map<String, dynamic>? rewards;
    String? error;
    final chapterId = _chapterId;
    final complete = chapterId == null
        ? Future<void>.value()
        : _repo.completeChapter(chapterId).then((res) => rewards = asMap(res['rewards'])).catchError((Object e) {
            error = e is ApiException ? e.message : 'Your progress could not be saved.';
            return <String, dynamic>{};
          });

    await Future.wait([complete, Future<void>.delayed(const Duration(seconds: 2))]);
    ref.invalidate(dashboardProvider);
    if (!mounted) return;
    if (router.canPop()) router.pop();

    final message = error;
    if (message != null && rootContext.mounted) {
      ScaffoldMessenger.maybeOf(rootContext)?.showSnackBar(SnackBar(content: Text(message)));
    }

    final r = rewards;
    if (r != null && asInt(r['xp_earned']) > 0 && rootContext.mounted) {
      Sfx.success();
      showDialog<void>(context: rootContext, builder: (_) => _RewardDialog(rewards: r));
    }
  }

  // ---- Build ----------------------------------------------------------------------

  @override
  Widget build(BuildContext context) {
    final bg = _desert ? const Color(0xFFFDF5E6) : const Color(0xFFF0FDF4);
    final dot = _desert ? const Color(0xFFF4E3CF) : const Color(0xFFDCFCE7);
    final step = _step;
    final isReading = step?.type == StepType.reading;
    final padTop = MediaQuery.paddingOf(context).top;
    final padBottom = MediaQuery.paddingOf(context).bottom;
    final tight = isReading || step?.type == StepType.activity || _finished;

    return Scaffold(
      backgroundColor: bg,
      body: CustomPaint(
        painter: _DotsPainter(dot),
        child: Stack(
          children: [
            Positioned.fill(
              child: Padding(
                padding: EdgeInsets.only(
                  top: isReading ? math.max(10, padTop) : math.max(20, padTop + 4),
                  bottom: (tight ? 10 : 110) + padBottom,
                  left: isReading ? 0 : 8,
                  right: isReading ? 0 : 8,
                ),
                child: _main(step),
              ),
            ),
            if (_sequence.isNotEmpty && !_gameOver) _bottomBar(step, padBottom),
          ],
        ),
      ),
    );
  }

  Widget _main(LessonStep? step) {
    if (_sequence.isEmpty) {
      if (_loading) return const Center(child: MascotLoading(message: 'Loading your adventure...'));
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Text('🗺️', style: TextStyle(fontSize: 80)),
              const SizedBox(height: 24),
              Text(widget.isGameMode ? 'No Activities Yet!' : 'No Content Yet!',
                  style: const TextStyle(fontSize: 26, fontWeight: FontWeight.w800, color: Bs.dark)),
              const SizedBox(height: 8),
              Text(
                widget.isGameMode
                    ? "This chapter doesn't have any activities mapped to it yet."
                    : "This chapter doesn't have any reading lessons mapped to it yet.",
                textAlign: TextAlign.center,
                style: const TextStyle(color: Bs.secondary, fontSize: 16),
              ),
              const SizedBox(height: 24),
              _PillButton(
                label: 'Back to Map',
                icon: Icons.arrow_circle_left,
                color: Bs.warning,
                textColor: Bs.dark,
                border: Colors.white,
                onTap: _quit,
              ),
            ],
          ),
        ),
      );
    }
    if (_finished) return const _LessonComplete();
    if (_gameOver) return _gameOverView();
    if (step == null) return const SizedBox.shrink();

    final child = switch (step.type) {
      StepType.reading => _ReadingCard(
          step: step,
          stepNumber: _index + 1,
          page: _page,
          canGoBack: !(_page == 0 && _index == 0),
          onPrev: _prevPage,
          onNext: _nextPage,
          onDot: (i) => setState(() => _page = i),
        ),
      StepType.remediation => _RemediationCard(step: step, onGo: _next),
      StepType.activity => _activity(step),
      StepType.assessment => _AssessmentCard(onStart: () => _onAnswered({'isCorrect': true})),
      StepType.video => _VideoCard(step: step),
      StepType.pdf => _PdfCard(step: step),
      _ => const SizedBox.shrink(),
    };
    return AnimatedSwitcher(
      duration: const Duration(milliseconds: 300),
      transitionBuilder: (c, a) => ScaleTransition(scale: Tween(begin: 0.9, end: 1.0).animate(a), child: FadeTransition(opacity: a, child: c)),
      child: KeyedSubtree(key: ValueKey('$_index-$_stepVersion'), child: child),
    );
  }

  Widget _activity(LessonStep step) {
    final activity = step.activity;
    final renderer = ActivityRenderer(key: ValueKey('act-$_index-$_stepVersion'), activity: activity, onAnswered: _onAnswered);
    if (ActivityRenderer.isFullScreen(activity)) return renderer;

    // `.premium-activity-card`: fills the stage; the game scrolls inside it.
    final border = _desert ? const Color(0xFFF4A460) : const Color(0xFFFBC02D);
    return Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 1000),
        child: Container(
          width: double.infinity,
          height: double.infinity,
          margin: const EdgeInsets.all(4),
          decoration: BoxDecoration(
            color: _desert ? const Color(0xFFFFF8E1) : const Color(0xFFFFF9C4),
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: border, width: 6),
            boxShadow: shadowLg,
          ),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(10),
            child: SingleChildScrollView(padding: const EdgeInsets.all(8), child: renderer),
          ),
        ),
      ),
    );
  }

  Widget _gameOverView() {
    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 48),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 500),
          child: Column(
            children: [
              const Icon(Icons.heart_broken, color: Bs.danger, size: 96, shadows: [Shadow(color: Color(0xFFC62828), offset: Offset(0, 4))]),
              const SizedBox(height: 24),
              const Text('Out of Hearts!', style: TextStyle(fontSize: 30, fontWeight: FontWeight.w800, color: Bs.dark)),
              const SizedBox(height: 16),
              const Text(
                'You made too many mistakes. Take a deep breath! Hearts will refill in:',
                textAlign: TextAlign.center,
                style: TextStyle(fontSize: 20, color: Bs.secondary),
              ),
              const SizedBox(height: 24),
              _Pulse(
                active: _refill <= 10,
                child: Container(
                  width: 120,
                  height: 120,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: Colors.white,
                    shape: BoxShape.circle,
                    border: Border.all(color: Bs.warning, width: 4),
                    boxShadow: shadowLg,
                  ),
                  child: Text('$_refill', style: const TextStyle(fontSize: 48, fontWeight: FontWeight.w900, color: Color(0xFFDC2626))),
                ),
              ),
              const SizedBox(height: 48),
              SizedBox(
                width: double.infinity,
                child: _PillButton(
                  label: _refill > 0 ? 'Waiting...' : 'Continue!',
                  icon: _refill > 0 ? Icons.hourglass_bottom : Icons.favorite,
                  iconColor: Bs.danger,
                  color: Bs.warning,
                  textColor: Bs.dark,
                  border: Colors.white,
                  large: true,
                  onTap: _refill > 0 ? null : _retry,
                ),
              ),
              const SizedBox(height: 16),
              SizedBox(
                width: double.infinity,
                child: OutlinedButton(
                  onPressed: _quit,
                  style: OutlinedButton.styleFrom(
                    foregroundColor: Bs.secondary,
                    side: const BorderSide(color: Bs.secondary),
                    shape: const StadiumBorder(),
                    padding: const EdgeInsets.symmetric(vertical: 16),
                  ),
                  child: const Text('Quit to Map', style: TextStyle(fontWeight: FontWeight.w700, fontSize: 16)),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _bottomBar(LessonStep? step, double padBottom) {
    if (_feedback != null) {
      return Positioned(
        left: 0,
        right: 0,
        bottom: 15 + padBottom,
        child: Center(
          child: FractionallySizedBox(
            widthFactor: 0.95,
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 800),
              child: _FeedbackBanner(correct: _feedback == _Feedback.correct, onContinue: _continueFromFeedback),
            ),
          ),
        ),
      );
    }

    final bottom = math.max(20.0, padBottom + 20);
    final showPrev = _index > 0 && !_finished && step?.type != StepType.reading;
    final showNext = !_finished && step?.type != StepType.activity && step?.type != StepType.reading;
    return Positioned(
      left: 0,
      right: 0,
      bottom: bottom,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 20),
        child: Row(
          children: [
            if (showPrev)
              _NavButton(label: 'PREV', icon: Icons.chevron_left, leading: true, color: Bs.light, textColor: Bs.secondary, onTap: _prev),
            const Spacer(),
            if (_finished)
              _NavButton(label: 'FINISH', icon: Icons.check_circle_outline, color: Bs.success, textColor: Colors.white, onTap: _finish)
            else if (showNext)
              _NavButton(label: 'NEXT', icon: Icons.chevron_right, color: const Color(0xFF6366F1), textColor: Colors.white, onTap: _next),
          ],
        ),
      ),
    );
  }
}

// ---- Pieces --------------------------------------------------------------------------

class _DotsPainter extends CustomPainter {
  const _DotsPainter(this.color);
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()..color = color;
    for (double y = 0; y < size.height; y += 60) {
      for (double x = 0; x < size.width; x += 60) {
        canvas.drawCircle(Offset(x + 30, y + 30), 3, paint);
      }
    }
  }

  @override
  bool shouldRepaint(_DotsPainter old) => old.color != color;
}

class _Pulse extends StatefulWidget {
  const _Pulse({required this.child, this.active = true});
  final Widget child;
  final bool active;

  @override
  State<_Pulse> createState() => _PulseState();
}

class _PulseState extends State<_Pulse> with SingleTickerProviderStateMixin {
  late final _c = AnimationController(vsync: this, duration: const Duration(milliseconds: 1000))..repeat(reverse: true);

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (!widget.active) return widget.child;
    return FadeTransition(opacity: Tween(begin: 1.0, end: 0.5).animate(_c), child: widget.child);
  }
}

class _PillButton extends StatelessWidget {
  const _PillButton({
    required this.label,
    required this.icon,
    required this.color,
    required this.textColor,
    this.iconColor,
    this.border,
    this.large = false,
    this.onTap,
  });

  final String label;
  final IconData icon;
  final Color color;
  final Color textColor;
  final Color? iconColor;
  final Color? border;
  final bool large;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    return Pressable(
      onTap: onTap,
      child: Opacity(
        opacity: onTap == null ? 0.65 : 1,
        child: Container(
          padding: EdgeInsets.symmetric(horizontal: 24, vertical: large ? 16 : 10),
          decoration: BoxDecoration(
            color: color,
            borderRadius: BorderRadius.circular(999),
            border: border == null ? null : Border.all(color: border!, width: 2),
            boxShadow: shadowMd,
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(icon, color: iconColor ?? textColor, size: 20),
              const SizedBox(width: 8),
              Text(label, style: TextStyle(color: textColor, fontWeight: FontWeight.w800, fontSize: large ? 18 : 16)),
            ],
          ),
        ),
      ),
    );
  }
}

class _NavButton extends StatelessWidget {
  const _NavButton({required this.label, required this.icon, required this.color, required this.textColor, required this.onTap, this.leading = false});

  final String label;
  final IconData icon;
  final Color color;
  final Color textColor;
  final VoidCallback onTap;
  final bool leading;

  @override
  Widget build(BuildContext context) {
    final iconW = Icon(icon, color: textColor, size: 20);
    final text = Text(label, style: TextStyle(color: textColor, fontWeight: FontWeight.w800, fontSize: 17));
    return Pressable(
      onTap: onTap,
      child: Container(
        constraints: const BoxConstraints(minWidth: 100),
        padding: const EdgeInsets.symmetric(horizontal: 22, vertical: 10),
        decoration: BoxDecoration(
          color: color,
          borderRadius: BorderRadius.circular(999),
          border: Border(bottom: BorderSide(color: Color.lerp(color, Colors.black, 0.2)!, width: 3)),
          boxShadow: shadowLg,
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          mainAxisAlignment: MainAxisAlignment.center,
          children: leading ? [iconW, const SizedBox(width: 4), text] : [text, const SizedBox(width: 4), iconW],
        ),
      ),
    );
  }
}

class _FeedbackBanner extends StatefulWidget {
  const _FeedbackBanner({required this.correct, required this.onContinue});
  final bool correct;
  final VoidCallback onContinue;

  @override
  State<_FeedbackBanner> createState() => _FeedbackBannerState();
}

class _FeedbackBannerState extends State<_FeedbackBanner> with TickerProviderStateMixin {
  late final _enter = AnimationController(vsync: this, duration: const Duration(milliseconds: 600))..forward();
  late final _mascot = AnimationController(vsync: this, duration: const Duration(milliseconds: 600))..forward();
  late final _bob = AnimationController(vsync: this, duration: const Duration(milliseconds: 1500));

  @override
  void initState() {
    super.initState();
    if (widget.correct) {
      Future.delayed(const Duration(milliseconds: 600), () {
        if (mounted) _bob.repeat(reverse: true);
      });
    }
  }

  @override
  void dispose() {
    _enter.dispose();
    _mascot.dispose();
    _bob.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final ok = widget.correct;
    final fg = ok ? const Color(0xFF198754) : Bs.danger;
    final mascot = AnimatedBuilder(
      animation: Listenable.merge([_mascot, _bob]),
      builder: (_, child) {
        if (ok) {
          final t = Curves.easeOutBack.transform(_mascot.value);
          final bob = Curves.easeInOut.transform(_bob.value);
          return Transform.translate(
            offset: Offset(0, 50 * (1 - t) - 8 * bob),
            child: Transform.rotate(angle: (-15 + 25 * t) * (1 - bob) * math.pi / 180, alignment: Alignment.bottomCenter, child: child),
          );
        }
        final shake = _mascot.value < 1 ? math.sin(_mascot.value * math.pi * 10) : 0.0;
        return Transform.translate(
          offset: Offset(15 * shake, 0),
          child: Transform.rotate(angle: 20 * shake * math.pi / 180, alignment: Alignment.bottomCenter, child: child),
        );
      },
      child: ok
          ? Image.asset('assets/images/mascot.png', height: 70)
          : ColorFiltered(
              colorFilter: const ColorFilter.matrix([
                0.55, 0.45, 0.1, 0, 0, //
                0.3, 0.6, 0.1, 0, 0,
                0.25, 0.35, 0.4, 0, 0,
                0, 0, 0, 1, 0,
              ]),
              child: Image.asset('assets/images/mascot.png', height: 70),
            ),
    );

    return ScaleTransition(
      scale: CurvedAnimation(parent: _enter, curve: Curves.elasticOut),
      child: Container(
        padding: const EdgeInsets.fromLTRB(12, 10, 12, 10),
        decoration: BoxDecoration(
          color: ok ? const Color(0xFFD7FFB8) : const Color(0xFFFEE2E2),
          borderRadius: BorderRadius.circular(32),
          border: Border.all(color: ok ? const Color(0xFFBBF7D0) : const Color(0xFFFECACA), width: 3),
          boxShadow: [softShadow(ok ? const Color(0x4D4ADE80) : const Color(0x4DF87171), blur: 25, y: 10)],
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Row(
              children: [
                mascot,
                const SizedBox(width: 8),
                Container(
                  width: 45,
                  height: 45,
                  decoration: const BoxDecoration(color: Colors.white, shape: BoxShape.circle, boxShadow: shadowSm),
                  child: Icon(ok ? Icons.check_rounded : Icons.close_rounded, color: fg, size: 32, weight: 900),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(ok ? 'Awesome!' : 'Not quite right', style: TextStyle(color: fg, fontWeight: FontWeight.w800, fontSize: 22)),
                      Text.rich(
                        TextSpan(children: [
                          TextSpan(text: ok ? 'You got it right. ' : "Let's try that again!"),
                          if (ok)
                            const TextSpan(
                              text: '+10 XP',
                              style: TextStyle(color: Bs.warning, shadows: [Shadow(color: Color(0x40000000), blurRadius: 2, offset: Offset(0, 1))]),
                            ),
                        ]),
                        style: TextStyle(color: fg.withValues(alpha: 0.75), fontWeight: FontWeight.w700, fontSize: 15),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            SizedBox(
              width: double.infinity,
              child: Pressable(
                onTap: widget.onContinue,
                child: Container(
                  padding: const EdgeInsets.symmetric(vertical: 10),
                  decoration: BoxDecoration(
                    color: ok ? Bs.success : Bs.danger,
                    borderRadius: BorderRadius.circular(999),
                    border: Border(bottom: BorderSide(color: ok ? const Color(0xFF16A34A) : const Color(0xFFDC2626), width: 3)),
                    boxShadow: shadowSm,
                  ),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Text(ok ? 'CONTINUE' : 'GOT IT', style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w800, fontSize: 17)),
                      const SizedBox(width: 6),
                      const Icon(Icons.arrow_forward, color: Colors.white, size: 18),
                    ],
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _LessonComplete extends StatelessWidget {
  const _LessonComplete();

  @override
  Widget build(BuildContext context) {
    Widget stat(String label, String value, Color color) => Container(
          constraints: const BoxConstraints(minWidth: 110, maxWidth: 140),
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: const Color(0xFF00E5FF), width: 2),
            boxShadow: shadowMd,
            color: Colors.white.withValues(alpha: 0.4),
          ),
          child: Column(
            children: [
              Text(label, style: const TextStyle(color: Bs.secondary, fontSize: 16, fontWeight: FontWeight.w600)),
              const SizedBox(height: 4),
              Text(value, style: TextStyle(color: color, fontSize: 26, fontWeight: FontWeight.w800)),
            ],
          ),
        );

    return Center(
      child: TweenAnimationBuilder<double>(
        tween: Tween(begin: 0.3, end: 1),
        duration: const Duration(milliseconds: 700),
        curve: Curves.elasticOut,
        builder: (_, s, child) => Transform.scale(scale: s, child: child),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Text('🏆', style: TextStyle(fontSize: 110, shadows: [Shadow(color: Color(0x66FFC107), blurRadius: 10, offset: Offset(0, 10))])),
            const SizedBox(height: 12),
            const Text(
              'Lesson Complete!',
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 40, fontWeight: FontWeight.w800, color: Bs.warning, shadows: [Shadow(color: Color(0xFFB08D00), offset: Offset(2, 2))]),
            ),
            const SizedBox(height: 16),
            Wrap(
              spacing: 12,
              runSpacing: 12,
              alignment: WrapAlignment.center,
              children: [stat('XP Gained', '+10', Bs.success), stat('Accuracy', '100%', Bs.primary)],
            ),
          ],
        ),
      ),
    );
  }
}

class _ReadingCard extends StatelessWidget {
  const _ReadingCard({
    required this.step,
    required this.stepNumber,
    required this.page,
    required this.canGoBack,
    required this.onPrev,
    required this.onNext,
    required this.onDot,
  });

  final LessonStep step;
  final int stepNumber;
  final int page;
  final bool canGoBack;
  final VoidCallback onPrev;
  final VoidCallback onNext;
  final ValueChanged<int> onDot;

  @override
  Widget build(BuildContext context) {
    final blocks = page < step.pages.length ? step.pages[page] : const <Map<String, dynamic>>[];
    final wide = MediaQuery.sizeOf(context).width >= 768;

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: const BoxDecoration(
        gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Colors.white, Color(0xFFFFFDF0)]),
      ),
      child: Column(
        children: [
          Container(
            padding: const EdgeInsets.only(bottom: 8),
            margin: const EdgeInsets.only(bottom: 8),
            decoration: const BoxDecoration(border: Border(bottom: BorderSide(color: Bs.border))),
            child: Row(
              children: [
                const Text('🌟', style: TextStyle(fontSize: 24)),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(step.title, style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w800, color: Bs.dark)),
                ),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
                  decoration: BoxDecoration(color: Bs.warning, borderRadius: BorderRadius.circular(999), boxShadow: shadowSm),
                  child: Text('பாடம் $stepNumber', style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w800, color: Bs.dark)),
                ),
              ],
            ),
          ),
          Expanded(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                if (wide)
                  Padding(
                    padding: const EdgeInsets.only(right: 12, bottom: 8),
                    child: Image.asset('assets/images/mascot.png', width: 130),
                  ),
                Expanded(
                  child: Container(
                    height: double.infinity,
                    padding: const EdgeInsets.all(8),
                    decoration: BoxDecoration(color: Colors.white.withValues(alpha: 0.9), borderRadius: BorderRadius.circular(16)),
                    child: SingleChildScrollView(
                      key: ValueKey(page),
                      child: DefaultTextStyle.merge(
                        style: const TextStyle(fontSize: 17, height: 1.6, color: Color(0xFF2D3436), fontWeight: FontWeight.w600, letterSpacing: 0.2),
                        child: Column(children: [for (final b in blocks) ReadingBlock(block: b)]),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              _CircleBtn(icon: Icons.chevron_left, onTap: canGoBack ? onPrev : null, light: true),
              const Spacer(),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
                decoration: BoxDecoration(color: Bs.light, borderRadius: BorderRadius.circular(999), border: Border.all(color: Bs.border)),
                child: Wrap(
                  spacing: 8,
                  children: [
                    for (var i = 0; i < math.max(1, step.pages.length); i++)
                      GestureDetector(
                        onTap: () => onDot(i),
                        child: AnimatedContainer(
                          duration: const Duration(milliseconds: 300),
                          height: 8,
                          width: i == page ? 24 : 8,
                          decoration: BoxDecoration(
                            color: i == page ? Bs.primary : Bs.secondary.withValues(alpha: 0.3),
                            borderRadius: BorderRadius.circular(999),
                          ),
                        ),
                      ),
                  ],
                ),
              ),
              const Spacer(),
              _CircleBtn(icon: Icons.chevron_right, onTap: onNext),
            ],
          ),
        ],
      ),
    );
  }
}

class _CircleBtn extends StatelessWidget {
  const _CircleBtn({required this.icon, required this.onTap, this.light = false});
  final IconData icon;
  final VoidCallback? onTap;
  final bool light;

  @override
  Widget build(BuildContext context) {
    return Pressable(
      onTap: onTap,
      child: Opacity(
        opacity: onTap == null ? 0.65 : 1,
        child: Container(
          width: 38,
          height: 38,
          decoration: BoxDecoration(
            color: light ? Bs.light : const Color(0xFF6C5CE7),
            shape: BoxShape.circle,
            border: Border.all(color: light ? const Color(0xFFDFE6E9) : const Color(0xFF6C5CE7), width: 2),
            boxShadow: shadowSm,
          ),
          child: Icon(icon, color: light ? Bs.secondary : Colors.white, size: 20),
        ),
      ),
    );
  }
}

/// One EditorJS block of a reading page (`renderBlock` in the Ionic player).
class ReadingBlock extends StatelessWidget {
  const ReadingBlock({super.key, required this.block});
  final Map<String, dynamic> block;

  static const _numColors = [0xFF6366F1, 0xFF22C55E, 0xFFF59E0B, 0xFFEF4444, 0xFF3B82F6, 0xFF8B5CF6, 0xFFEC4899];

  @override
  Widget build(BuildContext context) {
    final data = asMap(block['data']);
    String itemText(Object? i) => i is String ? i : str(asMap(i)['content']);

    switch (block['type']) {
      case 'paragraph':
      case 'text':
        return _gap(Align(alignment: Alignment.centerLeft, child: HtmlView(str(data['text']))));
      case 'header':
        final level = asInt(data['level'], 2);
        return _gap(Center(
          child: HtmlView(
            '<div style="text-align:center">${str(data['text'])}</div>',
            style: TextStyle(fontSize: level <= 2 ? 24 : 20, fontWeight: FontWeight.w800, color: Bs.primary, height: 1.3),
          ),
        ));
      case 'list':
        final items = asList(data['items']);
        if (data['style'] == 'ordered') {
          return _gap(Column(children: [
            for (final (i, item) in items.indexed)
              Padding(
                padding: const EdgeInsets.only(bottom: 12),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Container(
                      width: 28,
                      height: 28,
                      alignment: Alignment.center,
                      decoration: BoxDecoration(color: Color(_numColors[i % _numColors.length]), shape: BoxShape.circle),
                      child: Text('${i + 1}', style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w800, fontSize: 14)),
                    ),
                    const SizedBox(width: 8),
                    Expanded(child: HtmlView(itemText(item))),
                  ],
                ),
              ),
          ]));
        }
        return _gap(Padding(
          padding: const EdgeInsets.only(left: 16),
          child: Column(children: [
            for (final item in items)
              Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [const Text('•  '), Expanded(child: HtmlView(itemText(item)))],
                ),
              ),
          ]),
        ));
      case 'image':
        final url = firstStr([asMap(data['file'])['url'], data['url']]);
        final caption = str(data['caption']);
        return Padding(
          padding: const EdgeInsets.only(bottom: 24),
          child: Column(children: [
            ClipRRect(
              borderRadius: BorderRadius.circular(6),
              child: ConstrainedBox(
                constraints: BoxConstraints(maxHeight: (MediaQuery.sizeOf(context).height * 0.28).clamp(150, 300)),
                child: Image.network(Env.resolveFileUrl(url), fit: BoxFit.contain, errorBuilder: (_, _, _) => const SizedBox.shrink()),
              ),
            ),
            if (caption.isNotEmpty) ...[
              const SizedBox(height: 8),
              Text(caption, style: const TextStyle(color: Bs.muted, fontSize: 13)),
            ],
          ]),
        );
      case 'table':
        final rows = asList(data['content']);
        final headings = truthy(data['withHeadings']);
        final html = StringBuffer('<table>');
        for (final (i, row) in rows.indexed) {
          final cells = asList(row);
          if (i == 0 && headings) {
            html.write('<tr style="background:#fef08a">${cells.map((c) => '<th>$c</th>').join()}</tr>');
          } else {
            html.write('<tr>${cells.map((c) => '<td style="opacity:0.75;font-size:14px">$c</td>').join()}</tr>');
          }
        }
        html.write('</table>');
        return Padding(
          padding: const EdgeInsets.only(bottom: 24),
          child: Container(
            decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(12), boxShadow: shadowSm),
            clipBehavior: Clip.antiAlias,
            child: SingleChildScrollView(scrollDirection: Axis.horizontal, child: HtmlView(html.toString())),
          ),
        );
      case 'raw':
      case 'html':
        return _gap(HtmlView(str(data['html'])));
      case 'delimiter':
        return const Padding(padding: EdgeInsets.symmetric(vertical: 12), child: Divider(thickness: 2, color: Color(0x40000000)));
      case 'quote':
        return _gap(Container(
          width: double.infinity,
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(8),
            border: const Border(left: BorderSide(color: Bs.primary, width: 4)),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              HtmlView(str(data['text'])),
              if (str(data['caption']).isNotEmpty)
                Text('— ${str(data['caption'])}', style: const TextStyle(color: Bs.muted, fontSize: 13)),
            ],
          ),
        ));
    }
    final fallback = firstStr([data['text'], data['html'], data['content']]);
    return fallback.isEmpty ? const SizedBox.shrink() : _gap(Align(alignment: Alignment.centerLeft, child: HtmlView(fallback)));
  }

  Widget _gap(Widget child) => Padding(padding: const EdgeInsets.only(bottom: 16), child: SizedBox(width: double.infinity, child: child));
}

class _RemediationCard extends StatelessWidget {
  const _RemediationCard({required this.step, required this.onGo});
  final LessonStep step;
  final VoidCallback onGo;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 800),
        child: Stack(
          clipBehavior: Clip.none,
          alignment: Alignment.topCenter,
          children: [
            Container(
              padding: const EdgeInsets.fromLTRB(16, 36, 16, 20),
              decoration: BoxDecoration(
                color: Colors.white.withValues(alpha: 0.9),
                borderRadius: BorderRadius.circular(28),
                border: Border.all(color: const Color(0xFFFECDD3), width: 6),
                boxShadow: [softShadow(const Color(0x33E11D48), blur: 35, y: 15)],
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(step.title, textAlign: TextAlign.center, style: const TextStyle(fontSize: 28, fontWeight: FontWeight.w800, color: Bs.danger)),
                  const SizedBox(height: 8),
                  Text(step.text, textAlign: TextAlign.center, style: const TextStyle(fontSize: 19, fontWeight: FontWeight.w700, color: Bs.dark, height: 1.5)),
                  const SizedBox(height: 16),
                  SizedBox(
                    width: double.infinity,
                    child: Pressable(
                      onTap: onGo,
                      child: Container(
                        padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 24),
                        decoration: BoxDecoration(
                          color: Bs.danger,
                          borderRadius: BorderRadius.circular(999),
                          border: const Border(bottom: BorderSide(color: Color(0xFF9F1239), width: 6)),
                          boxShadow: shadowLg,
                        ),
                        child: const Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Text('மீண்டும் செல்வோம்!', style: TextStyle(color: Colors.white, fontWeight: FontWeight.w800, fontSize: 20)),
                            SizedBox(width: 8),
                            Icon(Icons.rocket_launch, color: Colors.white),
                          ],
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
            const Positioned(
              top: -26,
              child: Icon(Icons.auto_awesome, color: Bs.warning, size: 52, shadows: [Shadow(color: Color(0x66FBBF24), blurRadius: 15, offset: Offset(0, 5))]),
            ),
          ],
        ),
      ),
    );
  }
}

class _AssessmentCard extends StatefulWidget {
  const _AssessmentCard({required this.onStart});
  final VoidCallback onStart;

  @override
  State<_AssessmentCard> createState() => _AssessmentCardState();
}

class _AssessmentCardState extends State<_AssessmentCard> with SingleTickerProviderStateMixin {
  late final _ping = AnimationController(vsync: this, duration: const Duration(seconds: 3))..repeat();

  @override
  void dispose() {
    _ping.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final ring = MediaQuery.sizeOf(context).width * 0.6;
    return Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 700),
        child: Container(
          clipBehavior: Clip.antiAlias,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(32),
            gradient: const LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight, colors: [Color(0xFF2E1065), Color(0xFF4C1D95)]),
            border: Border.all(color: const Color(0xFFA78BFA), width: 4),
            boxShadow: shadowLg,
          ),
          child: Stack(
            alignment: Alignment.center,
            children: [
              AnimatedBuilder(
                animation: _ping,
                builder: (_, _) => Transform.scale(
                  scale: 1 + _ping.value,
                  child: Opacity(
                    opacity: 0.1 * (1 - _ping.value),
                    child: Container(
                      width: ring.clamp(200, 400),
                      height: ring.clamp(200, 400),
                      decoration: BoxDecoration(shape: BoxShape.circle, border: Border.all(color: Colors.white, width: 5)),
                    ),
                  ),
                ),
              ),
              Container(
                width: (ring * 0.75).clamp(150, 300),
                height: (ring * 0.75).clamp(150, 300),
                decoration: BoxDecoration(shape: BoxShape.circle, border: Border.all(color: Colors.white.withValues(alpha: 0.2), width: 5)),
              ),
              Padding(
                padding: const EdgeInsets.all(24),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Stack(
                      clipBehavior: Clip.none,
                      children: [
                        Container(
                          padding: const EdgeInsets.all(20),
                          decoration: const BoxDecoration(color: Bs.warning, shape: BoxShape.circle, boxShadow: shadowLg),
                          child: const Icon(Icons.sports_esports, size: 72, color: Bs.dark),
                        ),
                        Positioned(
                          top: 5,
                          right: 5,
                          child: Container(
                            width: 35,
                            height: 35,
                            decoration: const BoxDecoration(color: Bs.danger, shape: BoxShape.circle, boxShadow: shadowMd),
                            child: const Icon(Icons.star, color: Colors.white, size: 20),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 24),
                    const Text(
                      'Final Challenge!',
                      textAlign: TextAlign.center,
                      style: TextStyle(fontSize: 36, fontWeight: FontWeight.w800, color: Colors.white, shadows: [Shadow(color: Color(0x80000000), blurRadius: 10, offset: Offset(0, 4))]),
                    ),
                    const SizedBox(height: 12),
                    Text(
                      "You've learned so much. Are you ready to win?",
                      textAlign: TextAlign.center,
                      style: TextStyle(fontSize: 20, color: Colors.white.withValues(alpha: 0.75)),
                    ),
                    const SizedBox(height: 32),
                    Pressable(
                      onTap: widget.onStart,
                      child: Container(
                        padding: const EdgeInsets.symmetric(horizontal: 32, vertical: 14),
                        decoration: BoxDecoration(
                          color: Bs.warning,
                          borderRadius: BorderRadius.circular(999),
                          border: const Border(bottom: BorderSide(color: Bs.dark, width: 4)),
                          boxShadow: shadowLg,
                        ),
                        child: const Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(Icons.bolt, color: Color(0xFF4C1D95)),
                            SizedBox(width: 8),
                            Text('Start Assessment', style: TextStyle(fontSize: 22, fontWeight: FontWeight.w800, color: Color(0xFF4C1D95))),
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _VideoCard extends StatelessWidget {
  const _VideoCard({required this.step});
  final LessonStep step;

  @override
  Widget build(BuildContext context) {
    final url = str(step.block?['url'] ?? step.text);
    return Center(
      child: Pressable(
        onTap: url.isEmpty ? null : () => showVideoDialog(context, url: url, title: step.title),
        child: Container(
          constraints: const BoxConstraints(maxWidth: 900),
          decoration: BoxDecoration(color: Colors.black, borderRadius: BorderRadius.circular(28), border: Border.all(color: Bs.secondary, width: 4)),
          clipBehavior: Clip.antiAlias,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const AspectRatio(aspectRatio: 16 / 9, child: Icon(Icons.play_circle_fill, color: Colors.white, size: 72)),
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(24),
                decoration: const BoxDecoration(gradient: LinearGradient(colors: [Color(0xFF1E3C72), Color(0xFF2A5298)])),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(children: [
                      const Icon(Icons.videocam_outlined, color: Bs.warning),
                      const SizedBox(width: 8),
                      Expanded(child: Text(step.title, style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w800, fontSize: 20))),
                    ]),
                    Text('Watch the video to learn the concept!', style: TextStyle(color: Colors.white.withValues(alpha: 0.75), fontSize: 13)),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _PdfCard extends StatelessWidget {
  const _PdfCard({required this.step});
  final LessonStep step;

  @override
  Widget build(BuildContext context) {
    final url = str(step.block?['url'] ?? step.text);
    return Center(
      child: Container(
        constraints: const BoxConstraints(maxWidth: 650),
        padding: const EdgeInsets.all(24),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(28),
          border: Border.all(color: const Color(0xFFFECDD3), width: 4),
          boxShadow: shadowLg,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(Icons.picture_as_pdf, color: Bs.danger, size: 96),
            const SizedBox(height: 16),
            const Text('Read the Story', style: TextStyle(fontSize: 28, fontWeight: FontWeight.w800, color: Bs.dark)),
            const SizedBox(height: 8),
            const Text('Open this magic document to learn something new!', textAlign: TextAlign.center, style: TextStyle(fontSize: 18, color: Bs.secondary)),
            const SizedBox(height: 32),
            FilledButton.icon(
              onPressed: url.isEmpty ? null : () => openExternal(Env.resolveFileUrl(url)),
              style: FilledButton.styleFrom(backgroundColor: Bs.danger, shape: const StadiumBorder(), padding: const EdgeInsets.symmetric(horizontal: 32, vertical: 16)),
              icon: const Icon(Icons.cloud_download),
              label: const Text('Open Document', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800)),
            ),
          ],
        ),
      ),
    );
  }
}

class _RewardDialog extends StatelessWidget {
  const _RewardDialog({required this.rewards});
  final Map<String, dynamic> rewards;

  @override
  Widget build(BuildContext context) {
    final badges = asMapList(rewards['badges']);
    return Dialog(
      backgroundColor: Colors.transparent,
      child: TweenAnimationBuilder<double>(
        tween: Tween(begin: 0.6, end: 1),
        duration: const Duration(milliseconds: 500),
        curve: Curves.elasticOut,
        builder: (_, s, child) => Transform.scale(scale: s, child: child),
        child: Container(
          constraints: const BoxConstraints(maxWidth: 400),
          padding: const EdgeInsets.all(24),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: const Color(0xFFFDE047), width: 4),
            boxShadow: shadowLg,
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text('+${asInt(rewards['xp_earned'], 100)}', style: const TextStyle(fontSize: 56, fontWeight: FontWeight.w800, color: Bs.warning)),
              const Text('XP EARNED!', style: TextStyle(color: Bs.secondary, fontWeight: FontWeight.w800, fontSize: 18, letterSpacing: 3)),
              if (badges.isNotEmpty) ...[
                const SizedBox(height: 16),
                const Divider(color: Bs.light),
                const SizedBox(height: 12),
                const Text('NEW BADGE UNLOCKED!', style: TextStyle(color: Bs.muted, fontWeight: FontWeight.w800, fontSize: 12)),
                const SizedBox(height: 12),
                Container(
                  width: 80,
                  height: 80,
                  alignment: Alignment.center,
                  decoration: const BoxDecoration(color: Bs.light, shape: BoxShape.circle, boxShadow: shadowSm),
                  child: Text(str(badges.first['icon']), style: const TextStyle(fontSize: 44)),
                ),
                const SizedBox(height: 8),
                Text(str(badges.first['title']), style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w800, color: Bs.dark)),
              ],
              const SizedBox(height: 24),
              SizedBox(
                width: double.infinity,
                child: FilledButton(
                  onPressed: () => Navigator.of(context).pop(),
                  style: FilledButton.styleFrom(backgroundColor: Bs.primary, shape: const StadiumBorder(), padding: const EdgeInsets.symmetric(vertical: 16)),
                  child: const Text('Awesome!', style: TextStyle(fontSize: 20, fontWeight: FontWeight.w800)),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
