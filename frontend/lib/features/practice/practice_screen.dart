import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/config/env.dart';
import '../../core/utils/json.dart';
import '../../shared/ui/bs.dart';
import '../../shared/ui/common.dart';
import '../../shared/ui/page_header.dart';
import '../learn/learn_screen.dart' show SearchField;
import '../learning/data/learning_providers.dart';
import '../learning/data/learning_repository.dart';

const _orange = Color(0xFFEA580C);

const _palettes = [
  (color: Color(0xFF8B5CF6), bg: Color(0xFFF3E8FF), badgeBg: Color(0xFFEDE9FE), badgeText: Color(0xFF7C3AED)),
  (color: Color(0xFF38BDF8), bg: Color(0xFFE0F2FE), badgeBg: Color(0xFFE0F2FE), badgeText: Color(0xFF0284C7)),
  (color: Color(0xFF10B981), bg: Color(0xFFD1FAE5), badgeBg: Color(0xFFD1FAE5), badgeText: Color(0xFF059669)),
  (color: Color(0xFFF59E0B), bg: Color(0xFFFEF3C7), badgeBg: Color(0xFFFEF3C7), badgeText: Color(0xFFD97706)),
  (color: Color(0xFFEC4899), bg: Color(0xFFFCE7F3), badgeBg: Color(0xFFFCE7F3), badgeText: Color(0xFFDB2777)),
  (color: Color(0xFF6366F1), bg: Color(0xFFE0E7FF), badgeBg: Color(0xFFE0E7FF), badgeText: Color(0xFF4F46E5)),
  (color: Color(0xFFF97316), bg: Color(0xFFFFEDD5), badgeBg: Color(0xFFFFEDD5), badgeText: Color(0xFFEA580C)),
];

/// Practice tab (`games-hub`): pick a practice course, then a module.
class PracticeScreen extends ConsumerStatefulWidget {
  const PracticeScreen({super.key});

  @override
  ConsumerState<PracticeScreen> createState() => _PracticeScreenState();
}

class _PracticeScreenState extends ConsumerState<PracticeScreen> {
  static const _perPage = 10;
  bool _categories = false;
  List<Map<String, dynamic>> _courses = [];
  List<({String id, String label})> _modules = [];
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
    _loadPage(1, append: false, initial: true);
  }

  @override
  void dispose() {
    _debounce?.cancel();
    super.dispose();
  }

  Future<void> _loadPage(int page, {required bool append, bool initial = false}) async {
    if (append) setState(() => _loadingMore = true);
    final repo = ref.read(learningRepositoryProvider);
    try {
      final dashboard = await repo.dashboard();
      final res = await repo.courses(page: page, perPage: _perPage, search: _search, onlyPractice: true);
      _total = res.total;
      _lastPage = res.lastPage;
      _page = page;
      final active = enrolledCourses(res.items.where((c) => c['is_active'] != false).toList(), dashboard);
      _courses = append ? [..._courses, ...active] : active;
      if (initial && _courses.isNotEmpty) _fetchStructure(_courses.first['id']);
    } catch (_) {}
    if (mounted) {
      setState(() {
        _loading = false;
        _loadingMore = false;
      });
    }
  }

  void _onSearch(String v) {
    _search = v;
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 300), () => _loadPage(1, append: false));
  }

  Future<void> _fetchStructure(Object? courseId) async {
    try {
      final s = await ref.read(learningRepositoryProvider).playerStructure(courseId ?? 1);
      final levels = asMapList(s['levels']);
      if (levels.isEmpty) return;
      final practice = levels.where((l) {
        final name = firstStr([l['name'], l['title']]).trim();
        return !name.contains('அறிமுகம்') && !name.contains('yappu_intro') && !name.contains('intro');
      }).toList();
      if (!mounted) return;
      setState(() {
        _modules = [
          for (final (i, l) in practice.indexed) (id: l['id'] != null ? str(l['id']) : 'level_${i + 1}', label: str(l['name'], 'நிலை ${i + 1}')),
        ];
      });
    } catch (_) {}
  }

  void _openCourse(Map<String, dynamic> course) {
    _fetchStructure(course['id'] ?? (_courses.isNotEmpty ? _courses.first['id'] : 1));
    setState(() => _categories = true);
  }

  void _launch(String id, String label) =>
      context.push(Uri(path: '/practice-engine', queryParameters: {'module': id, 'moduleName': label}).toString());

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF8FAFC),
      body: Column(
        children: [
          PageHeader(
            theme: HeaderTheme.orange,
            title: 'பயிற்சி மையம்',
            onBack: _categories ? () => setState(() => _categories = false) : () => context.go('/home'),
            backColor: _orange,
            trailing: const HeaderBadge(icon: Icons.emoji_events, color: _orange, size: 42),
          ),
          Expanded(
            child: RefreshIndicator(
              onRefresh: () => _loadPage(1, append: false, initial: true),
              child: ListView(
                padding: const EdgeInsets.fromLTRB(16, 24, 16, 100),
                children: _loading
                    ? [const LoadingBlock(message: 'தரவுகளை ஏற்றுகிறது...', color: Bs.warning)]
                    : (_categories ? _moduleList() : _courseList()),
              ),
            ),
          ),
        ],
      ),
    );
  }

  List<Widget> _courseList() => [
    if (_total > 5) ...[
      SearchField(hint: 'பயிற்சியை தேடுங்கள்...', onChanged: _onSearch, background: const Color(0xFFFFF7ED), textColor: _orange),
      const SizedBox(height: 16),
    ],
    if (_courses.isEmpty)
      _search.isNotEmpty
          ? const Padding(
              padding: EdgeInsets.symmetric(vertical: 48),
              child: Column(
                children: [
                  Opacity(opacity: 0.4, child: Icon(Icons.search, size: 40, color: Bs.secondary)),
                  SizedBox(height: 16),
                  Text('தேடிய பயிற்சி இல்லை', style: TextStyle(color: Bs.secondary, fontWeight: FontWeight.w600)),
                ],
              ),
            )
          : EmptyCoursesCard(
              icon: Icons.sports_esports,
              iconColor: Bs.warning,
              iconBg: const Color(0xFFFEF3C7),
              title: 'விளையாட்டுகள் எதுவும் இல்லை',
              message: Env.enableStore
                  ? 'உங்களுக்குப் பாடங்கள் எதுவும் ஒதுக்கப்படவில்லை என்பதால் பயிற்சிகள் தற்சமயம் கிடைக்கவில்லை. புதிய பாடங்களை வாங்க ஸ்டோருக்குச் செல்லவும்!'
                  : 'உங்களுக்குப் பாடங்கள் எதுவும் ஒதுக்கப்படவில்லை என்பதால் பயிற்சிகள் தற்சமயம் கிடைக்கவில்லை. விரைவில் பாடங்கள் சேர்க்கப்படும்.',
              buttonLabel: Env.enableStore ? 'ஸ்டோருக்குச் செல்லவும்' : 'புதுப்பிக்கவும்',
              gradient: const [Color(0xFFF59E0B), Color(0xFFD97706)],
              onPressed: Env.enableStore ? () => context.go('/store') : () => _loadPage(1, append: false, initial: true),
            )
    else
      for (final c in _courses) ...[
        Pressable(
          onTap: () => _openCourse(c),
          child: Container(
            padding: const EdgeInsets.all(24),
            decoration: BoxDecoration(
              color: const Color(0xFFFFF7ED),
              borderRadius: BorderRadius.circular(16),
              border: const Border(left: BorderSide(color: Color(0xFFF97316), width: 5)),
            ),
            child: Row(
              children: [
                Container(
                  width: 48,
                  height: 48,
                  decoration: const BoxDecoration(color: Color(0xFFFFEDD5), shape: BoxShape.circle),
                  child: const Icon(Icons.sports_esports, color: _orange, size: 22),
                ),
                const SizedBox(width: 16),
                Expanded(
                  child: Text(firstStr([c['title'], c['name']]), style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 16, color: Bs.dark, height: 1.3)),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 16),
      ],
    if (_page < _lastPage)
      Center(
        child: OutlinedButton.icon(
          style: OutlinedButton.styleFrom(
            shape: const StadiumBorder(),
            padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 10),
            foregroundColor: Bs.dark,
            side: const BorderSide(color: Bs.warning),
          ),
          onPressed: _loadingMore ? null : () => _loadPage(_page + 1, append: true),
          icon: _loadingMore ? const SizedBox.square(dimension: 16, child: CircularProgressIndicator(strokeWidth: 2)) : const Icon(Icons.arrow_circle_down),
          label: Text(_loadingMore ? 'ஏற்றுகிறது...' : 'மேலும் காட்டு (${_total - _courses.length} left)'),
        ),
      ),
  ];

  List<Widget> _moduleList() => [
    const Text('பகுதி தேர்வு', style: TextStyle(fontWeight: FontWeight.w800, fontSize: 16, color: Bs.dark)),
    const SizedBox(height: 16),
    for (final (i, m) in _modules.indexed) ...[
      _moduleCard(m.id, m.label, _palettes[(i + 1) % _palettes.length]),
      const SizedBox(height: 16),
    ],
  ];

  Widget _moduleCard(String id, String label, ({Color color, Color bg, Color badgeBg, Color badgeText}) p) {
    final letter = label.trim().isEmpty ? '•' : label.trim().characters.first;
    return Pressable(
      onTap: () => _launch(id, label),
      child: Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(16),
          border: Border(left: BorderSide(color: p.color, width: 6)),
          boxShadow: shadowSm,
        ),
        child: Row(
          children: [
            Container(
              width: 52,
              height: 52,
              alignment: Alignment.center,
              decoration: BoxDecoration(color: p.bg, shape: BoxShape.circle, border: Border.all(color: const Color(0x0D000000), width: 2)),
              child: Text(letter, style: TextStyle(color: p.color, fontSize: 24, fontWeight: FontWeight.w900)),
            ),
            const SizedBox(width: 16),
            Expanded(child: Text(label, style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 16.8, color: Bs.dark))),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
              decoration: BoxDecoration(color: p.badgeBg, borderRadius: BorderRadius.circular(999)),
              child: Text('பயிற்சி', style: TextStyle(color: p.badgeText, fontWeight: FontWeight.w700, fontSize: 12.5)),
            ),
            const SizedBox(width: 12),
            Container(
              width: 36,
              height: 36,
              decoration: BoxDecoration(color: p.bg, shape: BoxShape.circle),
              child: Icon(Icons.chevron_right, color: p.color, size: 20),
            ),
          ],
        ),
      ),
    );
  }
}
