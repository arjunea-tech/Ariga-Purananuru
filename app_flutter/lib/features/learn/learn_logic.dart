import 'package:material_ui/material_ui.dart';

import '../../core/config/env.dart';
import '../../core/utils/json.dart';
import '../activities/activity_meta.dart';
import '../learning/data/learning_repository.dart';

enum ModuleStatus { completed, inProgress, locked }

class LearnChapter {
  const LearnChapter({required this.id, required this.name, required this.description});

  final int id;
  final String name;
  final String description;
}

/// A course level, shown as a "module" card (`LearningModule` in `learn-modules.ts`).
class LearnModule {
  const LearnModule({
    required this.id,
    required this.titleTa,
    required this.titleEn,
    required this.status,
    required this.description,
    required this.chapters,
  });

  final String id;
  final String titleTa;
  final String titleEn;
  final ModuleStatus status;
  final String description;
  final List<LearnChapter> chapters;

  bool isCompleted(Set<int> done) => chapters.isNotEmpty && chapters.every((c) => done.contains(c.id));
}

/// `syncModulesWithBackendStructure` + `updateModuleStatuses`: modules from the
/// player structure, with strict-mode unlocking unless the course is freestyle.
List<LearnModule> buildModules(Map<String, dynamic> structure, Set<int> done) {
  final levels = asMapList(structure['levels']);
  final modeStr = firstStr([structure['mode'], structure['learning_mode'], structure['type']]).toLowerCase();
  final freestyle = modeStr.contains('free') || modeStr.contains('open');

  var prevDone = true;
  final modules = <LearnModule>[];
  for (var index = 0; index < levels.length; index++) {
    final lvl = levels[index];
    final chapters = [
      for (final c in asMapList(lvl['chapters']))
        LearnChapter(
          id: asInt(c['id']),
          name: firstStr([c['name'], c['title']], 'பாட அத்தியாயம்'),
          description: firstStr([extractPlainDescription(str(c['description'])), c['code']]),
        ),
    ];
    final completed = chapters.isNotEmpty && chapters.every((c) => done.contains(c.id));
    final anyDone = chapters.any((c) => done.contains(c.id));

    ModuleStatus status;
    if (freestyle) {
      status = completed ? ModuleStatus.completed : ModuleStatus.inProgress;
    } else if (completed) {
      status = ModuleStatus.completed;
      prevDone = true;
    } else if (index == 0 || prevDone || anyDone) {
      status = ModuleStatus.inProgress;
      prevDone = false;
    } else {
      status = ModuleStatus.locked;
      prevDone = false;
    }

    final name = str(lvl['name']);
    modules.add(LearnModule(
      id: lvl['id'] != null ? lvl['id'].toString() : 'level_${index + 1}',
      titleTa: firstStr([lvl['name']], 'நிலை ${index + 1}'),
      titleEn: firstStr([lvl['code'], lvl['slug']], 'Level ${index + 1}'),
      status: status,
      description: firstStr([lvl['description']], '${name.isEmpty ? 'பாட நிலை' : name} பற்றிய பாடங்கள்'),
      chapters: chapters,
    ));
  }
  return modules;
}

/// Plain text from a description that may be EditorJS JSON.
String extractPlainDescription(String raw) {
  final trimmed = raw.trim();
  if (!trimmed.startsWith('{')) return trimmed;
  final parsed = tryDecode(trimmed);
  if (parsed is Map) {
    for (final block in asList(parsed['blocks'])) {
      final data = asMap(asMap(block)['data']);
      final text = firstStr([data['text'], data['content']]);
      if (text.isNotEmpty) {
        final plain = stripHtml(text);
        if (plain.isNotEmpty) return plain;
      }
    }
  }
  return trimmed;
}

int _jsHash(String id) {
  var a = 0;
  for (final c in id.codeUnits) {
    a = (((a << 5) - a) + c).toSigned(32);
  }
  return a.abs();
}

const _categoryBgs = [0xFFFEF3C7, 0xFFE0F2FE, 0xFFDCFCE7, 0xFFFCE7F3, 0xFFF3E8FF, 0xFFFFEDD5, 0xFFE0E7FF];
const _letterColors = [0xFFB45309, 0xFF0369A1, 0xFF15803D, 0xFFBE185D, 0xFF6D28D9, 0xFFC2410C, 0xFF4338CA];

Color categoryBg(String id) => Color(_categoryBgs[_jsHash(id) % _categoryBgs.length]);
Color letterColor(String id) => Color(_letterColors[_jsHash(id) % _letterColors.length]);

/// The first letter of a module's title, used as its icon.
String categoryLetter(String id, [String? title]) {
  final src = (title == null || title.isEmpty ? id : title).trim();
  return src.isEmpty ? '•' : src.characters.first.toUpperCase();
}

class ModuleActivity {
  const ModuleActivity({required this.id, required this.title, required this.type, required this.chapterId});

  final String id;
  final String title;
  final String type;
  final int chapterId;
}

class ActivityGroup {
  ActivityGroup(this.type, this.meta);

  final String type;
  final ActivityMeta meta;
  final List<ModuleActivity> activities = [];
}

/// `getCategoryActivities`: activity blocks in the chapters' content plus
/// activities attached to the chapters directly.
List<ModuleActivity> moduleActivities(LearnModule mod, Map<int, ResolvedChapter> cache) {
  final out = <ModuleActivity>[];
  final seen = <String>{};
  for (final chap in mod.chapters) {
    final cached = cache[chap.id];
    if (cached == null) continue;
    for (final content in cached.contents) {
      final blocks = asList(asMap(tryDecode(str(content['text_content'])))['blocks']);
      for (var idx = 0; idx < blocks.length; idx++) {
        final block = asMap(blocks[idx]);
        final data = asMap(block['data']);
        if (block['type'] != 'activity' || data.isEmpty) continue;
        final type = str(data['type']);
        final id = firstStr([data['activityId'], data['activityReferenceId'], block['id']], 'act_${chap.id}_${content['id'] ?? ''}_${type}_$idx');
        if (seen.add(id)) {
          out.add(ModuleActivity(
            id: id,
            title: firstStr([data['title'], data['question']], ActivityMeta.defaultTitle(type)),
            type: type.isEmpty ? 'activity' : type,
            chapterId: chap.id,
          ));
        }
      }
    }
    final direct = asMapList(cached.info['activities']);
    for (var idx = 0; idx < direct.length; idx++) {
      final act = direct[idx];
      final id = firstStr([act['id']], 'direct_act_${chap.id}_$idx');
      if (seen.add(id)) {
        final type = str(act['type']);
        out.add(ModuleActivity(
          id: id,
          title: firstStr([act['title'], act['question']], ActivityMeta.defaultTitle(type)),
          type: type.isEmpty ? 'activity' : type,
          chapterId: chap.id,
        ));
      }
    }
  }
  return out;
}

List<ActivityGroup> groupActivities(List<ModuleActivity> activities) {
  final groups = <String, ActivityGroup>{};
  for (final a in activities) {
    groups.putIfAbsent(a.type, () => ActivityGroup(a.type, ActivityMeta.of(a.type))).activities.add(a);
  }
  return groups.values.toList();
}

class ModuleFile {
  const ModuleFile({required this.chapterName, required this.fileName, required this.url});

  final String chapterName;
  final String fileName;
  final String url;
}

/// `getCategoryVideos`: external URLs on each content plus video/embed blocks.
List<ModuleFile> moduleVideos(LearnModule mod, Map<int, ResolvedChapter> cache) {
  final out = <ModuleFile>[];
  for (final chap in mod.chapters) {
    final cached = cache[chap.id];
    if (cached == null) continue;
    final chapterName = chap.name.isEmpty ? 'அத்தியாயம்' : chap.name;
    for (final cont in cached.contents) {
      final raw = cont['urls'] ?? cont['external_url'];
      final urls = raw is List ? raw : (truthy(raw) ? [raw] : const []);
      for (var i = 0; i < urls.length; i++) {
        final url = urls[i];
        if (url is String && url.trim().isNotEmpty) {
          out.add(ModuleFile(
            chapterName: chapterName,
            fileName: firstStr([cont['title'], cont['name']], 'காணொளி ${i + 1}'),
            url: Env.resolveFileUrl(url),
          ));
        }
      }
      for (final b in asList(asMap(tryDecode(str(cont['text_content'])))['blocks'])) {
        final block = asMap(b);
        final type = block['type'];
        final data = asMap(block['data']);
        if ((type == 'video' || type == 'embed' || type == 'youtube') && data.isNotEmpty) {
          final url = firstStr([data['url'], data['embed'], data['source']]);
          if (url.isNotEmpty) {
            out.add(ModuleFile(
              chapterName: chapterName,
              fileName: firstStr([data['title'], data['caption'], cont['title'], cont['name']], 'காணொளி (Video)'),
              url: Env.resolveFileUrl(url),
            ));
          }
        }
      }
    }
  }
  return out;
}

/// `getCategoryDocuments`: attachments plus PDF blocks.
List<ModuleFile> moduleDocuments(LearnModule mod, Map<int, ResolvedChapter> cache) {
  final out = <ModuleFile>[];
  for (final chap in mod.chapters) {
    final cached = cache[chap.id];
    if (cached == null) continue;
    final chapterName = chap.name.isEmpty ? 'அத்தியாயம்' : chap.name;
    for (final cont in cached.contents) {
      for (final att in asMapList(cont['attachments'])) {
        out.add(ModuleFile(
          chapterName: chapterName,
          fileName: firstStr([att['alias_name'], att['original_name']], 'பாட புத்தகம் / ஆவணம்'),
          url: LearningRepository.attachmentUrl(att),
        ));
      }
      for (final b in asList(asMap(tryDecode(str(cont['text_content'])))['blocks'])) {
        final block = asMap(b);
        final data = asMap(block['data']);
        if (block['type'] == 'pdf' && str(data['url']).isNotEmpty) {
          out.add(ModuleFile(
            chapterName: chapterName,
            fileName: firstStr([data['title']], 'பாட புத்தகம் (PDF)'),
            url: Env.resolveFileUrl(str(data['url'])),
          ));
        }
      }
    }
  }
  return out;
}
