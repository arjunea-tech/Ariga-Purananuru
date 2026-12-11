import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/config/env.dart';
import '../../core/utils/json.dart';
import '../../shared/ui/bs.dart';
import '../../shared/ui/common.dart';
import '../../shared/ui/page_header.dart';
import '../learning/data/learning_repository.dart';

const teal = Color(0xFF14B8A6);
const tealDark = Color(0xFF0D9488);

/// Courses the student can still buy (`GET /store/courses`).
final storeCoursesProvider = FutureProvider.autoDispose<List<Map<String, dynamic>>>((ref) {
  return ref.watch(learningRepositoryProvider).storeCourses();
});

/// Store tab: port of the Ionic `store` page.
class StoreScreen extends ConsumerWidget {
  const StoreScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final courses = ref.watch(storeCoursesProvider);
    return Scaffold(
      backgroundColor: const Color(0xFFF8F9FD),
      body: Column(
        children: [
          PageHeader(
            theme: HeaderTheme.teal,
            title: 'Course Store',
            icon: Icons.storefront,
            onBack: () => context.go('/home'),
            backColor: teal,
            backBackground: const Color(0x1A14B8A6),
            trailing: const HeaderBadge(icon: Icons.shopping_cart, color: teal, background: Color(0x1A14B8A6)),
          ),
          Expanded(
            child: RefreshIndicator(
              color: teal,
              onRefresh: () => ref.refresh(storeCoursesProvider.future),
              child: courses.when(
                loading: () => ListView(children: const [
                  SizedBox(height: 48),
                  LoadingBlock(message: 'Loading available courses...', color: teal),
                ]),
                // Ionic leaves the list empty when the call fails.
                error: (_, _) => _list(context, const []),
                data: (list) => _list(context, list),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _list(BuildContext context, List<Map<String, dynamic>> courses) {
    final bottom = 24 + MediaQuery.paddingOf(context).bottom;
    if (courses.isEmpty) {
      return ListView(
        padding: EdgeInsets.fromLTRB(16, 16, 16, bottom),
        children: [
          Container(
            padding: const EdgeInsets.symmetric(vertical: 48, horizontal: 16),
            decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(16), boxShadow: shadowSm),
            child: const Column(
              children: [
                Text('🛍️', style: TextStyle(fontSize: 40)),
                SizedBox(height: 8),
                Text('You own everything!', style: TextStyle(fontWeight: FontWeight.w700, fontSize: 18, color: Bs.dark)),
                SizedBox(height: 4),
                Text('There are no new courses available for purchase right now.',
                    textAlign: TextAlign.center, style: TextStyle(fontSize: 13, color: Bs.muted)),
              ],
            ),
          ),
        ],
      );
    }
    return ListView(
      padding: EdgeInsets.fromLTRB(16, 16, 16, bottom),
      children: [
        const Padding(
          padding: EdgeInsets.fromLTRB(4, 0, 4, 16),
          child: Row(
            children: [
              Icon(Icons.bookmark_added, color: teal, size: 18),
              SizedBox(width: 8),
              Text('Available Courses', style: TextStyle(fontWeight: FontWeight.w700, fontSize: 16, color: Bs.dark)),
            ],
          ),
        ),
        for (final c in courses)
          Padding(
            padding: const EdgeInsets.only(bottom: 24),
            child: _StoreCourseCard(
              course: c,
              onTap: () => context.push('/course-details/${c['id']}?from=store'),
            ),
          ),
      ],
    );
  }
}

class _StoreCourseCard extends StatelessWidget {
  const _StoreCourseCard({required this.course, required this.onTap});

  final Map<String, dynamic> course;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final cover = str(course['cover_image']);
    final description = str(course['description']);
    final original = str(course['original_price']);
    return Pressable(
      onTap: onTap,
      child: Container(
        clipBehavior: Clip.antiAlias,
        decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(16), boxShadow: shadowSm),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            SizedBox(
              height: 180,
              child: cover.isEmpty
                  ? _placeholder()
                  : Image.network(
                      Env.resolveFileUrl(cover),
                      fit: BoxFit.cover,
                      errorBuilder: (_, _, _) => const ColoredBox(color: Bs.slate200),
                    ),
            ),
            Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(str(course['name']), style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 16.8, height: 1.4, color: Bs.dark)),
                  const SizedBox(height: 4),
                  Text(
                    description.isEmpty ? 'A comprehensive learning module.' : description,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(fontSize: 13.6, height: 1.5, color: Bs.secondary),
                  ),
                  const SizedBox(height: 16),
                  const Divider(height: 1, color: Bs.border),
                  const SizedBox(height: 8),
                  Row(
                    children: [
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
                        decoration: BoxDecoration(color: teal.withValues(alpha: 0.1), borderRadius: BorderRadius.circular(30)),
                        child: Text('₹${str(course['price'])}',
                            style: const TextStyle(color: tealDark, fontWeight: FontWeight.w800, fontSize: 13.6)),
                      ),
                      if (original.isNotEmpty) ...[
                        const SizedBox(width: 8),
                        Text('₹$original',
                            style: const TextStyle(fontSize: 12, color: Bs.muted, decoration: TextDecoration.lineThrough)),
                      ],
                      const Spacer(),
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 22, vertical: 9),
                        decoration: BoxDecoration(
                          color: teal,
                          borderRadius: BorderRadius.circular(30),
                          boxShadow: const [BoxShadow(color: Color(0x4014B8A6), blurRadius: 12, offset: Offset(0, 4))],
                        ),
                        child: const Text('Buy Now', style: TextStyle(color: Colors.white, fontWeight: FontWeight.w700, fontSize: 12.8)),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _placeholder() => const DecoratedBox(
        decoration: BoxDecoration(gradient: LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight, colors: [teal, tealDark])),
        child: Center(child: Text('📚', style: TextStyle(fontSize: 40))),
      );
}
