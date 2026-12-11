import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/config/env.dart';
import '../../core/utils/json.dart';
import '../../shared/ui/avatar.dart';
import '../../shared/ui/bs.dart';
import '../../shared/ui/common.dart';
import '../auth/state/auth_controller.dart';
import '../learning/data/learning_providers.dart';
import '../learning/data/learning_repository.dart';
import '../shell/tabs_shell.dart';

/// Home tab, ported from `kids-dashboard`.
class HomeScreen extends ConsumerStatefulWidget {
  const HomeScreen({super.key});

  @override
  ConsumerState<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends ConsumerState<HomeScreen> {
  bool _loading = true;
  int _streak = 0;
  List<Map<String, dynamic>> _courses = [];
  List<Map<String, dynamic>> _announcements = [];
  int _page = 0;
  final _pager = PageController(viewportFraction: 0.88);

  @override
  void initState() {
    super.initState();
    _load();
    _loadAnnouncements();
  }

  @override
  void dispose() {
    _pager.dispose();
    super.dispose();
  }

  String get _greeting {
    final hour = DateTime.now().hour;
    if (hour < 12) return 'காலை வணக்கம்';
    if (hour < 17) return 'மதிய வணக்கம்';
    return 'மாலை வணக்கம்';
  }

  Future<void> _load() async {
    setState(() => _loading = true);
    final repo = ref.read(learningRepositoryProvider);
    try {
      final courses = await repo.allCourses();
      final dash = await repo.dashboard();
      _streak = asInt(dash['streak_days']);
      final list = asList(dash['course_progressions']).isEmpty ? <Map<String, dynamic>>[] : enrolledCourses(courses, dash);
      // In-progress first, then untouched, then completed.
      int rank(Map<String, dynamic> c) {
        final p = asInt(c['progress']);
        if (p > 0 && p < 100) return 0;
        if (p == 0) return 1;
        return 2;
      }

      final indexed = list.indexed.toList()
        ..sort((a, b) {
          final r = rank(a.$2).compareTo(rank(b.$2));
          return r != 0 ? r : a.$1.compareTo(b.$1);
        });
      _courses = indexed.map((e) => e.$2).toList();
    } catch (_) {
      _courses = [];
    }
    if (mounted) setState(() => _loading = false);
  }

  Future<void> _loadAnnouncements() async {
    try {
      final list = await ref.read(learningRepositoryProvider).announcements();
      if (mounted) setState(() => _announcements = list);
    } catch (_) {}
  }

  void _openCourse(Map<String, dynamic>? course) {
    if (course != null && course['id'] != null) {
      context.go('/learn/${course['id']}');
    } else {
      context.go('/learn');
    }
  }

  void _startNextLesson(Map<String, dynamic> course) {
    fireConfetti(context, origin: const Alignment(0, 0.2));
    Timer(const Duration(milliseconds: 600), () {
      if (mounted) _openCourse(course);
    });
  }

  void _startQuickQuiz() {
    fireConfetti(context, origin: const Alignment(0, 0.2));
    Timer(const Duration(milliseconds: 400), () {
      if (mounted) context.go('/practice');
    });
  }

  @override
  Widget build(BuildContext context) {
    ref.listen(dashboardProvider, (prev, next) {
      if (prev != null && next is AsyncData<Map<String, dynamic>>) {
        _load();
      }
    });
    final auth = ref.watch(authControllerProvider);
    final user = auth is SignedIn ? auth.user : null;
    final firstName = (user?.name ?? '').trim().split(' ').first;
    final name = firstName.isEmpty ? 'Student' : firstName;

    return Scaffold(
      backgroundColor: Bs.slate50,
      body: Column(
        children: [
          _TopBar(
            greeting: _greeting,
            name: name,
            avatar: user?.avatar,
            streak: _streak,
            hasAnnouncements: _announcements.isNotEmpty,
            onBell: () {
              _loadAnnouncements();
              showDialog(context: context, builder: (_) => _AnnouncementsDialog(repo: ref.read(learningRepositoryProvider)));
            },
          ),
          Expanded(
            child: CustomPaint(
              painter: const _DotGridPainter(),
              child: RefreshIndicator(
                onRefresh: _load,
                child: ListView(
                  padding: const EdgeInsets.fromLTRB(16, 16, 16, 20),
                  children: _loading ? [const SizedBox(height: 350, child: Center(child: CircularProgressIndicator()))] : _content(user?.avatar, name),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  List<Widget> _content(String? avatar, String name) {
    return [
      if (_courses.isEmpty)
        EmptyCoursesCard(
          icon: Icons.menu_book_rounded,
          iconColor: Bs.primary,
          iconBg: const Color(0xFFF0F9FF),
          title: 'பாடங்கள் எதுவும் ஒதுக்கப்படவில்லை',
          message: Env.enableStore
              ? 'நீங்கள் இன்னும் எந்தப் பாடங்களையும் வாங்கவில்லை. கற்றலைத் தொடங்க எங்களது ஸ்டோர் பக்கத்திற்குச் செல்லுங்கள்!'
              : 'உங்களுக்கு இன்னும் பாடங்கள் எதுவும் ஒதுக்கப்படவில்லை. விரைவில் பாடங்கள் சேர்க்கப்படும்.',
          buttonLabel: Env.enableStore ? 'ஸ்டோருக்குச் செல்லவும்' : 'புதுப்பிக்கவும்',
          gradient: const [Color(0xFF0EA5E9), Color(0xFF2563EB)],
          onPressed: Env.enableStore ? () => context.go('/store') : _load,
        ),
      if (_courses.isNotEmpty) ...[
        const _SectionTitle('தொடர்ந்து படிக்க'),
        const SizedBox(height: 12),
        NoTabSwipe(
          child: SizedBox(
            height: 232,
            child: PageView.builder(
              controller: _pager,
              padEnds: false,
              clipBehavior: Clip.none,
              itemCount: _courses.length,
              onPageChanged: (i) => setState(() => _page = i),
              itemBuilder: (_, i) => Padding(
                padding: const EdgeInsets.only(right: 16, top: 34, bottom: 12),
                child: _CourseCard(
                  course: _courses[i],
                  active: _page == i,
                  mascot: i == 0 ? (avatar, name) : null,
                  onTap: () => _startNextLesson(_courses[i]),
                ),
              ),
            ),
          ),
        ),
        if (_courses.length > 1)
          Padding(
            padding: const EdgeInsets.only(bottom: 24),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                for (var i = 0; i < _courses.length; i++)
                  AnimatedContainer(
                    duration: const Duration(milliseconds: 300),
                    margin: const EdgeInsets.symmetric(horizontal: 4),
                    width: _page == i ? 20 : 8,
                    height: 8,
                    decoration: BoxDecoration(
                      color: _page == i ? const Color(0xFF0EA5E9) : Bs.slate300,
                      borderRadius: BorderRadius.circular(4),
                    ),
                  ),
              ],
            ),
          )
        else
          const SizedBox(height: 16),
      ],
      const _SectionTitle('விரைவு பயிற்சிகள்'),
      const SizedBox(height: 12),
      GridView.count(
        crossAxisCount: 2,
        shrinkWrap: true,
        physics: const NeverScrollableScrollPhysics(),
        mainAxisSpacing: 16,
        crossAxisSpacing: 16,
        childAspectRatio: 1.05,
        children: [
          _GridCard(
            icon: Icons.menu_book_outlined,
            bg: const Color(0xFFE0F2FE),
            fg: const Color(0xFF0284C7),
            title: 'பாடங்கள்',
            subtitle: 'Courses',
            onTap: () => _openCourse(_courses.isEmpty ? null : _courses.first),
          ),
          _GridCard(
            icon: Icons.sports_esports_outlined,
            bg: const Color(0xFFFEF3C7),
            fg: const Color(0xFFD97706),
            title: 'பயிற்சிகள்',
            subtitle: 'Practice Hub',
            onTap: _startQuickQuiz,
          ),
          _GridCard(
            icon: Icons.emoji_events_outlined,
            bg: const Color(0xFFEDE9FE),
            fg: const Color(0xFF7C3AED),
            title: 'லீடர்போர்டு',
            subtitle: 'Rankings',
            onTap: () => context.go('/progress'),
          ),
        ],
      ),
      const SizedBox(height: 40),
    ];
  }
}

class _TopBar extends StatelessWidget {
  const _TopBar({
    required this.greeting,
    required this.name,
    required this.avatar,
    required this.streak,
    required this.hasAnnouncements,
    required this.onBell,
  });

  final String greeting;
  final String name;
  final String? avatar;
  final int streak;
  final bool hasAnnouncements;
  final VoidCallback onBell;

  @override
  Widget build(BuildContext context) {
    final top = MediaQuery.paddingOf(context).top;
    return Container(
      padding: EdgeInsets.fromLTRB(20, top + 20, 20, 24),
      decoration: const BoxDecoration(
        color: Color(0xF2FFFFFF),
        borderRadius: BorderRadius.vertical(bottom: Radius.circular(28)),
        border: Border(bottom: BorderSide(color: Color(0x1A0EA5E9))),
        boxShadow: [BoxShadow(color: Color(0x0D0F172A), blurRadius: 20, offset: Offset(0, 4))],
      ),
      child: Row(
        children: [
          UserAvatar(avatar: avatar, name: name),
          const SizedBox(width: 16),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('${greeting.toUpperCase()},',
                    style: const TextStyle(fontSize: 13.6, color: Bs.slate500, fontWeight: FontWeight.w600, letterSpacing: 0.3)),
                Text('$name!',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(fontSize: 22.4, fontWeight: FontWeight.w800, color: Bs.slate900, height: 1.2)),
              ],
            ),
          ),
          GestureDetector(
            onTap: onBell,
            child: Stack(
              clipBehavior: Clip.none,
              children: [
                Container(
                  width: 38,
                  height: 38,
                  decoration: BoxDecoration(
                    color: const Color(0xFFEEF2FF),
                    shape: BoxShape.circle,
                    border: Border.all(color: const Color(0xFFE0E7FF)),
                  ),
                  child: const Icon(Icons.notifications_none_rounded, color: Color(0xFF4F46E5), size: 22),
                ),
                if (hasAnnouncements)
                  Positioned(
                    top: 2,
                    right: 2,
                    child: Container(
                      width: 10,
                      height: 10,
                      decoration: BoxDecoration(color: Bs.danger, shape: BoxShape.circle, border: Border.all(color: Colors.white, width: 1.5)),
                    ),
                  ),
              ],
            ),
          ),
          const SizedBox(width: 10),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
            decoration: BoxDecoration(
              color: const Color(0xFFFFF7ED),
              borderRadius: BorderRadius.circular(20),
              border: Border.all(color: const Color(0xFFFFEDD5)),
              boxShadow: shadowSm,
            ),
            child: Row(
              children: [
                const Icon(Icons.local_fire_department_rounded, color: Color(0xFFEA580C), size: 16),
                const SizedBox(width: 6),
                Text('$streak', style: const TextStyle(color: Color(0xFFEA580C), fontWeight: FontWeight.w700, fontSize: 13.6)),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _SectionTitle extends StatelessWidget {
  const _SectionTitle(this.text);

  final String text;

  @override
  Widget build(BuildContext context) =>
      Text(text, style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w800, color: Bs.slate800));
}

class _CourseCard extends StatefulWidget {
  const _CourseCard({required this.course, required this.active, required this.onTap, this.mascot});

  final Map<String, dynamic> course;
  final bool active;
  final VoidCallback onTap;
  final (String?, String)? mascot;

  @override
  State<_CourseCard> createState() => _CourseCardState();
}

class _CourseCardState extends State<_CourseCard> with SingleTickerProviderStateMixin {
  late final _anim = AnimationController(vsync: this, duration: const Duration(seconds: 2))..repeat();

  @override
  void dispose() {
    _anim.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final progress = asInt(widget.course['progress']);
    return Pressable(
      onTap: widget.onTap,
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          Container(
            padding: const EdgeInsets.all(24),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(24),
              border: Border.all(color: Bs.slate200),
              boxShadow: const [BoxShadow(color: Color(0x140F172A), blurRadius: 24, offset: Offset(0, 8))],
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 5),
                  decoration: BoxDecoration(
                    color: Bs.slate100,
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: Bs.slate200),
                  ),
                  child: const Text('பயிற்சியில் உள்ளது',
                      style: TextStyle(color: Bs.slate700, fontSize: 12.5, fontWeight: FontWeight.w700, letterSpacing: 0.3)),
                ),
                const SizedBox(height: 8),
                Text(
                  firstStr([widget.course['name'], widget.course['title']]),
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(color: Bs.slate900, fontSize: 18.4, fontWeight: FontWeight.w800, height: 1.4),
                ),
                const Spacer(),
                Row(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              const Text('Progress', style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700, color: Bs.secondary)),
                              Text('$progress%', style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w800, color: Bs.primary)),
                            ],
                          ),
                          const SizedBox(height: 6),
                          ProgressTrack(value: progress, gradient: const [Color(0xFF0EA5E9), Color(0xFF2563EB)]),
                        ],
                      ),
                    ),
                    const SizedBox(width: 16),
                    AnimatedBuilder(
                      animation: _anim,
                      builder: (_, child) {
                        // pulsePlay: a gentle pulse on the visible card.
                        final s = widget.active ? 1 + 0.05 * (1 - (2 * _anim.value - 1).abs()) : 1.0;
                        return Transform.scale(scale: s, child: child);
                      },
                      child: Container(
                        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 10),
                        decoration: BoxDecoration(
                          color: const Color(0xFF0EA5E9),
                          borderRadius: BorderRadius.circular(14),
                          boxShadow: const [BoxShadow(color: Color(0x330EA5E9), blurRadius: 10, offset: Offset(0, 4))],
                        ),
                        child: const Row(
                          children: [
                            Text('தொடர்க', style: TextStyle(color: Colors.white, fontWeight: FontWeight.w700, fontSize: 16)),
                            SizedBox(width: 4),
                            Icon(Icons.play_arrow_rounded, color: Colors.white, size: 22),
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
          if (widget.mascot != null)
            Positioned(
              top: -30,
              right: 10,
              child: AnimatedBuilder(
                animation: _anim,
                builder: (_, child) {
                  // floatMascot: up and down every 3 s.
                  final t = (_anim.value * 2 / 3) % 1;
                  return Transform.translate(offset: Offset(0, -8 * (1 - (2 * t - 1).abs())), child: child);
                },
                child: Column(
                  children: [
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(12),
                        boxShadow: const [BoxShadow(color: Color(0x26000000), blurRadius: 8, offset: Offset(0, 4))],
                      ),
                      child: const Text("Let's finish this!", style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: Color(0xFF333333))),
                    ),
                    const SizedBox(height: 4),
                    UserAvatar(
                      avatar: widget.mascot!.$1,
                      name: widget.mascot!.$2,
                      size: 55,
                      borderColor: Colors.white,
                    ),
                  ],
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class _GridCard extends StatelessWidget {
  const _GridCard({required this.icon, required this.bg, required this.fg, required this.title, required this.subtitle, required this.onTap});

  final IconData icon;
  final Color bg;
  final Color fg;
  final String title;
  final String subtitle;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Pressable(
      onTap: onTap,
      scale: 0.98,
      child: Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: Bs.slate200),
          boxShadow: const [BoxShadow(color: Color(0x050F172A), blurRadius: 10, offset: Offset(0, 2))],
        ),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Container(
              width: 56,
              height: 56,
              decoration: BoxDecoration(color: bg, borderRadius: BorderRadius.circular(16)),
              child: Icon(icon, color: fg, size: 28),
            ),
            const SizedBox(height: 12),
            Text(title, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700, color: Bs.slate700)),
            const SizedBox(height: 2),
            Text(subtitle, style: const TextStyle(fontSize: 12, color: Bs.slate400, fontWeight: FontWeight.w500)),
          ],
        ),
      ),
    );
  }
}

/// `radial-gradient(#CBD5E1 1px, transparent 1px)` on a 24px grid.
class _DotGridPainter extends CustomPainter {
  const _DotGridPainter();

  @override
  void paint(Canvas canvas, Size size) {
    final p = Paint()..color = Bs.slate300;
    for (double y = 0; y < size.height; y += 24) {
      for (double x = 0; x < size.width; x += 24) {
        canvas.drawCircle(Offset(x + 12, y + 12), 1, p);
      }
    }
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

class _AnnouncementsDialog extends StatefulWidget {
  const _AnnouncementsDialog({required this.repo});

  final LearningRepository repo;

  @override
  State<_AnnouncementsDialog> createState() => _AnnouncementsDialogState();
}

class _AnnouncementsDialogState extends State<_AnnouncementsDialog> {
  late final Future<List<Map<String, dynamic>>> _future = widget.repo.announcements();

  @override
  Widget build(BuildContext context) {
    return Dialog(
      insetPadding: const EdgeInsets.all(20),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
      backgroundColor: Colors.white,
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Row(
              children: [
                const Text('📢', style: TextStyle(fontSize: 22)),
                const SizedBox(width: 8),
                const Expanded(
                  child: Text('அறிவிப்புகள் (Announcements)',
                      style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700, color: Bs.dark)),
                ),
                _CloseButton(onTap: () => Navigator.pop(context)),
              ],
            ),
            const SizedBox(height: 24),
            ConstrainedBox(
              constraints: const BoxConstraints(maxHeight: 400),
              child: FutureBuilder(
                future: _future,
                builder: (_, snap) {
                  if (snap.connectionState != ConnectionState.done) {
                    return const LoadingBlock(message: 'அறிவிப்புகளைத் திரட்டுகிறது...');
                  }
                  final items = snap.data ?? const [];
                  if (items.isEmpty) {
                    return const Padding(
                      padding: EdgeInsets.symmetric(vertical: 40),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text('📭', style: TextStyle(fontSize: 46)),
                          SizedBox(height: 12),
                          Text('அறிவிப்புகள் எதுவும் இல்லை', style: TextStyle(fontWeight: FontWeight.w700, fontSize: 18, color: Bs.dark)),
                          SizedBox(height: 4),
                          Text('தற்போது புதிய அறிவிப்புகள் எதுவும் இல்லை.', style: TextStyle(fontSize: 13, color: Bs.muted)),
                        ],
                      ),
                    );
                  }
                  return ListView.separated(
                    shrinkWrap: true,
                    itemCount: items.length,
                    separatorBuilder: (_, _) => const SizedBox(height: 12),
                    itemBuilder: (_, i) {
                      final a = items[i];
                      final date = DateTime.tryParse(str(a['created_at']));
                      return Container(
                        padding: const EdgeInsets.all(16),
                        decoration: BoxDecoration(
                          border: Border.all(color: Bs.border),
                          borderRadius: BorderRadius.circular(8),
                          color: Colors.white,
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            if (date != null)
                              Pill(
                                DateFormat('MMM d, y, h:mm:ss a').format(date.toLocal()),
                                background: Bs.primarySubtle,
                                color: Bs.primary,
                                icon: Icons.event_rounded,
                                fontSize: 11,
                              ),
                            const SizedBox(height: 8),
                            Text(str(a['title']), style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 16, color: Bs.dark, height: 1.2)),
                            const SizedBox(height: 8),
                            Text(str(a['message']), style: const TextStyle(color: Bs.secondary, fontSize: 13, height: 1.4)),
                          ],
                        ),
                      );
                    },
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _CloseButton extends StatelessWidget {
  const _CloseButton({required this.onTap});

  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        width: 36,
        height: 36,
        decoration: const BoxDecoration(color: Bs.slate100, shape: BoxShape.circle),
        child: const Icon(Icons.close_rounded, color: Bs.slate500, size: 20),
      ),
    );
  }
}
