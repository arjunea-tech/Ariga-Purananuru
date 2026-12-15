import 'dart:math';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/utils/json.dart';
import '../learning/data/learning_providers.dart';

class BadgeDetail {
  const BadgeDetail({required this.name, required this.description, required this.icon, required this.bg, required this.xp});
  final String name;
  final String description;
  final String icon;
  final Color bg;
  final int xp;
}

class SkillMastery {
  const SkillMastery({required this.courseId, required this.topic, required this.mastery, required this.color});
  final String courseId;
  final String topic;
  final num mastery;
  final Color color;
}

class EnrolledCourse {
  const EnrolledCourse({
    required this.id,
    required this.name,
    required this.completion,
    required this.accuracy,
    required this.questionsAnswered,
    required this.correctAnswers,
    required this.wrongAnswers,
    required this.streakDays,
    required this.xpPoints,
    required this.certDate,
    required this.certId,
    required this.skillMastery,
  });

  final String id;
  final String name;
  final int completion;
  final int accuracy;
  final int questionsAnswered;
  final int correctAnswers;
  final int wrongAnswers;
  final int streakDays;
  final int xpPoints;
  final String certDate;
  final String certId;
  final List<SkillMastery> skillMastery;
}

/// The profile page's view of `GET /student/dashboard`, built the way the
/// Ionic `student-profile` component reads it.
class ProfileData {
  const ProfileData({
    this.xpPoints = 0,
    this.completion = 0,
    this.accuracy = 0,
    this.streakDays = 0,
    this.questionsAnswered = 0,
    this.correctAnswers = 0,
    this.wrongAnswers = 0,
    this.badges = const [],
    this.skillMastery = const [],
    this.courses = const [],
  });

  final int xpPoints;
  final int completion;
  final int accuracy;
  final int streakDays;
  final int questionsAnswered;
  final int correctAnswers;
  final int wrongAnswers;
  final List<BadgeDetail> badges;
  final List<SkillMastery> skillMastery;
  final List<EnrolledCourse> courses;

  static final _rand = Random();
  static String _randomCertId() => (100000 + _rand.nextInt(900000)).toString();

  static String todayCertDate() {
    final now = DateTime.now();
    try {
      return DateFormat.yMMMd('ta').format(now);
    } catch (_) {
      return DateFormat.yMMMd().format(now);
    }
  }

  static Color _hex(Object? s, Color fallback) {
    if (s is! String) return fallback;
    var h = s.replaceFirst('#', '').trim();
    if (h.length == 3) h = h.split('').map((c) => '$c$c').join();
    final v = int.tryParse(h, radix: 16);
    return v == null || h.length != 6 ? fallback : Color(0xFF000000 | v);
  }

  static int? _int(Object? v) => v is num ? v.round() : null;

  static const _palette = [
    Color(0xFF22C55E),
    Color(0xFF00B894),
    Color(0xFF3B82F6),
    Color(0xFF8B5CF6),
    Color(0xFFEC4899),
    Color(0xFFF59E0B),
  ];

  static const _badgeColors = {
    'first_step': Color(0xFF6366F1),
    'bookworm': Color(0xFF10B981),
    'scholar': Color(0xFF3B82F6),
    'perfectionist': Color(0xFFF59E0B),
    'chapter_champ': Color(0xFFEC4899),
    'graduation': Color(0xFF8B5CF6),
  };

  factory ProfileData.fromDashboard(Map<String, dynamic> res) {
    final xp = _int(res['xp_points']) ?? 0;
    final completion = _int(res['completion_percentage']) ?? 0;
    final acc = res['accuracy_percentage'] ?? res['average_score'] ?? 0;
    final accuracy = acc is num ? acc.round() : 0;
    final streak = _int(res['streak_days']) ?? 0;
    final questions = _int(res['questions_answered']) ?? 0;
    final correct = _int(res['correct_answers']) ?? 0;
    final wrong = _int(res['wrong_answers']) ?? 0;
    final certDate = todayCertDate();

    final badges = asMapList(res['badges'])
        .where((b) => truthy(b['unlocked']))
        .map((b) => BadgeDetail(
              name: str(b['title']),
              description: firstStr([b['description'], 'Achievement unlocked for mastering course concepts!']),
              icon: firstStr([b['icon'], '⭐']),
              bg: _badgeColors[str(b['id'])] ?? const Color(0xFF64748B),
              xp: _int(b['xp']) ?? 100,
            ))
        .toList();

    var mastery = <SkillMastery>[];
    final skillRaw = asMapList(res['skill_mastery']);
    if (skillRaw.isNotEmpty) {
      mastery = skillRaw
          .map((s) => SkillMastery(
                courseId: str(s['course_id']),
                topic: firstStr([s['topic'], s['name']]),
                mastery: s['mastery'] is num ? s['mastery'] as num : 0,
                color: _hex(s['color'], const Color(0xFF3B82F6)),
              ))
          .toList();
    } else {
      final mods = asMapList(res['module_progressions']);
      mastery = [
        for (var i = 0; i < mods.length; i++)
          SkillMastery(
            courseId: str(mods[i]['course_id']),
            topic: str(mods[i]['name']),
            mastery: mods[i]['percentage'] is num ? mods[i]['percentage'] as num : 0,
            color: _hex(mods[i]['color'], _palette[i % _palette.length]),
          ),
      ];
    }

    var courses = <EnrolledCourse>[];
    final enrolled = asMapList(res['enrolled_courses']);
    final progressions = asMapList(res['course_progressions']);
    if (enrolled.isNotEmpty) {
      courses = [
        for (var idx = 0; idx < enrolled.length; idx++)
          () {
            final c = enrolled[idx];
            final skills = asMapList(c['skill_mastery']);
            return EnrolledCourse(
              id: str(c['id']).isEmpty ? '$idx' : str(c['id']),
              name: firstStr([c['course_name'], c['name'], 'Course ${idx + 1}']),
              completion: _int(c['completion_percentage']) ?? 0,
              accuracy: _int(c['accuracy_percentage']) ?? 0,
              questionsAnswered: _int(c['questions_answered']) ?? 0,
              correctAnswers: _int(c['correct_answers']) ?? 0,
              wrongAnswers: _int(c['wrong_answers']) ?? 0,
              streakDays: _int(c['streak_days']) ?? 0,
              xpPoints: _int(c['xp_points']) ?? 0,
              certDate: firstStr([c['cert_date'], certDate]),
              certId: firstStr([c['cert_id'], _randomCertId()]),
              skillMastery: [
                for (var i = 0; i < skills.length; i++)
                  SkillMastery(
                    courseId: str(c['id']),
                    topic: firstStr([skills[i]['topic'], skills[i]['name']]),
                    mastery: skills[i]['mastery'] is num ? skills[i]['mastery'] as num : 0,
                    color: _hex(skills[i]['color'], _palette[i % _palette.length]),
                  ),
              ],
            );
          }(),
      ];
    } else if (progressions.isNotEmpty) {
      courses = [
        for (var idx = 0; idx < progressions.length; idx++)
          () {
            final cp = progressions[idx];
            final id = str(cp['course_id']);
            return EnrolledCourse(
              id: id.isEmpty ? '$idx' : id,
              name: firstStr([cp['course_name'], 'Course ${idx + 1}']),
              completion: cp['percentage'] == null ? 0 : asDouble(cp['percentage']).round(),
              accuracy: _int(cp['accuracy_percentage']) ?? accuracy,
              questionsAnswered: _int(cp['questions_answered']) ?? questions,
              correctAnswers: _int(cp['correct_answers']) ?? correct,
              wrongAnswers: _int(cp['wrong_answers']) ?? wrong,
              streakDays: streak,
              xpPoints: xp,
              certDate: certDate,
              certId: _randomCertId(),
              skillMastery: mastery.where((m) => m.courseId == id).toList(),
            );
          }(),
      ];
    } else if (str(res['course_name']).isNotEmpty) {
      courses = [
        EnrolledCourse(
          id: 'course-1',
          name: str(res['course_name']),
          completion: completion,
          accuracy: accuracy,
          questionsAnswered: questions,
          correctAnswers: correct,
          wrongAnswers: wrong,
          streakDays: streak,
          xpPoints: xp,
          certDate: certDate,
          certId: _randomCertId(),
          skillMastery: mastery,
        ),
      ];
    }

    return ProfileData(
      xpPoints: xp,
      completion: completion,
      accuracy: accuracy,
      streakDays: streak,
      questionsAnswered: questions,
      correctAnswers: correct,
      wrongAnswers: wrong,
      badges: badges,
      skillMastery: mastery,
      courses: courses,
    );
  }
}

/// Parsed once per dashboard load, so the random certificate ids stay put.
final profileDataProvider = Provider.autoDispose<AsyncValue<ProfileData>>((ref) {
  return ref.watch(dashboardProvider).whenData(ProfileData.fromDashboard);
});
