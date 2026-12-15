import 'package:azhagutamil/features/learning/data/learning_repository.dart';
import 'package:azhagutamil/features/lesson/lesson_builder.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('a game remembers which chapter and activity it came from', () {
    final chapter = ResolvedChapter(
      info: {
        'id': 7,
        'activities': [
          {'id': 12, 'type': 'mcq', 'title': 'Game', 'data_json': {'question': 'Q'}},
          {'id': 13, 'type': 'match', 'title': 'Other', 'data_json': {}},
        ],
      },
      contents: [],
      assessments: [],
    );

    final step = gameModeSequence([chapter], 'mcq').single;
    expect(step.chapterId, 7);
    expect(step.activityId, 'act_12');
    expect(step.retry().chapterId, 7);
    expect(step.activity['question'], 'Q');
  });
}
