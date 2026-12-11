import 'dart:async';
import 'dart:ui';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/utils/json.dart';
import '../../shared/ui/common.dart';
import '../learning/data/learning_providers.dart';
import '../learning/data/learning_repository.dart';
import 'store_screen.dart' show storeCoursesProvider;

/// Colours of the page: amber by default, teal when opened from the store
/// (`.cd-page-shell.store-theme`).
class _CdTheme {
  const _CdTheme({
    required this.bg,
    required this.accent,
    required this.accentDark,
    required this.title,
    required this.text,
    required this.soft,
    required this.headerBg,
    required this.backFg,
    required this.levelBadge,
    required this.priceCard,
    required this.priceText,
    required this.priceSub,
    required this.discountBg,
    required this.discountFg,
    required this.check,
    required this.lock,
    required this.chapterActsBg,
    required this.chapterActsFg,
    required this.shadow,
  });

  final List<Color> bg;
  final Color accent;
  final Color accentDark;
  final Color title;
  final Color text;
  final Color soft;
  final Color headerBg;
  final Color backFg;
  final Gradient levelBadge;
  final Gradient? priceCard;
  final Color priceText;
  final Color priceSub;
  final Color discountBg;
  final Color discountFg;
  final Color check;
  final Color lock;
  final Color chapterActsBg;
  final Color chapterActsFg;
  final Color shadow;

  static const amber = _CdTheme(
    bg: [Color(0xFFFFFBEB), Color(0xFFFEF3C7), Color(0xFFFFF7E6)],
    accent: Color(0xFFD97706),
    accentDark: Color(0xFF92400E),
    title: Color(0xFF451A03),
    text: Color(0xFF78350F),
    soft: Color(0xFFFFFBEB),
    headerBg: Color(0xEBFFFBEB),
    backFg: Color(0xFF92400E),
    levelBadge: LinearGradient(colors: [Color(0xFFD97706), Color(0xFFB45309)]),
    priceCard: null,
    priceText: Color(0xFFD97706),
    priceSub: Color(0xFF9CA3AF),
    discountBg: Color(0xFFECFDF5),
    discountFg: Color(0xFF059669),
    check: Color(0xFF059669),
    lock: Color(0xFFD1D5DB),
    chapterActsBg: Color(0xFFF3F4F6),
    chapterActsFg: Color(0xFF9CA3AF),
    shadow: Color(0x0F780404),
  );

  static const teal = _CdTheme(
    bg: [Color(0xFFF0FDFA), Color(0xFFCCFBF1), Color(0xFFE6FFFA)],
    accent: Color(0xFF14B8A6),
    accentDark: Color(0xFF0D9488),
    title: Color(0xFF042F2E),
    text: Color(0xFF115E59),
    soft: Color(0xFFF0FDFA),
    headerBg: Color(0xEBF0FDFA),
    backFg: Color(0xFF0F766E),
    levelBadge: LinearGradient(colors: [Color(0xFF14B8A6), Color(0xFF14B8A6)]),
    priceCard: LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight, colors: [Color(0xFF14B8A6), Color(0xFF0D9488)]),
    priceText: Colors.white,
    priceSub: Color(0xCCFFFFFF),
    discountBg: Color(0x33FFFFFF),
    discountFg: Colors.white,
    check: Color(0xFF14B8A6),
    lock: Color(0xFF0D9488),
    chapterActsBg: Color(0x1414B8A6),
    chapterActsFg: Color(0xFF0D9488),
    shadow: Color(0x0F0D9488),
  );
}

/// Port of the Ionic `course-details` page (`/public-course-details/:id`).
class CourseDetailsScreen extends ConsumerStatefulWidget {
  const CourseDetailsScreen({super.key, required this.courseId, this.from});

  final int courseId;
  final String? from;

  @override
  ConsumerState<CourseDetailsScreen> createState() => _CourseDetailsScreenState();
}

class _CourseDetailsScreenState extends ConsumerState<CourseDetailsScreen> {
  Map<String, dynamic>? _course;
  Map<String, dynamic>? _syllabus;
  bool _loading = true;
  bool _loadingSyllabus = false;
  bool _buying = false;

  bool get _fromStore => widget.from == 'store';
  _CdTheme get _t => _fromStore ? _CdTheme.teal : _CdTheme.amber;

  @override
  void initState() {
    super.initState();
    _fetchCourse();
  }

  Future<void> _fetchCourse() async {
    setState(() => _loading = true);
    final repo = ref.read(learningRepositoryProvider);
    try {
      final courses = await repo.storeCourses().timeout(const Duration(seconds: 10));
      _course = courses.where((c) => asInt(c['id']) == widget.courseId).firstOrNull;
    } catch (_) {
      _course = null;
    }
    if (!mounted) return;
    setState(() => _loading = false);
    if (_course != null) _fetchSyllabus();
  }

  Future<void> _fetchSyllabus() async {
    setState(() => _loadingSyllabus = true);
    try {
      final s = await ref.read(learningRepositoryProvider).playerStructure(widget.courseId);
      if (mounted) setState(() => _syllabus = s);
    } catch (_) {
      // Shown as "syllabus coming soon".
    }
    if (mounted) setState(() => _loadingSyllabus = false);
  }

  List<Map<String, dynamic>> get _levels => asMapList(_syllabus?['levels']);

  int get _totalLessons => _levels.fold(0, (sum, l) => sum + asList(l['chapters']).length);

  int get _totalActivities {
    var count = 0;
    for (final l in _levels) {
      for (final ch in asMapList(l['chapters'])) {
        for (final c in asMapList(ch['contents'])) {
          final raw = c['text_content'];
          final parsed = raw is String ? tryDecode(raw) : raw;
          if (parsed is Map) {
            count += asList(parsed['blocks']).where((b) => b is Map && b['type'] == 'activity').length;
          }
        }
        count += asList(ch['assessments']).length;
      }
    }
    return count;
  }

  void _goBack() {
    if (context.canPop()) {
      context.pop();
    } else {
      context.go(_fromStore ? '/store' : '/home');
    }
  }

  Future<void> _enroll() async {
    final course = _course;
    if (course == null) return;
    setState(() => _buying = true);
    try {
      await ref.read(learningRepositoryProvider).buyCourse(course['id']);
      if (!mounted) return;
      setState(() => _buying = false);
      ref.invalidate(storeCoursesProvider);
      ref.invalidate(dashboardProvider);
      await showAppAlert(
        context,
        title: 'வெற்றி! (Success)',
        message: 'வகுப்பு வெற்றிகரமாக வாங்கப்பட்டது! பாடப்பிரிவை இப்போது நீங்கள் பயிலலாம். (Course unlocked successfully!)',
        kind: AlertKind.success,
      );
      if (mounted) context.go(_fromStore ? '/store' : '/learn');
    } catch (_) {
      if (!mounted) return;
      setState(() => _buying = false);
      // Ionic sends the guest to signup here; in the app the student is
      // always signed in, so report the failure as the store page does.
      unawaited(showAppAlert(
        context,
        title: 'பிழை! (Error)',
        message: 'கட்டணம் செலுத்த முடியவில்லை. மீண்டும் முயலவும். (Failed to process payment. Please try again.)',
        kind: AlertKind.error,
      ));
    }
  }

  @override
  Widget build(BuildContext context) {
    final t = _t;
    return Scaffold(
      body: DecoratedBox(
        decoration: BoxDecoration(
          gradient: LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight, colors: t.bg, stops: const [0, 0.4, 1]),
        ),
        child: SizedBox.expand(child: _body(t)),
      ),
    );
  }

  Widget _body(_CdTheme t) {
    if (_loading) {
      return Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            SizedBox.square(
              dimension: 50,
              child: CircularProgressIndicator(color: t.accent, backgroundColor: t.accent.withValues(alpha: 0.15), strokeWidth: 4),
            ),
            const SizedBox(height: 20),
            Text('பாடநெறி விவரங்கள் ஏற்றப்படுகின்றன...', style: TextStyle(color: t.accentDark, fontSize: 15)),
          ],
        ),
      );
    }
    final course = _course;
    if (course == null) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(32),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Text('😔', style: TextStyle(fontSize: 56)),
              const SizedBox(height: 16),
              Text('பாடநெறி கிடைக்கவில்லை', style: TextStyle(color: t.title, fontSize: 20, fontWeight: FontWeight.w800)),
              const SizedBox(height: 8),
              Text('சர்வர் இணைப்பு இல்லாமல் இருக்கலாம். மீண்டும் முயற்சிக்கவும்.',
                  textAlign: TextAlign.center, style: TextStyle(color: t.text, fontSize: 14.4)),
              const SizedBox(height: 24),
              _gradientButton('மீண்டும் முயற்சி', _fetchCourse, radius: 14),
              const SizedBox(height: 12),
              SizedBox(
                width: double.infinity,
                child: OutlinedButton(
                  onPressed: _goBack,
                  style: OutlinedButton.styleFrom(
                    foregroundColor: t.text,
                    side: BorderSide(color: t.text.withValues(alpha: 0.2)),
                    padding: const EdgeInsets.symmetric(vertical: 14),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                  ),
                  child: const Text('திரும்பிச் செல்', style: TextStyle(fontWeight: FontWeight.w700)),
                ),
              ),
            ],
          ),
        ),
      );
    }

    final top = MediaQuery.paddingOf(context).top;
    final bottom = MediaQuery.paddingOf(context).bottom;
    final learn = [
      asList(course['what_you_learn']),
      asList(course['highlights']),
      asList(course['tags']),
    ].firstWhere((l) => l.isNotEmpty, orElse: () => const []);
    final price = course['price'] ?? 0;
    final original = course['original_price'];
    final discounted = original != null && asDouble(original) > asDouble(price);
    final cardDeco = BoxDecoration(
      color: Colors.white,
      borderRadius: BorderRadius.circular(20),
      border: Border.all(color: t.accent.withValues(alpha: 0.08)),
      boxShadow: [BoxShadow(color: t.shadow, blurRadius: 20, offset: const Offset(0, 4))],
    );

    return Stack(
      children: [
        Column(
          children: [
            // Sticky header
            ClipRect(
              child: BackdropFilter(
                filter: ImageFilter.blur(sigmaX: 10, sigmaY: 10),
                child: Container(
                  padding: EdgeInsets.fromLTRB(16, top + 14, 16, 14),
                  decoration: BoxDecoration(
                    color: t.headerBg,
                    border: Border(bottom: BorderSide(color: t.accent.withValues(alpha: 0.1))),
                  ),
                  child: Row(
                    children: [
                      Material(
                        color: t.accent.withValues(alpha: 0.1),
                        borderRadius: BorderRadius.circular(12),
                        child: InkWell(
                          borderRadius: BorderRadius.circular(12),
                          onTap: _goBack,
                          child: SizedBox.square(dimension: 40, child: Icon(Icons.chevron_left, color: t.backFg, size: 24)),
                        ),
                      ),
                      Expanded(
                        child: Text('பாடநெறி விவரம்',
                            textAlign: TextAlign.center, style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700, color: t.title)),
                      ),
                      const SizedBox(width: 40),
                    ],
                  ),
                ),
              ),
            ),
            Expanded(
              child: ListView(
                padding: EdgeInsets.fromLTRB(16, 16, 16, 96 + bottom),
                children: [
                  // Hero card
                  Container(
                    padding: const EdgeInsets.all(20),
                    decoration: cardDeco.copyWith(
                      border: Border.all(color: t.accent.withValues(alpha: 0.1)),
                      boxShadow: [BoxShadow(color: t.shadow, blurRadius: 24, offset: const Offset(0, 4))],
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
                          decoration: BoxDecoration(
                            color: _fromStore ? t.accent.withValues(alpha: 0.1) : const Color(0xFFFEF3C7),
                            border: Border.all(color: t.accent.withValues(alpha: 0.25)),
                            borderRadius: BorderRadius.circular(20),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(Icons.menu_book, size: 13, color: _fromStore ? t.accentDark : t.backFg),
                              const SizedBox(width: 4),
                              Text('பாடநெறி',
                                  style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700, color: _fromStore ? t.accentDark : t.backFg)),
                            ],
                          ),
                        ),
                        const SizedBox(height: 12),
                        Text(firstStr([course['name'], course['title']]),
                            style: TextStyle(fontSize: 20.8, fontWeight: FontWeight.w900, color: t.title, height: 1.35)),
                        const SizedBox(height: 10),
                        Text(str(course['description']), style: TextStyle(fontSize: 14.4, color: t.text, height: 1.6)),
                        const SizedBox(height: 16),
                        Wrap(
                          spacing: 8,
                          runSpacing: 8,
                          children: _loadingSyllabus
                              ? [for (var i = 0; i < 3; i++) const _Shimmer()]
                              : [
                                  _statChip(t, Icons.layers, '${_levels.length} நிலைகள்'),
                                  _statChip(t, Icons.article_outlined, '$_totalLessons படிப்புகள்'),
                                  _statChip(t, Icons.sports_esports, '$_totalActivities பயிற்சிகள்'),
                                ],
                        ),
                      ],
                    ),
                  ),
                  if (learn.isNotEmpty) ...[
                    const SizedBox(height: 12),
                    Container(
                      padding: const EdgeInsets.all(18),
                      decoration: cardDeco,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          _sectionTitle(t, Icons.auto_awesome, 'இதில் என்ன கற்கலாம்?'),
                          for (final item in learn)
                            Padding(
                              padding: const EdgeInsets.only(bottom: 10),
                              child: Row(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Container(
                                    width: 22,
                                    height: 22,
                                    margin: const EdgeInsets.only(top: 1),
                                    alignment: Alignment.center,
                                    decoration: BoxDecoration(
                                      color: const Color(0xFFECFDF5),
                                      shape: BoxShape.circle,
                                      border: Border.all(color: const Color(0xFF10B981), width: 1.5),
                                    ),
                                    child: Text('✓', style: TextStyle(color: t.check, fontSize: 12, fontWeight: FontWeight.w800)),
                                  ),
                                  const SizedBox(width: 10),
                                  Expanded(
                                    child: Text('$item',
                                        style: TextStyle(fontSize: 14, height: 1.5, color: _fromStore ? t.text : const Color(0xFF5C3317))),
                                  ),
                                ],
                              ),
                            ),
                        ],
                      ),
                    ),
                  ],
                  const SizedBox(height: 12),
                  Container(
                    padding: const EdgeInsets.all(18),
                    decoration: cardDeco,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        _sectionTitle(t, Icons.format_list_bulleted, 'பாடத்திட்டம் (Syllabus)'),
                        if (_loadingSyllabus)
                          Row(
                            children: [
                              SizedBox.square(dimension: 18, child: CircularProgressIndicator(color: t.accent, strokeWidth: 2.5)),
                              const SizedBox(width: 10),
                              Text('பாடத்திட்டம் ஏற்றப்படுகிறது...', style: TextStyle(fontSize: 14.4, color: t.text)),
                            ],
                          )
                        else if (_levels.isEmpty)
                          const Padding(
                            padding: EdgeInsets.symmetric(vertical: 16),
                            child: Center(
                              child: Text('பாடத்திட்டம் விரைவில் சேர்க்கப்படும்.', style: TextStyle(fontSize: 14, color: Color(0xFF9CA3AF))),
                            ),
                          )
                        else
                          for (var i = 0; i < _levels.length; i++) _levelItem(t, i, _levels[i]),
                      ],
                    ),
                  ),
                  const SizedBox(height: 12),
                  Container(
                    padding: const EdgeInsets.fromLTRB(18, 16, 18, 16),
                    decoration: cardDeco.copyWith(color: t.priceCard == null ? Colors.white : null, gradient: t.priceCard),
                    child: Column(
                      children: [
                        Row(
                          children: [
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text('முழு கட்டணம்', style: TextStyle(fontSize: 12.5, color: t.priceSub)),
                                  if (discounted)
                                    Text('₹$original',
                                        style: TextStyle(
                                          fontSize: 13,
                                          color: _fromStore ? const Color(0x80FFFFFF) : const Color(0xFF9CA3AF),
                                          decoration: TextDecoration.lineThrough,
                                        )),
                                ],
                              ),
                            ),
                            Text('₹$price', style: TextStyle(fontSize: 28.8, fontWeight: FontWeight.w900, color: t.priceText, letterSpacing: -1)),
                          ],
                        ),
                        if (discounted)
                          Container(
                            width: double.infinity,
                            margin: const EdgeInsets.only(top: 8),
                            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 5),
                            decoration: BoxDecoration(color: t.discountBg, borderRadius: BorderRadius.circular(8)),
                            child: Text('⚡ சிறப்பு தள்ளுபடி விலை!',
                                textAlign: TextAlign.center, style: TextStyle(color: t.discountFg, fontWeight: FontWeight.w700, fontSize: 13)),
                          ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      for (final b in const ['வாழ்நாள் அணுகல்', 'மொபைல் + வலை', 'சான்றிதழ்'])
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                          decoration: BoxDecoration(
                            color: Colors.white,
                            borderRadius: BorderRadius.circular(10),
                            border: Border.all(color: (_fromStore ? t.accent : const Color(0xFF10B981)).withValues(alpha: 0.2)),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(Icons.check_circle_outline, size: 14, color: _fromStore ? t.accent : const Color(0xFF059669)),
                              const SizedBox(width: 4),
                              Text(b,
                                  style: TextStyle(
                                    fontSize: 12.5,
                                    fontWeight: FontWeight.w600,
                                    color: _fromStore ? t.text : const Color(0xFF059669),
                                  )),
                            ],
                          ),
                        ),
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
        // Sticky enroll bar
        Positioned(
          left: 0,
          right: 0,
          bottom: 0,
          child: ClipRect(
            child: BackdropFilter(
              filter: ImageFilter.blur(sigmaX: 15, sigmaY: 15),
              child: Container(
                padding: EdgeInsets.fromLTRB(16, 12, 16, 12 + bottom),
                decoration: BoxDecoration(
                  color: t.headerBg.withValues(alpha: 0.95),
                  border: Border(top: BorderSide(color: t.accent.withValues(alpha: 0.1))),
                ),
                child: Opacity(
                  opacity: _buying ? 0.7 : 1,
                  child: Pressable(
                    onTap: _buying ? null : _enroll,
                    scale: 0.97,
                    child: Container(
                      padding: const EdgeInsets.all(16),
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(16),
                        gradient: LinearGradient(
                          begin: Alignment.topLeft,
                          end: Alignment.bottomRight,
                          colors: _fromStore ? [t.accent, t.accentDark] : const [Color(0xFFD97706), Color(0xFF92400E)],
                        ),
                        boxShadow: [BoxShadow(color: t.accent.withValues(alpha: 0.35), blurRadius: 24, offset: const Offset(0, 8))],
                      ),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: _buying
                            ? const [
                                SizedBox.square(dimension: 18, child: CircularProgressIndicator(color: Colors.white, strokeWidth: 2.5)),
                                SizedBox(width: 8),
                                Text('சேர்க்கப்படுகிறது...', style: TextStyle(color: Colors.white, fontWeight: FontWeight.w800, fontSize: 16)),
                              ]
                            : const [
                                Icon(Icons.bolt, color: Colors.white, size: 20),
                                SizedBox(width: 8),
                                Flexible(
                                  child: Text('இப்போது சேரவும் (Enroll Now)',
                                      style: TextStyle(color: Colors.white, fontWeight: FontWeight.w800, fontSize: 16)),
                                ),
                              ],
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }

  Widget _gradientButton(String label, VoidCallback onTap, {double radius = 14}) => Pressable(
        onTap: onTap,
        child: Container(
          width: double.infinity,
          padding: const EdgeInsets.symmetric(vertical: 14, horizontal: 28),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(radius),
            gradient: _fromStore
                ? const LinearGradient(colors: [Color(0xFF14B8A6), Color(0xFF0D9488)])
                : const LinearGradient(colors: [Color(0xFFD97706), Color(0xFFB45309)]),
          ),
          child: Text(label, textAlign: TextAlign.center, style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w800, fontSize: 15)),
        ),
      );

  Widget _statChip(_CdTheme t, IconData icon, String text) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
        decoration: BoxDecoration(
          color: t.soft,
          border: Border.all(color: t.accent.withValues(alpha: 0.18)),
          borderRadius: BorderRadius.circular(10),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 15, color: _fromStore ? t.accent : const Color(0xFFF59E0B)),
            const SizedBox(width: 5),
            Text(text, style: TextStyle(fontSize: 13, color: t.text, fontWeight: FontWeight.w600)),
          ],
        ),
      );

  Widget _sectionTitle(_CdTheme t, IconData icon, String text) => Padding(
        padding: const EdgeInsets.only(bottom: 14),
        child: Row(
          children: [
            Icon(icon, size: 18, color: _fromStore ? t.accent : const Color(0xFFF59E0B)),
            const SizedBox(width: 8),
            Expanded(child: Text(text, style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800, color: t.title))),
          ],
        ),
      );

  Widget _levelItem(_CdTheme t, int index, Map<String, dynamic> level) {
    final chapters = asMapList(level['chapters']);
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: t.accent.withValues(alpha: 0.12)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Container(
            color: t.soft,
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
            child: Row(
              children: [
                Container(
                  width: 28,
                  height: 28,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(gradient: t.levelBadge, borderRadius: BorderRadius.circular(8)),
                  child: Text('${index + 1}', style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w800, fontSize: 12.8)),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(str(level['name']), style: TextStyle(fontSize: 14.7, fontWeight: FontWeight.w700, color: t.title)),
                      Text('${chapters.length} படிப்புகள்', style: TextStyle(fontSize: 12, color: _fromStore ? t.text : t.backFg)),
                    ],
                  ),
                ),
                Icon(Icons.lock, size: 14, color: t.lock),
              ],
            ),
          ),
          if (chapters.isNotEmpty)
            Padding(
              padding: const EdgeInsets.fromLTRB(50, 6, 14, 10),
              child: Column(
                children: [
                  for (final ch in chapters)
                    Padding(
                      padding: const EdgeInsets.symmetric(vertical: 3.5),
                      child: Row(
                        children: [
                          Container(width: 6, height: 6, decoration: BoxDecoration(color: t.accent, shape: BoxShape.circle)),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(str(ch['name']),
                                style: TextStyle(fontSize: 13, color: _fromStore ? t.text : const Color(0xFF5C3317))),
                          ),
                          if (asList(ch['activities']).isNotEmpty)
                            Container(
                              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                              decoration: BoxDecoration(color: t.chapterActsBg, borderRadius: BorderRadius.circular(6)),
                              child: Text('${asList(ch['activities']).length} பயிற்சி',
                                  style: TextStyle(fontSize: 11.5, color: t.chapterActsFg)),
                            ),
                        ],
                      ),
                    ),
                ],
              ),
            ),
        ],
      ),
    );
  }
}

class _Shimmer extends StatefulWidget {
  const _Shimmer();

  @override
  State<_Shimmer> createState() => _ShimmerState();
}

class _ShimmerState extends State<_Shimmer> with SingleTickerProviderStateMixin {
  late final _c = AnimationController(vsync: this, duration: const Duration(milliseconds: 1200))..repeat();

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _c,
      builder: (_, _) {
        final x = -2 + 4 * _c.value;
        return Container(
          width: 80,
          height: 32,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(10),
            gradient: LinearGradient(
              begin: Alignment(x - 1, 0),
              end: Alignment(x + 1, 0),
              colors: const [Color(0xFFF3F4F6), Color(0xFFE5E7EB), Color(0xFFF3F4F6)],
            ),
          ),
        );
      },
    );
  }
}
