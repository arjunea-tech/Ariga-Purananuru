import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/config/env.dart';
import '../../../core/network/api.dart';
import '../../../core/utils/json.dart';

/// One page of `GET /courses`. The backend returns either a plain list or the
/// Laravel paginator shape `{ data, total, last_page }`.
class CoursePage {
  const CoursePage({required this.items, required this.total, required this.lastPage});

  final List<Map<String, dynamic>> items;
  final int total;
  final int lastPage;

  factory CoursePage.fromJson(dynamic res) {
    if (res is List) return CoursePage(items: asMapList(res), total: res.length, lastPage: 1);
    final map = asMap(res);
    final items = asMapList(map['data']);
    return CoursePage(
      items: items,
      total: asInt(map['total'], items.length),
      lastPage: asInt(map['last_page'], 1),
    );
  }
}

/// Every student-facing endpoint the Ionic screens call, in one place.
class LearningRepository {
  LearningRepository(this._api);

  final Api _api;

  Future<Map<String, dynamic>> dashboard() async => asMap(await _api.get('/student/dashboard'));

  Future<CoursePage> courses({int page = 1, int perPage = 10, String search = '', bool onlyPractice = false}) async {
    final res = await _api.get('/courses', query: {
      'per_page': perPage,
      'page': page,
      if (search.isNotEmpty) 'search': search,
      if (onlyPractice) 'only_practice': 'true',
    });
    return CoursePage.fromJson(res);
  }

  /// `GET /courses` without paging, as `kids-dashboard` calls it.
  Future<List<Map<String, dynamic>>> allCourses() async {
    final res = await _api.get('/courses');
    return CoursePage.fromJson(res).items;
  }

  Future<Map<String, dynamic>> playerStructure(Object courseId) async =>
      asMap(await _api.get('/courses/$courseId/player-structure'));

  Future<Map<String, dynamic>> chapter(Object chapterId) async => asMap(await _api.get('/chapters/$chapterId'));

  Future<List<Map<String, dynamic>>> activitiesByIds(Iterable<Object> ids) async =>
      asMapList(await _api.get('/activities', query: {'ids': ids.join(',')}));

  Future<Map<String, dynamic>> completeChapter(Object chapterId) async =>
      asMap(await _api.post('/chapters/$chapterId/complete'));

  Future<Map<String, dynamic>> recordActivity(Map<String, dynamic> body) async =>
      asMap(await _api.post('/student/record-activity', data: body));

  /// `GET /yappu-seer-words`: `{ seerName: [{word, hint}] }`.
  Future<Map<String, dynamic>> yappuSeerWords() async => asMap(await _api.get('/yappu-seer-words'));

  Future<void> resetProgress() => _api.post('/student/reset-progress');

  Future<List<Map<String, dynamic>>> announcements() async => asMapList(await _api.get('/announcements'));

  Future<List<String>> practiceWords() async {
    final res = await _api.get('/practice-words');
    if (res is List) return res.map((e) => e.toString()).toList();
    final map = asMap(res);
    if (map['data'] is List) return asList(map['data']).map((e) => e.toString()).toList();
    return map.values.whereType<String>().toList();
  }

  Future<String?> randomPracticeWord() async {
    final res = asMap(await _api.get('/practice-words/random'));
    final w = str(res['word']);
    return w.isEmpty ? null : w;
  }

  Future<List<Map<String, dynamic>>> storeCourses() async => asMapList(await _api.get('/store/courses'));

  Future<void> buyCourse(Object courseId) => _api.post('/payment/order', data: {'course_id': courseId});

  Future<Map<String, dynamic>> updateProfile({required String name, String? email, String? avatar}) async =>
      asMap(await _api.put('/profile', data: {
        'name': name,
        'email': email,
        'avatar': ?avatar,
      }));

  Future<List<Map<String, dynamic>>> myTickets() async => asMapList(asMap(await _api.get('/support/my-tickets'))['tickets']);

  Future<Map<String, dynamic>> submitTicket(Map<String, dynamic> body) async =>
      asMap(await _api.post('/support/tickets', data: body));

  Future<Map<String, dynamic>> assessment(Object id) async => asMap(await _api.get('/assessments/$id'));

  Future<Map<String, dynamic>> submitAssessment(Object id, Map<String, dynamic> body) async =>
      asMap(await _api.post('/assessments/$id/submit', data: body));

  /// Download link for an uploaded attachment; PDFs open inline.
  static String attachmentUrl(Map<String, dynamic> att) {
    final isPdf = str(att['file_extension']).toLowerCase() == 'pdf';
    return '${Env.apiBaseUrl}/attachments/${att['id']}/download?disposition=${isPdf ? 'inline' : 'attachment'}';
  }

  /// Replaces `activity_reference` blocks in each content's EditorJS JSON with
  /// the referenced activity (`resolveActivityReferences` in the Ionic app).
  Future<List<Map<String, dynamic>>> resolveActivityReferences(List<Map<String, dynamic>> contents) async {
    final positions = <(int, int, int)>[];
    final ids = <int>{};
    for (var ci = 0; ci < contents.length; ci++) {
      final raw = str(contents[ci]['text_content']).trim();
      if (!(raw.startsWith('{') && raw.endsWith('}'))) continue;
      final blocks = asList(asMap(tryDecode(raw))['blocks']);
      for (var bi = 0; bi < blocks.length; bi++) {
        final block = asMap(blocks[bi]);
        final data = asMap(block['data']);
        if (block['type'] == 'activity' && data['type'] == 'activity_reference') {
          final refId = asIntOrNull(data['activityReferenceId']);
          if (refId != null) {
            positions.add((ci, bi, refId));
            ids.add(refId);
          }
        }
      }
    }
    if (ids.isEmpty) return contents;

    try {
      final acts = {for (final a in await activitiesByIds(ids)) asInt(a['id']): a};
      for (final (ci, bi, refId) in positions) {
        final act = acts[refId];
        if (act == null) continue;
        final content = contents[ci];
        final parsed = asMap(tryDecode(str(content['text_content'])));
        final blocks = asList(parsed['blocks']);
        if (bi >= blocks.length) continue;
        final realData = act['data_json'] is String ? asMap(tryDecode(act['data_json'] as String)) : asMap(act['data_json']);
        final block = asMap(blocks[bi]);
        block['data'] = {...realData, 'type': act['type'], 'title': act['title']};
        blocks[bi] = block;
        parsed['blocks'] = blocks;
        content['text_content'] = jsonEncode(parsed);
      }
    } catch (_) {
      // Keep the unresolved contents, as the Ionic code does on error.
    }
    return contents;
  }

  /// Active contents of a chapter in sort order, with references resolved.
  Future<ResolvedChapter> resolvedChapter(Object chapterId) async {
    final data = await chapter(chapterId);
    final contents = asMapList(data['contents']).where((c) => c['is_active'] != false).toList()
      ..sort((a, b) => asInt(a['sort_order']).compareTo(asInt(b['sort_order'])));
    final resolved = await resolveActivityReferences(contents);
    return ResolvedChapter(info: data, contents: resolved, assessments: asMapList(data['assessments']));
  }
}

class ResolvedChapter {
  const ResolvedChapter({required this.info, required this.contents, required this.assessments});

  final Map<String, dynamic> info;
  final List<Map<String, dynamic>> contents;
  final List<Map<String, dynamic>> assessments;
}

final learningRepositoryProvider = Provider<LearningRepository>((ref) => LearningRepository(ref.watch(apiProvider)));

/// Cached seer word bank shared by the seer games.
final yappuSeerWordsProvider = FutureProvider<Map<String, dynamic>>((ref) => ref.watch(learningRepositoryProvider).yappuSeerWords());
