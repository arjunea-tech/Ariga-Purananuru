import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/utils/json.dart';
import 'learning_repository.dart';

/// `GET /student/dashboard`. Screens call `ref.invalidate` to refetch it when
/// they open, as each Ionic page fetches it on init.
final dashboardProvider = FutureProvider.autoDispose<Map<String, dynamic>>((ref) {
  return ref.watch(learningRepositoryProvider).dashboard();
});

/// `GET /courses/{id}/player-structure`.
final courseStructureProvider = FutureProvider.autoDispose.family<Map<String, dynamic>, int>((ref, courseId) {
  return ref.watch(learningRepositoryProvider).playerStructure(courseId);
});

/// A chapter with its contents and resolved activities. Kept for the session,
/// like `resolvedChaptersMap` in `learn-modules.ts`.
final resolvedChapterProvider = FutureProvider.family<ResolvedChapter, int>((ref, chapterId) {
  return ref.watch(learningRepositoryProvider).resolvedChapter(chapterId);
});

/// IDs of completed chapters from a dashboard response.
Set<int> completedChapterIds(Map<String, dynamic>? dashboard) =>
    asList(dashboard?['completed_chapter_ids']).map(asIntOrNull).whereType<int>().toSet();

/// Courses the student is enrolled in (those that have a course progression),
/// each with its `progress` percentage, as `kids-dashboard` and `learn-modules` build it.
List<Map<String, dynamic>> enrolledCourses(List<Map<String, dynamic>> courses, Map<String, dynamic> dashboard) {
  final progressions = asMapList(dashboard['course_progressions']);
  return [
    for (final c in courses)
      if (progressions.any((p) => asInt(p['course_id']) == asInt(c['id'])))
        {
          ...c,
          'progress': asDouble(progressions.firstWhere((p) => asInt(p['course_id']) == asInt(c['id']))['percentage']).round(),
        },
  ];
}
