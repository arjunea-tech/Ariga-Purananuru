import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/config/env.dart';
import '../../core/utils/json.dart';
import '../../core/utils/study_time.dart';
import '../../shared/ui/bs.dart';
import '../../shared/ui/common.dart';
import '../../shared/ui/page_header.dart';
import '../learning/data/learning_providers.dart';
import '../learning/data/learning_repository.dart';

/// Progress tab: port of the student view of `student-progress`.
class ProgressScreen extends ConsumerWidget {
  const ProgressScreen({super.key});

  Future<void> _reset(BuildContext context, WidgetRef ref) async {
    final ok = await showAppAlert(
      context,
      title: 'முன்னேற்றத்தை மீட்டமைக்கலாமா?',
      message: 'உங்கள் தற்போதைய கற்றல் முன்னேற்றம் அனைத்தையும் பூஜ்ஜியமாக (0%) மீட்டமைக்க விரும்புகிறீர்களா?',
      kind: AlertKind.warning,
      showCancel: true,
      confirmText: 'ஆம், மீட்டமை',
      cancelText: 'ரத்து செய்',
    );
    if (!ok) return;
    try {
      await ref.read(learningRepositoryProvider).resetProgress();
      if (context.mounted) showToast(context, 'Progress reset to 0%!');
      ref.invalidate(dashboardProvider);
    } catch (_) {
      if (context.mounted) showToast(context, 'Failed to reset progress', error: true);
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final dash = ref.watch(dashboardProvider);
    return Scaffold(
      backgroundColor: const Color(0xFFF8F9FD),
      body: Column(
        children: [
          PageHeader(
            theme: HeaderTheme.blue,
            title: 'My Progress',
            icon: Icons.insights,
            onBack: () => context.go('/home'),
            backColor: const Color(0xFF0284C7),
            backBackground: const Color(0x1A0284C7),
            trailing: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Material(
                  color: const Color(0x1F0369A1),
                  shape: const StadiumBorder(side: BorderSide(color: Color(0x330369A1))),
                  child: InkWell(
                    customBorder: const StadiumBorder(),
                    onTap: () => _reset(context, ref),
                    child: const Padding(
                      padding: EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(Icons.replay, size: 15, color: Color(0xFF0C4A6E)),
                          SizedBox(width: 4),
                          Text('Reset', style: TextStyle(fontWeight: FontWeight.w700, color: Color(0xFF0C4A6E), fontSize: 13)),
                        ],
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                const HeaderBadge(icon: Icons.trending_up, color: Bs.primary, background: Color(0xE6FFFFFF)),
              ],
            ),
          ),
          Expanded(
            child: RefreshIndicator(
              onRefresh: () => ref.refresh(dashboardProvider.future),
              child: dash.when(
                loading: () => ListView(children: const [
                  SizedBox(height: 48),
                  LoadingBlock(message: 'Syncing live module progress...', color: Bs.primary),
                ]),
                // Ionic shows the empty (zeroed) page when the call fails.
                error: (_, _) => _ProgressBody(data: const {}),
                data: (d) => _ProgressBody(data: d),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _Module {
  const _Module(this.id, this.nameTa, this.nameEn, this.percentage, this.unlocked, this.color);
  final String id;
  final String nameTa;
  final String nameEn;
  final num percentage;
  final bool unlocked;
  final Color color;
}

class _Day {
  const _Day(this.day, this.count, this.active, this.heightPct);
  final String day;
  final int count;
  final bool active;
  final int heightPct;
}

Color _hex(String? s, Color fallback) {
  if (s == null) return fallback;
  var h = s.replaceFirst('#', '').trim();
  if (h.length == 3) h = h.split('').map((c) => '$c$c').join();
  final v = int.tryParse(h, radix: 16);
  if (v == null || h.length != 6) return fallback;
  return Color(0xFF000000 | v);
}

String _thousands(int n) {
  final s = n.abs().toString();
  final b = StringBuffer();
  for (var i = 0; i < s.length; i++) {
    if (i > 0 && (s.length - i) % 3 == 0) b.write(',');
    b.write(s[i]);
  }
  return n < 0 ? '-$b' : b.toString();
}

class _ProgressBody extends StatelessWidget {
  const _ProgressBody({required this.data});

  final Map<String, dynamic> data;

  static int? _num(Object? v) => v is num ? v.round() : null;

  List<_Day> _weekly(List<dynamic> backend, int streak, int totalQuestions) {
    const days = ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];
    final todayIndex = DateTime.now().weekday - 1;
    final map = <int, int>{};
    if (backend.isNotEmpty) {
      for (var i = 0; i < backend.length; i++) {
        final item = backend[i];
        if (item is num) {
          map[i] = item.toInt();
        } else if (item is Map && item['count'] is num) {
          map[i] = (item['count'] as num).toInt();
        }
      }
    } else if (streak > 0 || totalQuestions > 0) {
      final activeCount = streak.clamp(1, 7);
      for (var i = 0; i < activeCount; i++) {
        final idx = (todayIndex - i + 7) % 7;
        map[idx] = ((totalQuestions == 0 ? 5 : totalQuestions) ~/ activeCount).clamp(1, 1 << 30);
      }
    }
    final maxCount = [1, 10, ...map.values].reduce((a, b) => a > b ? a : b);
    return [
      for (var i = 0; i < 7; i++)
        () {
          final count = map[i] ?? 0;
          final active = count > 0 || (streak > 0 && i <= todayIndex && (todayIndex - i) < streak);
          final display = count > 0 ? count : (active ? 1 : 0);
          final h = active ? ((display / maxCount) * 100).round().clamp(25, 100) : 15;
          return _Day(days[i], display, active, h);
        }(),
    ];
  }

  @override
  Widget build(BuildContext context) {
    final overall = _num(data['completion_percentage']) ?? 0;
    final xp = _num(data['xp_points']) ?? 0;
    final streak = _num(data['streak_days']) ?? 0;
    var questions = _num(data['questions_answered']);
    if (questions == null) {
      final attempts = _num(data['total_attempts']) ?? _num(data['passed_attempts']);
      questions = attempts == null ? 0 : (attempts > 0 ? attempts * 5 : 0);
    }
    final correct = _num(data['correct_answers']) ?? 0;
    final wrong = _num(data['wrong_answers']) ?? 0;
    final accuracy = _num(data['accuracy_percentage']) ?? _num(data['average_score']) ?? 0;
    final weeklyRaw = asList(data['weekly_activity']);
    final week = _weekly(weeklyRaw, streak, questions);

    final modules = asMapList(data['module_progressions']).map((m) {
      var nameEn = str(m['code']);
      if (nameEn.startsWith('YAP-') || RegExp(r'^[A-Z0-9_-]+$', caseSensitive: false).hasMatch(nameEn) || nameEn == str(m['name'])) {
        nameEn = '';
      }
      return _Module(
        str(m['id']),
        str(m['name']),
        nameEn,
        m['percentage'] is num ? m['percentage'] as num : 0,
        truthy(m['is_unlocked']),
        _hex(m['color'] as String?, const Color(0xFF3B82F6)),
      );
    }).toList();

    final todayIdx = DateTime.now().weekday - 1;
    final activitiesToday = todayIdx < weeklyRaw.length && weeklyRaw[todayIdx] is num ? (weeklyRaw[todayIdx] as num).toInt() : 0;
    final studiedToday = [StudyTime.todayMinutes, activitiesToday * 5].reduce((a, b) => a > b ? a : b);

    const badgeColors = [
      (Bs.primarySubtle, Bs.primary),
      (Color(0x1F6C5CE7), Color(0xFF6C5CE7)),
      (Bs.warningSubtle, Bs.warning),
      (Bs.successSubtle, Bs.success),
      (Bs.dangerSubtle, Bs.danger),
      (Bs.infoSubtle, Bs.info),
    ];
    final badges = asMapList(data['badges']).where((b) => truthy(b['unlocked'])).toList();

    return ListView(
      padding: EdgeInsets.fromLTRB(16, 16, 16, 24 + MediaQuery.paddingOf(context).bottom),
      children: [
        _card(
          radius: 18,
          child: Column(
            children: [
              Row(
                children: [
                  const Expanded(child: Text('Overall Progress', style: TextStyle(fontWeight: FontWeight.w700, color: Bs.dark, fontSize: 16))),
                  Text('$overall%', style: const TextStyle(fontWeight: FontWeight.w800, color: Bs.primary, fontSize: 20)),
                ],
              ),
              const SizedBox(height: 8),
              ProgressTrack(value: overall / 100, height: 10),
            ],
          ),
        ),
        _card(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text('Modules Progress', style: TextStyle(fontWeight: FontWeight.w700, color: Bs.dark, fontSize: 16)),
              const SizedBox(height: 16),
              if (modules.isEmpty)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 16, horizontal: 8),
                  child: Column(
                    children: [
                      const Icon(Icons.remove_shopping_cart_outlined, size: 40, color: Bs.muted),
                      const SizedBox(height: 8),
                      const Text('No Courses Enrolled', style: TextStyle(fontWeight: FontWeight.w700, color: Bs.secondary, fontSize: 16)),
                      const SizedBox(height: 6),
                      Text(
                        Env.enableStore
                            ? "You haven't bought any courses yet. Visit the store to unlock your learning journey!"
                            : 'No courses have been assigned to you yet. Courses will be added soon.',
                        textAlign: TextAlign.center,
                        style: const TextStyle(fontSize: 13, color: Bs.muted),
                      ),
                      if (Env.enableStore) ...[
                        const SizedBox(height: 16),
                        FilledButton(
                          onPressed: () => context.go('/store'),
                          style: FilledButton.styleFrom(backgroundColor: Bs.primary, shape: const StadiumBorder(), visualDensity: VisualDensity.compact),
                          child: const Text('Browse Store'),
                        ),
                      ],
                    ],
                  ),
                )
              else
                for (final m in modules)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 16),
                    child: Opacity(
                      opacity: m.unlocked ? 1 : 0.5,
                      child: Column(
                        children: [
                          Row(
                            children: [
                              Container(width: 8, height: 8, decoration: BoxDecoration(color: m.color, shape: BoxShape.circle)),
                              const SizedBox(width: 8),
                              Expanded(
                                child: Text(
                                  m.nameEn.isEmpty ? m.nameTa : '${m.nameTa} (${m.nameEn})',
                                  style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w700, color: Bs.dark),
                                ),
                              ),
                              Text(
                                m.unlocked ? '${m.percentage}%' : 'Locked',
                                style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700, color: m.unlocked ? m.color : Bs.slate500),
                              ),
                            ],
                          ),
                          const SizedBox(height: 4),
                          ProgressTrack(value: m.percentage / 100, height: 6, color: m.unlocked ? m.color : Bs.slate300),
                        ],
                      ),
                    ),
                  ),
            ],
          ),
        ),
        Container(
          margin: const EdgeInsets.only(bottom: 16),
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            gradient: const LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight, colors: [Color(0xFFF8FAFC), Color(0xFFEFF6FF)]),
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: Bs.slate200),
            boxShadow: shadowSm,
          ),
          child: Column(
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Icon(Icons.bar_chart, color: Bs.primary, size: 18),
                            SizedBox(width: 6),
                            Flexible(
                              child: Text('Weekly Activity (வாராந்திர பயிற்சி)',
                                  style: TextStyle(fontWeight: FontWeight.w700, color: Bs.dark, fontSize: 15)),
                            ),
                          ],
                        ),
                        Text('Lessons & Quizzes completed this week', style: TextStyle(color: Bs.muted, fontSize: 11.5)),
                      ],
                    ),
                  ),
                  Pill('🔥 $streak Day Streak', background: Bs.primary.withValues(alpha: 0.1), color: Bs.primary),
                ],
              ),
              const SizedBox(height: 16),
              SizedBox(
                height: 135,
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    for (final d in week)
                      Expanded(
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.end,
                          children: [
                            Text('${d.count}',
                                style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w800, color: d.active ? Bs.primary : Bs.muted)),
                            const SizedBox(height: 6),
                            Container(
                              width: 28,
                              height: 80,
                              clipBehavior: Clip.antiAlias,
                              alignment: Alignment.bottomCenter,
                              decoration: BoxDecoration(color: Bs.slate200, borderRadius: BorderRadius.circular(30)),
                              child: TweenAnimationBuilder<double>(
                                tween: Tween(begin: 0, end: d.heightPct / 100),
                                duration: const Duration(milliseconds: 500),
                                curve: Curves.easeOut,
                                builder: (_, v, _) => FractionallySizedBox(
                                  heightFactor: v,
                                  widthFactor: 1,
                                  child: Container(
                                    decoration: BoxDecoration(
                                      borderRadius: BorderRadius.circular(30),
                                      gradient: LinearGradient(
                                        begin: Alignment.topCenter,
                                        end: Alignment.bottomCenter,
                                        colors: d.active
                                            ? const [Color(0xFF3B82F6), Color(0xFF1D4ED8)]
                                            : const [Color(0xFFCBD5E1), Color(0xFF94A3B8)],
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                            ),
                            const SizedBox(height: 8),
                            Text(d.day,
                                style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: d.active ? Bs.primary : Bs.secondary)),
                          ],
                        ),
                      ),
                  ],
                ),
              ),
            ],
          ),
        ),
        LayoutBuilder(builder: (context, c) {
          final cols = c.maxWidth <= 328 ? 1 : 3;
          final w = (c.maxWidth - 10 * (cols - 1)) / cols;
          final accColor = accuracy >= 80 ? Bs.success : (accuracy >= 50 ? Bs.warning : Bs.danger);
          return Padding(
            padding: const EdgeInsets.only(bottom: 16),
            child: Wrap(
              spacing: 10,
              runSpacing: 10,
              children: [
                SizedBox(
                  width: w,
                  child: _metric(
                    'Studied Today',
                    Text.rich(TextSpan(
                      text: '$studiedToday ',
                      children: const [TextSpan(text: 'mins', style: TextStyle(fontSize: 14))],
                    )),
                    Bs.primary,
                  ),
                ),
                SizedBox(
                  width: w,
                  child: _metric(
                    'Questions Answered',
                    Text('$questions'),
                    Bs.dark,
                    footer: Text.rich(TextSpan(children: [
                      TextSpan(text: '$correct ✔️', style: const TextStyle(color: Bs.success, fontWeight: FontWeight.w700)),
                      const TextSpan(text: ' · '),
                      TextSpan(text: '$wrong ❌', style: const TextStyle(color: Bs.danger, fontWeight: FontWeight.w700)),
                    ])),
                  ),
                ),
                SizedBox(
                  width: w,
                  child: _metric('Accuracy', Text('$accuracy%'), accColor, footer: Text('$correct/$questions Correct')),
                ),
              ],
            ),
          );
        }),
        Container(
          margin: const EdgeInsets.only(bottom: 16),
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            gradient: const LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight, colors: [Colors.white, Color(0xFFF1F2F6)]),
            borderRadius: BorderRadius.circular(18),
            boxShadow: shadowSm,
          ),
          child: IntrinsicHeight(
            child: Row(
              children: [
                Expanded(child: _streakCell('Current Streak', '🔥 $streak Days', Bs.danger)),
                const VerticalDivider(width: 1, color: Bs.border),
                Expanded(child: _streakCell('Total XP', '⭐ ${_thousands(xp)}', Bs.warning)),
              ],
            ),
          ),
        ),
        _card(
          margin: EdgeInsets.zero,
          child: Column(
            children: [
              Row(
                children: [
                  const Expanded(child: Text('Badges Earned', style: TextStyle(fontWeight: FontWeight.w700, color: Bs.dark, fontSize: 16))),
                  Pill('${badges.length} Badges', background: Bs.primary, color: Colors.white),
                ],
              ),
              const SizedBox(height: 16),
              if (badges.isEmpty)
                const Align(
                  alignment: Alignment.centerLeft,
                  child: Padding(
                    padding: EdgeInsets.symmetric(vertical: 8),
                    child: Text('No badges earned yet. Complete chapters to unlock badges!', style: TextStyle(color: Bs.muted, fontSize: 13)),
                  ),
                )
              else
                GridView.count(
                  crossAxisCount: 4,
                  shrinkWrap: true,
                  physics: const NeverScrollableScrollPhysics(),
                  mainAxisSpacing: 10,
                  crossAxisSpacing: 10,
                  childAspectRatio: 0.8,
                  children: [
                    for (var i = 0; i < badges.length; i++)
                      Column(
                        children: [
                          Container(
                            width: 48,
                            height: 48,
                            decoration: BoxDecoration(color: badgeColors[i % 6].$1, borderRadius: BorderRadius.circular(16)),
                            child: Icon(
                              switch (str(badges[i]['id'])) {
                                'first_step' => Icons.rocket_launch,
                                'bookworm' => Icons.menu_book,
                                'scholar' => Icons.school,
                                'chapter_champ' => Icons.emoji_events,
                                _ => Icons.workspace_premium,
                              },
                              color: badgeColors[i % 6].$2,
                              size: 24,
                            ),
                          ),
                          const SizedBox(height: 6),
                          Text(
                            str(badges[i]['title']),
                            textAlign: TextAlign.center,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(fontSize: 11.2, fontWeight: FontWeight.w600, color: Color(0xFF2D3436)),
                          ),
                        ],
                      ),
                  ],
                ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _card({required Widget child, double radius = 12, EdgeInsets margin = const EdgeInsets.only(bottom: 16)}) => Container(
        margin: margin,
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(radius), boxShadow: shadowSm),
        child: child,
      );

  Widget _metric(String label, Widget value, Color color, {Widget? footer}) => Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(16), boxShadow: shadowSm),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(label, style: const TextStyle(color: Bs.muted, fontSize: 12.5)),
            const SizedBox(height: 2),
            DefaultTextStyle.merge(style: TextStyle(fontSize: 20, fontWeight: FontWeight.w800, color: color, height: 1.2), child: value),
            if (footer != null) ...[
              const SizedBox(height: 4),
              DefaultTextStyle.merge(style: const TextStyle(fontSize: 11.5, color: Bs.muted), child: footer),
            ],
          ],
        ),
      );

  Widget _streakCell(String label, String value, Color color) => Column(
        children: [
          Text(label, style: const TextStyle(color: Bs.muted, fontSize: 13)),
          const SizedBox(height: 2),
          Text(value, style: TextStyle(fontWeight: FontWeight.w800, fontSize: 20, color: color)),
        ],
      );
}
