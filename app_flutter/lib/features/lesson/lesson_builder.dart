import '../../core/utils/json.dart';
import '../learning/data/learning_repository.dart';

enum StepType { intro, video, pdf, reading, practice, activity, assessment, remediation }

/// One screen of the lesson player (`LessonStep` in `course-player.ts`).
class LessonStep {
  const LessonStep({required this.type, required this.title, this.activityId, this.chapterId, this.pages = const [], this.block, this.text = ''});

  final StepType type;
  final String title;
  final String? activityId;

  /// The chapter a game came from, as game mode mixes several.
  final int? chapterId;

  /// Reading: pages, each a list of EditorJS blocks.
  final List<List<Map<String, dynamic>>> pages;

  /// Activity / assessment: the EditorJS `activity` block (`block['data']` is the activity).
  final Map<String, dynamic>? block;

  /// Remediation message.
  final String text;

  Map<String, dynamic> get activity => asMap(block?['data']);

  /// A fresh copy for a retry, so the activity widget resets.
  LessonStep retry() => LessonStep(
        type: type,
        title: '$title (Retry)',
        activityId: activityId,
        chapterId: chapterId,
        pages: pages,
        block: block == null ? null : deepCopy(block) as Map<String, dynamic>,
        text: text,
      );
}

const remediationTitle = 'மீண்டும் முயற்சி செய்வோம்!';

LessonStep remediationStep() => const LessonStep(
      type: StepType.remediation,
      title: remediationTitle,
      text: 'சில கேள்விகளுக்குத் தவறாகப் பதில் அளித்துவிட்டீர்கள்! கவலை வேண்டாம், மீண்டும் ஒருமுறை முயற்சி செய்வோம்! உங்களால் முடியும்! ✨',
    );

/// In the lesson ("content") view, contents named as practice are left out.
List<Map<String, dynamic>> filterLessonContents(List<Map<String, dynamic>> contents) => contents.where((c) {
      final title = firstStr([c['title'], c['name']]).toLowerCase();
      if (title.contains('பாடம்') || title.contains('lesson') || title.contains('concept')) return true;
      return !title.contains('பயிற்சி') && !title.contains('practice') && !title.contains('activity');
    }).toList();

final _pageSplit = RegExp(r'(?<=[\.\?\!]\s+)|(?=<h[1-6]|<p|<ul|<ol|<li|<div|<br|\n)', caseSensitive: false);
final _wordSplit = RegExp(r'(?<=\s+)');

/// Splits long HTML into ~500-character pages at sentence or tag boundaries.
List<String> _splitHtml(String rawHtml) {
  var parts = rawHtml.split(_pageSplit);
  if (parts.length == 1 && parts.first.length > 500) parts = rawHtml.split(_wordSplit);
  final pages = <String>[];
  var current = '';
  for (final part in parts) {
    if (current.length + part.length > 500 && current.isNotEmpty) {
      pages.add(current);
      current = part;
    } else {
      current += part;
    }
  }
  if (current.isNotEmpty) pages.add(current);
  return pages;
}

Map<String, dynamic> _paragraph(String html) => {
      'type': 'paragraph',
      'data': {'text': html},
    };

String _actName(String type) {
  if (type == 'mcq') return 'Multiple Choice';
  return type.split('-').map((w) => w.isEmpty ? w : w[0].toUpperCase() + w.substring(1)).join(' ');
}

/// Eluthu-style banks (40+ questions): 5 from the first 30 and 5 from the
/// rest. Otherwise de-duplicate the multi-question yappu games and keep 10.
List<Map<String, dynamic>> _prepareActivities(List<Map<String, dynamic>> blocks, String Function(Map<String, dynamic>) typeOf) {
  if (blocks.length >= 40) {
    final basic = shuffled(blocks.sublist(0, 30)).take(5);
    final special = shuffled(blocks.sublist(30)).take(5);
    return shuffled([...basic, ...special]);
  }
  final seen = <String>{};
  final deduped = <Map<String, dynamic>>[];
  for (final b in blocks) {
    final type = typeOf(b);
    if (type.startsWith('yappu-')) {
      if (seen.add(type)) deduped.add(b);
    } else {
      deduped.add(b);
    }
  }
  final out = shuffled(deduped);
  return out.length > 10 ? out.sublist(0, 10) : out;
}

/// `generateLessonSequence` from `course-player.ts`. [contentView] is true for
/// lessons opened from the Learn tab, which show reading pages only.
List<LessonStep> generateLessonSequence(
  List<Map<String, dynamic>> contents,
  List<Map<String, dynamic>> chapterAssessments, {
  required bool contentView,
}) {
  final steps = <LessonStep>[];

  for (final content in contents) {
    final title = firstStr([content['title'], content['name']]);
    final raw = str(content['text_content']);
    if (raw.isNotEmpty) {
      final trimmed = raw.trim();
      final parsed = trimmed.startsWith('{') && trimmed.endsWith('}') ? tryDecode(trimmed) : null;

      if (parsed is Map) {
        final blocks = asMapList(parsed['blocks']);
        const nonReading = {'activity', 'video', 'embed', 'youtube', 'practice', 'pdf', 'assessment'};
        final reading = blocks.where((b) => !nonReading.contains(b['type'])).toList();
        final activities = blocks.where((b) => b['type'] == 'activity').toList();
        final assessments = blocks.where((b) => b['type'] == 'assessment').toList();

        if (reading.isNotEmpty) {
          final processed = <Map<String, dynamic>>[];
          for (final b in reading) {
            final text = asMap(b['data'])['text'];
            final isText = b['type'] == 'paragraph' || b['type'] == 'text';
            if (isText &&
                text is String &&
                text.length > 400 &&
                !text.contains('<table') &&
                !text.contains('<ul') &&
                !text.contains('<ol') &&
                !text.contains('<div') &&
                !text.contains('<li') &&
                !text.contains('class=')) {
              processed.addAll(_splitHtml(text).map(_paragraph));
            } else {
              processed.add(b);
            }
          }

          final grouped = <List<Map<String, dynamic>>>[];
          var group = <Map<String, dynamic>>[];
          var groupLength = 0;
          for (final b in processed) {
            final t = asMap(b['data'])['text'];
            final len = t is String ? t.length : 100;
            if (groupLength > 0 && groupLength + len > 600) {
              grouped.add(group);
              group = [b];
              groupLength = len;
            } else {
              group.add(b);
              groupLength += len;
              if (group.length >= 3 && b['type'] != 'header') {
                grouped.add(group);
                group = [];
                groupLength = 0;
              }
            }
          }
          if (group.isNotEmpty) grouped.add(group);
          steps.add(LessonStep(type: StepType.reading, title: title, pages: grouped));
        }

        if (activities.isNotEmpty && !contentView) {
          final prepared = _prepareActivities(activities, (b) => str(asMap(b['data'])['type']));
          for (final (idx, block) in prepared.indexed) {
            final type = str(asMap(block['data'])['type']);
            steps.add(LessonStep(
              type: StepType.activity,
              title: '${idx + 1}. Activity - ${type.isEmpty ? 'Unknown' : _actName(type)}',
              activityId: 'q_$idx',
              block: block,
            ));
          }
        }

        if (assessments.isNotEmpty && !contentView) {
          for (final block in assessments) {
            steps.add(LessonStep(type: StepType.assessment, title: 'Final Assessment', block: block));
          }
        }
      } else {
        final pages = raw.length > 400 ? _splitHtml(raw).map((p) => [_paragraph(p)]).toList() : [[_paragraph(raw)]];
        steps.add(LessonStep(type: StepType.reading, title: title, pages: pages));
      }
    }

    if (asList(content['assessments']).isNotEmpty && !contentView) {
      steps.add(LessonStep(type: StepType.assessment, title: firstStr([content['title']], '${str(content['name'])} - Quiz')));
    }
  }

  if (chapterAssessments.isNotEmpty && !contentView) {
    steps.add(const LessonStep(type: StepType.assessment, title: 'Chapter Quiz'));
  }
  return steps;
}

/// `loadGameModeSequence`: every activity of [gameType] across a level's chapters.
List<LessonStep> gameModeSequence(List<ResolvedChapter> chapters, String gameType) {
  final steps = <(Map<String, dynamic>, String, String, int)>[];
  var actIndex = 0;
  for (final chapter in chapters) {
    final chapterId = asInt(chapter.info['id']);
    for (final content in chapter.contents) {
      final parsed = tryDecode(str(content['text_content']));
      if (parsed is! Map) continue;
      for (final (idx, block) in asMapList(parsed['blocks']).indexed) {
        final data = asMap(block['data']);
        final type = str(data['type']);
        if (block['type'] == 'activity' && data.isNotEmpty && (type == gameType || gameType.isEmpty || gameType == 'all')) {
          final name = _actName(type.isEmpty ? gameType : type);
          final title = str(data['title']);
          steps.add((block, title.isNotEmpty ? title : '$name - ${++actIndex}', 'c${str(content['id'])}_$idx', chapterId));
        }
      }
    }
    for (final act in asMapList(chapter.info['activities'])) {
      final type = str(act['type']);
      if (type != gameType && gameType.isNotEmpty && gameType != 'all') continue;
      final data = {...asMap(act['data_json']), 'type': type, 'title': str(act['title'])};
      final name = _actName(type.isEmpty ? gameType : type);
      final title = str(act['title']);
      steps.add(({'type': 'activity', 'data': data}, title.isNotEmpty ? title : '$name - ${++actIndex}', 'act_${str(act['id'])}', chapterId));
    }
  }

  // As in the Ionic code, game mode reads `block.data.data.type` here, which is
  // normally empty, so its yappu de-duplication rarely applies.
  final prepared = _prepareActivities(steps.map((s) => s.$1).toList(), (b) => str(asMap(asMap(b['data'])['data'])['type']));
  final byBlock = {for (final s in steps) s.$1: s};
  return [
    for (final b in prepared)
      LessonStep(type: StepType.activity, title: byBlock[b]!.$2, activityId: byBlock[b]!.$3, chapterId: byBlock[b]!.$4, block: b),
  ];
}
