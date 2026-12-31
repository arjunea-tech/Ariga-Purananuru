import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/config/env.dart';
import '../../core/utils/json.dart';
import '../../shared/ui/bs.dart';
import '../../shared/ui/common.dart';
import '../../shared/ui/page_header.dart';
import '../learning/data/learning_providers.dart';
import '../learning/data/learning_repository.dart';

/// Shared page frame of the Learn tab: the light-blue gradient and green header.
class LearnPage extends StatelessWidget {
  const LearnPage({super.key, required this.title, required this.onBack, required this.child});

  final String title;
  final VoidCallback onBack;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: DecoratedBox(
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [Color(0xFFE0F2FE), Bs.slate50],
            stops: [0, 0.25],
          ),
        ),
        child: Column(
          children: [
            PageHeader(theme: HeaderTheme.learn, title: title, onBack: onBack, backColor: Bs.primary),
            Expanded(child: child),
          ],
        ),
      ),
    );
  }
}

/// Learn tab, courses view of `learn-modules`.
class LearnScreen extends ConsumerStatefulWidget {
  const LearnScreen({super.key});

  @override
  ConsumerState<LearnScreen> createState() => _LearnScreenState();
}

class _LearnScreenState extends ConsumerState<LearnScreen> {
  static const _perPage = 10;

  List<Map<String, dynamic>> _courses = [];
  Map<String, dynamic> _dashboard = {};
  bool _loading = true;
  bool _loadingMore = false;
  int _page = 1;
  int _lastPage = 1;
  int _total = 0;
  String _search = '';
  Timer? _debounce;

  @override
  void initState() {
    super.initState();
    _loadFirst();
  }

  @override
  void dispose() {
    _debounce?.cancel();
    super.dispose();
  }

  /// `loadModules`: progress first, then the first page of courses,
  /// keeping only the courses the student is enrolled in.
  Future<void> _loadFirst() async {
    setState(() => _loading = true);
    final repo = ref.read(learningRepositoryProvider);
    try {
      _dashboard = await repo.dashboard();
      final page = await repo.courses(perPage: _perPage);
      _total = page.total;
      _lastPage = page.lastPage;
      _page = 1;
      _courses = enrolledCourses(page.items, _dashboard);
    } catch (_) {
      _courses = [];
    }
    if (mounted) setState(() => _loading = false);
  }

  /// `loadCoursesPage`: used by search and "load more".
  Future<void> _loadPage(int page, {required bool append}) async {
    setState(() => append ? _loadingMore = true : _loading = true);
    try {
      final res = await ref.read(learningRepositoryProvider).courses(page: page, perPage: _perPage, search: _search);
      _total = res.total;
      _lastPage = res.lastPage;
      _page = page;
      _courses = append ? [..._courses, ...res.items] : res.items;
    } catch (_) {}
    if (mounted) {
      setState(() {
        _loading = false;
        _loadingMore = false;
      });
    }
  }

  void _onSearch(String value) {
    _search = value;
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 300), () => _loadPage(1, append: false));
  }

  @override
  Widget build(BuildContext context) {
    return LearnPage(
      title: 'கற்றல் வழிமுறை',
      onBack: () => context.go('/home'),
      child: RefreshIndicator(
        onRefresh: _loadFirst,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(16, 24, 16, 24),
          children: [
            if (_total > 5) ...[
              SearchField(hint: 'படிப்பை தேடுங்கள்...', onChanged: _onSearch, background: Bs.slate100),
              const SizedBox(height: 16),
            ],
            if (_loading)
              const LoadingBlock()
            else if (_courses.isEmpty)
              EmptyCoursesCard(
                icon: Icons.auto_stories_rounded,
                iconColor: Bs.primary,
                iconBg: const Color(0xFFF0F9FF),
                title: 'பாடங்கள் எதுவும் ஒதுக்கப்படவில்லை',
                message: Env.enableStore
                    ? 'உங்களுக்குப் பாடங்கள் எதுவும் ஒதுக்கப்படவில்லை. கற்றலைத் தொடங்க எங்களது ஸ்டோர் பக்கத்திற்குச் செல்லுங்கள்!'
                    : 'உங்களுக்கு இன்னும் பாடங்கள் எதுவும் ஒதுக்கப்படவில்லை. விரைவில் பாடங்கள் சேர்க்கப்படும்.',
                buttonLabel: Env.enableStore ? 'ஸ்டோருக்குச் செல்லவும்' : 'புதுப்பிக்கவும்',
                gradient: const [Color(0xFF0EA5E9), Color(0xFF2563EB)],
                onPressed: Env.enableStore ? () => context.go('/store') : _loadFirst,
              )
            else
              for (final (i, course) in _courses.indexed) ...[
                _CourseTile(course: course, index: i, onTap: () => context.go('/learn/${course['id']}')),
                const SizedBox(height: 16),
              ],
            if (_page < _lastPage)
              Center(
                child: OutlinedButton.icon(
                  style: OutlinedButton.styleFrom(
                    shape: const StadiumBorder(),
                    padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 10),
                    foregroundColor: Bs.primary,
                    side: const BorderSide(color: Bs.primary),
                  ),
                  onPressed: _loadingMore ? null : () => _loadPage(_page + 1, append: true),
                  icon: _loadingMore
                      ? const SizedBox.square(dimension: 16, child: CircularProgressIndicator(strokeWidth: 2))
                      : const Icon(Icons.arrow_circle_down_rounded),
                  label: Text(_loadingMore ? 'ஏற்றுகிறது...' : 'மேலும் காட்டு (${_total - _courses.length} left)'),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class _CourseTile extends StatelessWidget {
  const _CourseTile({required this.course, required this.index, required this.onTap});

  final Map<String, dynamic> course;
  final int index;
  final VoidCallback onTap;

  static const _bgs = [
    [Color(0xFFF0FDF4), Color(0xFFDCFCE7)],
    [Color(0xFFEFF6FF), Color(0xFFDBEAFE)],
    [Color(0xFFFFF0F3), Color(0xFFFFE4E6)],
  ];
  static const _icons = [
    [Color(0xFF34D399), Color(0xFF059669)],
    [Color(0xFF60A5FA), Color(0xFF2563EB)],
    [Color(0xFFF472B6), Color(0xFFDB2777)],
  ];

  @override
  Widget build(BuildContext context) {
    return Pressable(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.all(24),
        decoration: BoxDecoration(
          gradient: LinearGradient(colors: _bgs[index % 3], begin: Alignment.topLeft, end: Alignment.bottomRight),
          borderRadius: BorderRadius.circular(32),
          boxShadow: const [BoxShadow(color: Color(0x0F000000), blurRadius: 20, offset: Offset(0, 8))],
        ),
        child: Row(
          children: [
            Container(
              width: 52,
              height: 52,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                gradient: LinearGradient(colors: _icons[index % 3], begin: Alignment.topLeft, end: Alignment.bottomRight),
                boxShadow: shadowSm,
              ),
              child: const Icon(Icons.menu_book_rounded, color: Colors.white, size: 28),
            ),
            const SizedBox(width: 16),
            Expanded(
              child: Text(
                firstStr([course['title'], course['name']]),
                style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 17.6, color: Bs.dark, height: 1.3),
              ),
            ),
            Column(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                if (asInt(course['progress']) == 100) ...[
                  const Pill('முடிந்தது', background: Bs.success, color: Colors.white, icon: Icons.check_circle_rounded, fontSize: 11),
                  const SizedBox(height: 4),
                ],
                const Icon(Icons.chevron_right_rounded, color: Bs.secondary),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class SearchField extends StatelessWidget {
  const SearchField({super.key, required this.hint, required this.onChanged, required this.background, this.textColor});

  final String hint;
  final ValueChanged<String> onChanged;
  final Color background;
  final Color? textColor;

  @override
  Widget build(BuildContext context) {
    return Container(
      height: 44,
      decoration: BoxDecoration(color: background, borderRadius: BorderRadius.circular(50), boxShadow: shadowSm),
      child: TextField(
        onChanged: onChanged,
        textInputAction: TextInputAction.search,
        style: TextStyle(fontSize: 15, color: textColor),
        decoration: InputDecoration(
          hintText: hint,
          filled: false,
          border: InputBorder.none,
          contentPadding: const EdgeInsets.symmetric(vertical: 12),
          prefixIcon: const Icon(Icons.search_rounded, color: Bs.slate400, size: 20),
        ),
      ),
    );
  }
}

/// Keeps a resolved-chapter map in a widget, filled as chapters load
/// (`prefetchModuleChapters` + `chapterCacheUpdated`).
Map<int, ResolvedChapter> watchResolvedChapters(WidgetRef ref, Iterable<int> chapterIds) {
  final out = <int, ResolvedChapter>{};
  for (final id in chapterIds) {
    final v = ref.watch(resolvedChapterProvider(id)).value;
    if (v != null) out[id] = v;
  }
  return out;
}
