import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../shared/ui/bs.dart';
import '../../shared/ui/common.dart';
import '../../shared/ui/video_dialog.dart';
import '../learning/data/learning_providers.dart';
import '../learning/data/learning_repository.dart';
import 'learn_logic.dart';
import 'learn_screen.dart';

/// Course structure + progress, both needed to build the module list.
final _modulesProvider = FutureProvider.autoDispose.family<(List<LearnModule>, Set<int>), int>((ref, courseId) async {
  final dashboard = await ref.watch(dashboardProvider.future).catchError((_) => <String, dynamic>{});
  final structure = await ref.watch(courseStructureProvider(courseId).future);
  final done = completedChapterIds(dashboard);
  return (buildModules(structure, done), done);
});

/// Modules view of `learn-modules`: a 2-column grid of the course's levels.
class LearnModulesScreen extends ConsumerWidget {
  const LearnModulesScreen({super.key, required this.courseId});

  final int courseId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final data = ref.watch(_modulesProvider(courseId));
    return LearnPage(
      title: 'கற்றல் வழிமுறை',
      onBack: () => context.go('/learn'),
      child: RefreshIndicator(
        onRefresh: () async {
          ref.invalidate(dashboardProvider);
          ref.invalidate(courseStructureProvider(courseId));
          await ref.read(_modulesProvider(courseId).future).catchError((_) => (<LearnModule>[], <int>{}));
        },
        child: data.when(
          loading: () => ListView(children: const [LoadingBlock()]),
          error: (_, _) => ListView(children: const [SizedBox(height: 300)]),
          data: (d) {
            final (modules, done) = d;
            return GridView.builder(
              padding: const EdgeInsets.fromLTRB(16, 24, 16, 48),
              gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                crossAxisCount: 2,
                mainAxisSpacing: 16,
                crossAxisSpacing: 16,
                mainAxisExtent: 170,
              ),
              itemCount: modules.length,
              itemBuilder: (_, i) {
                final mod = modules[i];
                final completed = mod.status == ModuleStatus.completed || mod.isCompleted(done);
                return Pressable(
                  onTap: () => context.go('/learn/$courseId/${mod.id}'),
                  child: Container(
                    decoration: BoxDecoration(
                      color: categoryBg(mod.id),
                      borderRadius: BorderRadius.circular(16),
                      boxShadow: const [BoxShadow(color: Color(0x0F000000), blurRadius: 18, offset: Offset(0, 6))],
                    ),
                    padding: const EdgeInsets.all(16),
                    child: Stack(
                      children: [
                        Center(
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              _LetterCircle(id: mod.id, title: mod.titleTa, size: 64),
                              const SizedBox(height: 20),
                              Text(
                                mod.titleTa.isEmpty ? mod.id : mod.titleTa,
                                textAlign: TextAlign.center,
                                maxLines: 2,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 16.8, color: Bs.dark),
                              ),
                            ],
                          ),
                        ),
                        if (completed)
                          const Positioned(
                            top: 0,
                            right: 0,
                            child: Pill('முடிந்தது', background: Bs.success, color: Colors.white, icon: Icons.check_circle_rounded, fontSize: 11),
                          ),
                      ],
                    ),
                  ),
                );
              },
            );
          },
        ),
      ),
    );
  }
}

class _LetterCircle extends StatelessWidget {
  const _LetterCircle({required this.id, required this.title, required this.size, this.alpha = 0.7});

  final String id;
  final String title;
  final double size;
  final double alpha;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: size,
      height: size,
      alignment: Alignment.center,
      decoration: BoxDecoration(color: Colors.white.withValues(alpha: alpha), shape: BoxShape.circle),
      child: Text(categoryLetter(id, title),
          style: TextStyle(color: letterColor(id), fontSize: size * 0.45, fontWeight: FontWeight.w900, height: 1.1)),
    );
  }
}

enum ModuleTab { lesson, game, video, document }

/// Category-details view of `learn-modules`: lessons, games, videos and
/// documents of one level.
class LearnModuleScreen extends ConsumerStatefulWidget {
  const LearnModuleScreen({super.key, required this.courseId, required this.moduleId});

  final int courseId;
  final String moduleId;

  @override
  ConsumerState<LearnModuleScreen> createState() => _LearnModuleScreenState();
}

class _LearnModuleScreenState extends ConsumerState<LearnModuleScreen> {
  ModuleTab? _tab;

  void _back() {
    if (_tab != null) {
      setState(() => _tab = null);
    } else {
      context.go('/learn/${widget.courseId}');
    }
  }

  @override
  Widget build(BuildContext context) {
    final data = ref.watch(_modulesProvider(widget.courseId));
    final modules = data.value?.$1 ?? const <LearnModule>[];
    final done = data.value?.$2 ?? const <int>{};
    final mod = modules.where((m) => m.id == widget.moduleId).firstOrNull;

    // Prefetch every chapter of this module (used by games, videos and documents).
    final Map<int, ResolvedChapter> cache = mod == null ? {} : watchResolvedChapters(ref, mod.chapters.map((c) => c.id));

    final title = mod == null
        ? 'கற்றல் வழிமுறை'
        : switch (_tab) {
            ModuleTab.lesson => '${mod.titleTa} பாடங்கள்',
            ModuleTab.game => '${mod.titleTa} விளையாட்டுகள்',
            _ => mod.titleTa,
          };

    return PopScope(
      canPop: _tab == null,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) setState(() => _tab = null);
      },
      child: LearnPage(
        title: title,
        onBack: _back,
        child: data.isLoading && mod == null
            ? const LoadingBlock()
            : mod == null
                ? const SizedBox.shrink()
                : ListView(
                    padding: const EdgeInsets.fromLTRB(16, 24, 16, 32),
                    children: [
                      _Hero(mod: mod, completed: mod.status == ModuleStatus.completed || mod.isCompleted(done)),
                      const SizedBox(height: 24),
                      ...switch (_tab) {
                        null => [_TabChoices(onSelect: (t) => setState(() => _tab = t))],
                        ModuleTab.lesson => _lessons(mod, done),
                        ModuleTab.game => _games(mod, cache),
                        ModuleTab.video => _videos(mod, cache),
                        ModuleTab.document => _documents(mod, cache),
                      },
                    ],
                  ),
      ),
    );
  }

  List<Widget> _lessons(LearnModule mod, Set<int> done) {
    return [
      for (final (idx, chap) in mod.chapters.indexed) ...[
        _ListCard(
          accent: const Color(0xFF0EA5E9),
          background: done.contains(chap.id) ? const Color(0xFFECFDF5) : Colors.white,
          onTap: () => context.push('/play/${widget.courseId}?chapterId=${chap.id}&view=content'),
          leading: done.contains(chap.id)
              ? const _GradientCircle(colors: [Color(0xFF10B981), Color(0xFF059669)], child: Icon(Icons.check_rounded, color: Colors.white, size: 30))
              : _GradientCircle(
                  colors: const [Color(0xFF0EA5E9), Color(0xFF0284C7)],
                  child: Text('0${idx + 1}', style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w700, fontSize: 18.4)),
                ),
          title: chap.name,
          titleBadge: done.contains(chap.id)
              ? const Pill('முடிந்தது', background: Bs.success, color: Colors.white, icon: Icons.check_circle_rounded, fontSize: 11)
              : null,
          subtitle: chap.description.isEmpty ? 'பாடத்தைத் தொடங்க கிளிக் செய்க' : chap.description,
          trailing: _TrailingCircle(
            background: done.contains(chap.id) ? const Color(0xFFD1FAE5) : const Color(0xFFE0F2FE),
            color: done.contains(chap.id) ? const Color(0xFF059669) : const Color(0xFF0284C7),
            icon: Icons.chevron_right_rounded,
          ),
        ),
        const SizedBox(height: 14),
      ],
    ];
  }

  List<Widget> _games(LearnModule mod, Map<int, ResolvedChapter> cache) {
    final groups = groupActivities(moduleActivities(mod, cache));
    if (groups.isEmpty) return [const _EmptyCard(icon: Icons.sentiment_dissatisfied_rounded, text: 'விளையாட்டுகள் ஏதுமில்லை')];
    return [
      for (final g in groups) ...[
        _ListCard(
          accent: g.meta.color,
          padding: 24,
          onTap: () => context.push('/play/${widget.courseId}?view=game-mode&moduleId=${mod.id}&gameType=${g.type}'),
          leading: Container(
            width: 54,
            height: 54,
            decoration: BoxDecoration(color: g.meta.color, shape: BoxShape.circle, boxShadow: shadowSm),
            child: Icon(g.meta.icon, color: Colors.white, size: 28),
          ),
          title: g.meta.label,
          trailing: _TrailingCircle(background: g.meta.color.withValues(alpha: 0.12), color: g.meta.color, icon: Icons.play_arrow_rounded, size: 42),
        ),
        const SizedBox(height: 16),
      ],
    ];
  }

  List<Widget> _videos(LearnModule mod, Map<int, ResolvedChapter> cache) {
    final videos = moduleVideos(mod, cache);
    if (videos.isEmpty) return [const _EmptyCard(icon: Icons.videocam_off_rounded, text: 'காணொளிகள் ஏதுமில்லை')];
    return [
      for (final v in videos) ...[
        _ListCard(
          accent: const Color(0xFF10B981),
          onTap: () => showVideoDialog(context, url: v.url, title: v.fileName),
          leading: Container(
            width: 50,
            height: 50,
            decoration: const BoxDecoration(color: Color(0xFF10B981), shape: BoxShape.circle, boxShadow: shadowSm),
            child: const Icon(Icons.play_circle_fill_rounded, color: Colors.white, size: 26),
          ),
          title: v.fileName,
          subtitle: v.chapterName,
          trailing: const _TrailingCircle(background: Color(0xFFD1FAE5), color: Color(0xFF10B981), icon: Icons.play_arrow_rounded),
        ),
        const SizedBox(height: 16),
      ],
    ];
  }

  List<Widget> _documents(LearnModule mod, Map<int, ResolvedChapter> cache) {
    final docs = moduleDocuments(mod, cache);
    if (docs.isEmpty) return [const _EmptyCard(icon: Icons.folder_off_rounded, text: 'ஆவணங்கள் ஏதுமில்லை')];
    return [
      for (final d in docs) ...[
        PdfTile(fileName: d.fileName, subtitle: d.chapterName, onTap: () => openExternal(d.url)),
        const SizedBox(height: 8),
      ],
    ];
  }
}

class _Hero extends StatelessWidget {
  const _Hero({required this.mod, required this.completed});

  final LearnModule mod;
  final bool completed;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(24),
      decoration: BoxDecoration(color: categoryBg(mod.id), borderRadius: BorderRadius.circular(16), boxShadow: shadowSm),
      child: Stack(
        children: [
          SizedBox(
            width: double.infinity,
            child: Column(
              children: [
                _LetterCircle(id: mod.id, title: mod.titleTa, size: 72, alpha: 0.75),
                const SizedBox(height: 8),
                Text(mod.titleTa.isEmpty ? mod.id : mod.titleTa,
                    textAlign: TextAlign.center, style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 22.4, color: Bs.dark)),
                const SizedBox(height: 4),
                Text(mod.description.isEmpty ? 'பாடங்கள் மற்றும் விளையாட்டுகள்' : mod.description,
                    textAlign: TextAlign.center, style: const TextStyle(color: Bs.secondary, fontSize: 13)),
              ],
            ),
          ),
          if (completed)
            const Positioned(
              top: 0,
              right: 0,
              child: Pill('முழுமையாக முடிந்தது', background: Bs.success, color: Colors.white, icon: Icons.check_circle_rounded, fontSize: 11),
            ),
        ],
      ),
    );
  }
}

class _TabChoices extends StatelessWidget {
  const _TabChoices({required this.onSelect});

  final ValueChanged<ModuleTab> onSelect;

  @override
  Widget build(BuildContext context) {
    Widget card(ModuleTab tab, Color bg, Color fg, IconData icon, String title, String sub) => Pressable(
          onTap: () => onSelect(tab),
          child: Container(
            padding: const EdgeInsets.all(20),
            decoration: BoxDecoration(
              color: bg,
              borderRadius: BorderRadius.circular(16),
              boxShadow: [BoxShadow(color: fg.withValues(alpha: 0.12), blurRadius: 14, offset: const Offset(0, 4))],
            ),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(icon, color: fg, size: 40),
                const SizedBox(height: 8),
                Text(title, textAlign: TextAlign.center, style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 18.4, color: Bs.dark)),
                const SizedBox(height: 4),
                Text(sub, textAlign: TextAlign.center, style: const TextStyle(color: Bs.muted, fontSize: 13)),
              ],
            ),
          ),
        );

    return GridView.count(
      crossAxisCount: 2,
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      mainAxisSpacing: 16,
      crossAxisSpacing: 16,
      childAspectRatio: 0.95,
      children: [
        card(ModuleTab.lesson, const Color(0xFFE0F2FE), const Color(0xFF0EA5E9), Icons.auto_stories_rounded, 'பாடம்', 'கற்றல் பாடங்கள்'),
        card(ModuleTab.game, const Color(0xFFFEF3C7), const Color(0xFFF59E0B), Icons.sports_esports_rounded, 'விளையாட்டு', 'பயிற்சி விளையாட்டுகள்'),
        card(ModuleTab.video, const Color(0xFFD1FAE5), const Color(0xFF10B981), Icons.play_circle_fill_rounded, 'Videos', 'காணொளிகள்'),
        card(ModuleTab.document, const Color(0xFFEDE9FE), const Color(0xFF8B5CF6), Icons.description_rounded, 'Documents', 'ஆவணங்கள்'),
      ],
    );
  }
}

class _ListCard extends StatelessWidget {
  const _ListCard({
    required this.accent,
    required this.onTap,
    required this.leading,
    required this.title,
    required this.trailing,
    this.subtitle,
    this.titleBadge,
    this.background = Colors.white,
    this.padding = 14,
  });

  final Color accent;
  final VoidCallback onTap;
  final Widget leading;
  final String title;
  final String? subtitle;
  final Widget? titleBadge;
  final Widget trailing;
  final Color background;
  final double padding;

  @override
  Widget build(BuildContext context) {
    return Pressable(
      onTap: onTap,
      child: Container(
        decoration: BoxDecoration(
          color: background,
          borderRadius: BorderRadius.circular(16),
          boxShadow: const [BoxShadow(color: Color(0x12000000), blurRadius: 22, offset: Offset(0, 8))],
        ),
        clipBehavior: Clip.antiAlias,
        child: Container(
          decoration: BoxDecoration(border: Border(left: BorderSide(color: accent, width: 6))),
          padding: EdgeInsets.all(padding),
          child: Row(
            children: [
              leading,
              const SizedBox(width: 16),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Wrap(
                      spacing: 8,
                      runSpacing: 4,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        Text(title, style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 17.3, color: Bs.dark, height: 1.3)),
                        ?titleBadge,
                      ],
                    ),
                    if (subtitle != null) ...[
                      const SizedBox(height: 4),
                      Text(subtitle!, style: const TextStyle(color: Bs.secondary, fontSize: 13.6, fontWeight: FontWeight.w500)),
                    ],
                  ],
                ),
              ),
              const SizedBox(width: 8),
              trailing,
            ],
          ),
        ),
      ),
    );
  }
}

class _GradientCircle extends StatelessWidget {
  const _GradientCircle({required this.colors, required this.child});

  final List<Color> colors;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 50,
      height: 50,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        gradient: LinearGradient(colors: colors, begin: Alignment.topLeft, end: Alignment.bottomRight),
        boxShadow: shadowSm,
      ),
      child: child,
    );
  }
}

class _TrailingCircle extends StatelessWidget {
  const _TrailingCircle({required this.background, required this.color, required this.icon, this.size = 38});

  final Color background;
  final Color color;
  final IconData icon;
  final double size;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(color: background, shape: BoxShape.circle),
      child: Icon(icon, color: color, size: size * 0.6),
    );
  }
}

class _EmptyCard extends StatelessWidget {
  const _EmptyCard({required this.icon, required this.text});

  final IconData icon;
  final String text;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(24),
      decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(16), boxShadow: shadowSm),
      child: Column(
        children: [
          Icon(icon, color: Bs.muted, size: 40),
          const SizedBox(height: 8),
          Text(text, style: const TextStyle(color: Bs.muted)),
        ],
      ),
    );
  }
}

/// A PDF row with the red accent and download icon.
class PdfTile extends StatelessWidget {
  const PdfTile({super.key, required this.fileName, required this.subtitle, required this.onTap});

  final String fileName;
  final String subtitle;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Pressable(
      onTap: onTap,
      child: Container(
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(16),
          boxShadow: const [BoxShadow(color: Color(0x0F000000), blurRadius: 12, offset: Offset(0, 2))],
        ),
        clipBehavior: Clip.antiAlias,
        child: Container(
          decoration: const BoxDecoration(border: Border(left: BorderSide(color: Color(0xFFEF4444), width: 4))),
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
          child: Row(
            children: [
              Container(
                width: 42,
                height: 42,
                decoration: BoxDecoration(color: const Color(0xFFFEE2E2), borderRadius: BorderRadius.circular(8)),
                child: const Icon(Icons.picture_as_pdf_rounded, color: Color(0xFFEF4444), size: 22),
              ),
              const SizedBox(width: 16),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(fileName,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(fontWeight: FontWeight.w600, color: Bs.dark, fontSize: 14.4, height: 1.3)),
                    Text(subtitle, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(color: Bs.secondary, fontSize: 12)),
                  ],
                ),
              ),
              Container(
                width: 34,
                height: 34,
                margin: const EdgeInsets.only(left: 8),
                decoration: BoxDecoration(color: Bs.slate50, shape: BoxShape.circle, border: Border.all(color: Bs.slate200)),
                child: const Icon(Icons.download_rounded, color: Bs.slate500, size: 16),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
