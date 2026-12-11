import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/utils/json.dart';
import '../../shared/ui/bs.dart';
import '../../shared/ui/common.dart';
import '../../shared/ui/page_header.dart';
import '../learning/data/learning_repository.dart';

final announcementsProvider = FutureProvider.autoDispose<List<Map<String, dynamic>>>((ref) {
  return ref.watch(learningRepositoryProvider).announcements();
});

/// Student view of the Ionic `announcements` page (the create/edit/delete
/// tools are admin-only and stay on the web).
class AnnouncementsScreen extends ConsumerWidget {
  const AnnouncementsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final list = ref.watch(announcementsProvider);
    return Scaffold(
      backgroundColor: const Color(0xFFF8F9FD),
      body: Column(
        children: [
          PageHeader(
            theme: HeaderTheme.blue,
            title: 'Announcements',
            icon: Icons.campaign,
            onBack: () => context.canPop() ? context.pop() : context.go('/home'),
          ),
          Expanded(
            child: RefreshIndicator(
              onRefresh: () => ref.refresh(announcementsProvider.future),
              child: list.when(
                loading: () => ListView(children: const [LoadingBlock(message: 'Loading announcements...', color: Bs.primary)]),
                error: (_, _) => ListView(
                  padding: const EdgeInsets.all(16),
                  children: [
                    Container(
                      padding: const EdgeInsets.all(14),
                      decoration: BoxDecoration(color: Bs.dangerSubtle, borderRadius: BorderRadius.circular(8), boxShadow: shadowSm),
                      child: const Row(
                        children: [
                          Icon(Icons.warning_rounded, color: Color(0xFF58151C), size: 18),
                          SizedBox(width: 8),
                          Text('Failed to load announcements.', style: TextStyle(color: Color(0xFF58151C))),
                        ],
                      ),
                    ),
                  ],
                ),
                data: (items) => ListView(
                  padding: EdgeInsets.fromLTRB(16, 16, 16, 24 + MediaQuery.paddingOf(context).bottom),
                  children: items.isEmpty ? [_empty()] : [for (final a in items) _card(a)],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _empty() => const Padding(
        padding: EdgeInsets.symmetric(vertical: 48),
        child: Column(
          children: [
            CircleAvatar(radius: 40, backgroundColor: Bs.light, child: Icon(Icons.inbox_outlined, size: 36, color: Color(0x806C757D))),
            SizedBox(height: 16),
            Text('No Announcements', style: TextStyle(fontWeight: FontWeight.w700, fontSize: 18, color: Bs.dark)),
            SizedBox(height: 4),
            Text('There are no active announcements to display.', style: TextStyle(color: Bs.secondary)),
          ],
        ),
      );

  Widget _card(Map<String, dynamic> a) {
    final date = DateTime.tryParse(str(a['created_at']));
    final roles = asList(a['target_roles']).map((e) => e.toString()).toList();
    return Container(
      margin: const EdgeInsets.only(bottom: 24),
      padding: const EdgeInsets.all(24),
      decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(16), boxShadow: shadowSm),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              if (date != null)
                Pill(DateFormat('MMM d, y, h:mm:ss a').format(date.toLocal()),
                    icon: Icons.event, background: Bs.primarySubtle, color: Bs.primary),
              if (roles.isEmpty)
                const Pill('All Users', background: Bs.successSubtle, color: Bs.success)
              else
                for (final r in roles)
                  Pill(r.isEmpty ? r : '${r[0].toUpperCase()}${r.substring(1)}', background: Bs.slate200, color: Bs.secondary),
            ],
          ),
          const SizedBox(height: 16),
          Text(str(a['title']), style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 20, color: Bs.dark)),
          const SizedBox(height: 12),
          Text(str(a['message']), style: const TextStyle(color: Bs.secondary, height: 1.5)),
        ],
      ),
    );
  }
}
