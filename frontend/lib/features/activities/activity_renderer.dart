import 'package:material_ui/material_ui.dart';

import '../../core/utils/json.dart';
import 'activity_kit.dart';
import 'games/balloon_pop.dart';
import 'games/crossword.dart';
import 'games/fill_blanks.dart';
import 'games/flashcard.dart';
import 'games/letter_basket.dart';
import 'games/match.dart';
import 'games/mcq.dart';
import 'games/mind_map.dart';
import 'games/odd_one_out.dart';
import 'games/parts_of_speech.dart';
import 'games/role_play.dart';
import 'games/sequencing.dart';
import 'games/speaking.dart';
import 'games/word_arrange.dart';
import 'games/word_builder.dart';
import 'games/word_hunt.dart';
import 'games/writing.dart';
import 'yappu/eluthu_detective.dart';
import 'yappu/eluthu_flashcard.dart';
import 'yappu/yappu_alahidu_fill_table.dart';
import 'yappu/yappu_alahidu_fix_thalai.dart';
import 'yappu/yappu_alahidu_spot_error.dart';
import 'yappu/yappu_alahidu_true_false.dart';
import 'yappu/yappu_asai_detective.dart';
import 'yappu/yappu_asai_slice.dart';
import 'yappu/yappu_eetru_seer.dart';
import 'yappu/yappu_flashcard.dart';
import 'yappu/yappu_kural_puzzle.dart';
import 'yappu/yappu_seer_basket.dart';
import 'yappu/yappu_seer_build.dart';
import 'yappu/yappu_seer_match.dart';
import 'yappu/yappu_thalai.dart';

/// EditorJS JSON (`{"blocks": [...]}`) to HTML, as `convertEditorJsToHtml`.
String editorJsToHtml(String json) {
  if (json.isEmpty) return '';
  final t = json.trim();
  if (!(t.startsWith('{') && t.endsWith('}'))) return json;
  final data = tryDecode(json);
  if (data is! Map || data['blocks'] is! List) return json;
  return asMapList(data['blocks']).map((b) {
    final d = asMap(b['data']);
    switch (b['type']) {
      case 'paragraph':
        return '<p>${str(d['text'])}</p>';
      case 'header':
        return '<h${d['level']}>${str(d['text'])}</h${d['level']}>';
      case 'list':
        final items = asList(d['items']).map((i) => '<li>$i</li>').join();
        return d['style'] == 'ordered' ? '<ol>$items</ol>' : '<ul>$items</ul>';
      case 'table':
        final rows = asList(d['content']).map(asList).toList();
        final buf = StringBuffer('<table>');
        for (final (i, row) in rows.indexed) {
          final tag = i == 0 && truthy(d['withHeadings']) ? 'th' : 'td';
          buf.write('<tr>${row.map((c) => '<$tag>$c</$tag>').join()}</tr>');
        }
        return '$buf</table>';
    }
    return str(d['text']);
  }).join('\n');
}

const _aliases = <String, List<String>>{
  'mcq': ['multiple_choice', 'mcq', 'multiple-choice', 'multiplechoice'],
  'fill_blanks': ['fill_in_the_blanks', 'fill_blanks', 'fill-blanks', 'fillinblanks', 'blanks'],
  'flashcard': ['flashcard', 'flashcards'],
  'match': ['match_following', 'match', 'match-following', 'matchfollowing', 'cloud_match', 'cloud-match', 'cloudmatch'],
  'crossword': ['crossword', 'crossword_puzzle'],
  'word_arrange': ['word_arrange', 'word-arrange', 'wordarrange', 'sentence_unscramble', 'sentence-unscramble'],
  'speaking': ['speaking', 'voice-recorder', 'voice_recorder', 'pronunciation'],
  'role_play': ['role_play', 'role-play', 'dialogue', 'conversation'],
  'sequencing': ['sequencing', 'ordering', 'sequence'],
  'parts_of_speech': ['parts_of_speech', 'parts-of-speech', 'tagging', 'sentence_tagging'],
  'mind_map': ['mind_map', 'mind-map', 'concept_map'],
  'writing': ['writing', 'essay', 'paragraph_writing', 'story_writing'],
  'odd_one_out': ['odd_one_out', 'odd-one-out', 'oddoneout'],
  'word_hunt': ['word_hunt', 'word-hunt', 'wordhunt', 'letter_hunt', 'letter-hunt'],
  'letter_basket': ['letter_basket', 'letter-basket', 'letterbasket'],
  'balloon_pop': ['balloon_pop', 'balloon-pop', 'balloonpop'],
  'word_builder': ['word_builder', 'word-builder', 'wordbuilder'],
  'yappu_flashcard': ['yappu_flashcard', 'yappu-flashcard', 'yappuflashcard', 'flashcard_yappu'],
  'eluthu_flashcard': ['eluthu_flashcard', 'eluthu-flashcard', 'eluthuflashcard'],
  'yappu_seer': ['yappu_seer', 'yappu-seer', 'seer_game', 'seer-game'],
  'yappu_seer_p2n': ['yappu_seer_p2n'],
  'yappu_seer_n2p': ['yappu_seer_n2p'],
  'yappu_seer_build': ['yappu_seer_build'],
  'yappu_seer_basket': ['yappu_seer_basket'],
  'yappu_seer_speed': ['yappu_seer_speed'],
  'yappu_seer_match': ['yappu_seer_match'],
  'yappu_asai_slice': ['yappu_asai_slice', 'yappu-asai-slice'],
  'yappu_asai_detective': ['yappu_asai_detective', 'yappu-asai-detective'],
  'eluthu_detective': ['eluthu_detective', 'eluthu-detective'],
  'yappu_thalai': ['yappu_thalai', 'yappu-thalai', 'thalai_game', 'thalai-game'],
  'yappu_kural_puzzle': ['yappu_kural_puzzle', 'yappu-kural-puzzle', 'kural_puzzle', 'kural-puzzle'],
  'yappu_eetru_seer': ['yappu_eetru_seer', 'yappu-eetru-seer', 'eetru_seer', 'eetru-seer'],
  'alahidu_fill_table': ['alahidu_fill_table', 'alahidu-fill-table'],
  'alahidu_spot_error': ['alahidu_spot_error', 'alahidu-spot-error'],
  'alahidu_fix_thalai': ['alahidu_fix_thalai', 'alahidu-fix-thalai'],
  'alahidu_true_false': ['alahidu_true_false', 'alahidu-true-false'],
};

/// `normalizeInput` from `activity-renderer.ts`: maps the stored activity to
/// the shape each game reads.
Map<String, dynamic> normalizeActivity(Map<String, dynamic> raw) {
  final typeInput = firstStr([raw['type'], raw['question_type']], 'mcq');
  final lower = typeInput.toLowerCase();
  final type = _aliases.entries.where((e) => e.value.contains(lower)).firstOrNull?.key ?? 'mcq';
  final add = asMap(raw['additional_data']);
  Object? pick(String key, [String? alt]) {
    final v = raw[key];
    if (truthy(v)) return v;
    if (alt != null && truthy(raw[alt])) return raw[alt];
    return add[key];
  }

  String question() => editorJsToHtml(firstStr([raw['question'], raw['question_text']]));
  List<dynamic> list(String key) => asList(truthy(raw[key]) ? raw[key] : add[key]);

  final n = <String, dynamic>{
    'type': type,
    'explanation': editorJsToHtml(firstStr([raw['explanation'], add['explanation']])),
  };

  switch (type) {
    case 'mcq':
      n['question'] = question();
      n['audioUrl'] = firstStr([raw['media_url'], add['audioUrl']]);
      final opts = list('options');
      n['options'] = shuffled([
        for (final (i, o) in asMapList(opts).indexed)
          {
            'id': o['id'] ?? i,
            'text': str(o['option_text'] ?? o['text']),
            'isCorrect': truthy(o['is_correct'] ?? o['isCorrect'] ?? false),
          },
      ]);
    case 'fill_blanks':
      n['text'] = editorJsToHtml(firstStr([raw['text'], raw['question_text']]));
      n['audioUrl'] = firstStr([raw['media_url'], add['audioUrl']]);
      n['imageUrl'] = str(add['imageUrl']);
    case 'flashcard':
      n['front'] = editorJsToHtml(firstStr([raw['front'], add['front'], raw['question_text']]));
      n['back'] = editorJsToHtml(firstStr([raw['back'], add['back']]));
    case 'match':
      n['pairs'] = list('pairs');
      n['theme'] = raw['theme'] ?? add['theme'] ?? (lower.contains('cloud') ? 'cloud' : 'standard');
      final mode = raw['matchMode'] ?? add['matchMode'];
      n['allowDragDrop'] = truthy(raw['allowDragDrop'] ?? add['allowDragDrop'] ?? (mode != 'click_match'));
      n['allowClickMatch'] = truthy(raw['allowClickMatch'] ?? add['allowClickMatch'] ?? (mode != 'drag_drop'));
      n['enableAudio'] = truthy(raw['enableAudio'] ?? add['enableAudio'] ?? false);
    case 'crossword':
      n['gridSize'] = pick('gridSize') ?? 10;
      n['words'] = list('words');
    case 'word_arrange':
      n['text'] = editorJsToHtml(firstStr([raw['text'], add['text'], raw['question_text']]));
      n['question'] = question();
    case 'speaking':
      n['question'] = question();
      n['targetText'] = editorJsToHtml(firstStr([raw['text'], add['targetText']]));
      n['imageUrl'] = firstStr([raw['media_url'], add['imageUrl']]);
    case 'role_play':
      n['question'] = question();
      n['dialogue'] = list('dialogue');
    case 'sequencing':
      n['question'] = question();
      n['events'] = list('events');
    case 'parts_of_speech':
      n['question'] = question();
      n['text'] = editorJsToHtml(firstStr([raw['text'], raw['question_text']]));
      n['parts'] = list('parts');
    case 'mind_map':
      n['question'] = question();
      n['nodes'] = list('nodes');
    case 'writing':
      n['question'] = question();
      n['text'] = editorJsToHtml(firstStr([raw['text'], add['text']]));
      n['starterText'] = firstStr([raw['starterText'], add['starterText']]);
      n['modelAnswer'] = firstStr([raw['modelAnswer'], add['modelAnswer']]);
      n['minWords'] = pick('minWords') ?? 1;
      n['maxWords'] = pick('maxWords') ?? 1000;
    case 'odd_one_out':
      n['question'] = question();
      n['audioUrl'] = firstStr([raw['media_url'], add['audioUrl']]);
      n['options'] = [
        for (final (i, o) in asMapList(list('options')).indexed) {'id': o['id'] ?? i, 'text': str(o['text']), 'isCorrect': truthy(o['isCorrect'])},
      ];
    case 'word_hunt':
      n['question'] = question();
      n['gridSize'] = pick('gridSize') ?? 2;
      n['boxes'] = list('boxes');
    case 'letter_basket':
      n['question'] = question();
      n['items'] = list('items');
    case 'balloon_pop':
      n['question'] = question();
      n['level'] = pick('level') ?? 1;
      n['target'] = pick('target') ?? 'ner';
      n['timer'] = pick('timer') ?? 30;
      n['nerWords'] = list('nerWords');
      n['niraiWords'] = list('niraiWords');
    case 'word_builder':
      n['question'] = question();
      n['text'] = firstStr([raw['text'], raw['question_text']]);
    case 'yappu_flashcard' || 'eluthu_flashcard':
      n['question'] = question();
      n['text'] = firstStr([raw['text'], raw['question_text']]);
      n['syllableCount'] = pick('syllableCount') ?? 1;
    case 'yappu_asai_slice':
      n['question'] = question();
      n['words'] = list('words');
    case 'yappu_asai_detective' || 'eluthu_detective':
      n['question'] = question();
      n['challenges'] = list('challenges');
      n['words'] = list('words');
      for (final k in ['word', 'correctSplits', 'wrongOptions']) {
        if (pick(k) != null) n[k] = pick(k);
      }
      if (truthy(n['word'])) n['explanation'] = firstStr([n['explanation'], add['explanation']]);
    case 'alahidu_fill_table':
      n['question'] = question();
      n['rows'] = list('rows');
      n['options'] = list('options');
    case 'alahidu_spot_error':
      n['question'] = question();
      n['tableData'] = list('tableData');
      n['errorRowIndex'] = raw['errorRowIndex'] ?? add['errorRowIndex'] ?? 0;
    case 'alahidu_fix_thalai':
      n['question'] = question();
      n['firstWord'] = firstStr([raw['firstWord'], add['firstWord']]);
      n['lastWord'] = firstStr([raw['lastWord'], add['lastWord']]);
      n['options'] = list('options');
    case 'alahidu_true_false':
      n['question'] = question();
      n['statement'] = firstStr([raw['statement'], add['statement']]);
      n['isTrue'] = raw['isTrue'] ?? add['isTrue'] ?? true;
    case 'yappu_eetru_seer' || 'yappu_thalai' || 'yappu_kural_puzzle':
      n['question'] = question();
      n['questions'] = list('questions');
    default:
      if (type.startsWith('yappu_seer')) {
        n['question'] = question();
        n['level'] = pick('level') ?? 2;
      }
  }
  return n;
}

/// `app-activity-renderer`: normalizes the activity and shows its game.
class ActivityRenderer extends StatefulWidget {
  const ActivityRenderer({
    super.key,
    required this.activity,
    required this.onAnswered,
    this.showFeedback = true,
    this.selectedOptionId,
  });

  final Map<String, dynamic> activity;
  final OnAnswered onAnswered;

  /// Exams turn this off: multiple-choice answers are not marked and can be changed.
  final bool showFeedback;

  /// The multiple-choice option picked earlier, if any.
  final Object? selectedOptionId;

  /// Games that take the whole stage instead of sitting in the lesson card.
  static bool isFullScreen(Map<String, dynamic> activity) {
    final t = firstStr([activity['type'], activity['question_type']]).toLowerCase();
    return const {'balloon_pop', 'balloon-pop', 'balloonpop', 'yappu_seer_basket', 'yappu-seer-basket'}.contains(t);
  }

  @override
  State<ActivityRenderer> createState() => _ActivityRendererState();
}

class _ActivityRendererState extends State<ActivityRenderer> {
  late Map<String, dynamic> _data = normalizeActivity(widget.activity);

  @override
  void didUpdateWidget(ActivityRenderer old) {
    super.didUpdateWidget(old);
    if (!identical(old.activity, widget.activity)) _data = normalizeActivity(widget.activity);
  }

  void _emit(String type, Map<String, dynamic> event) => widget.onAnswered({'questionId': widget.activity['id'], 'type': type, ...event});

  @override
  Widget build(BuildContext context) {
    final type = str(_data['type']);
    final seerType = str(widget.activity['type'], 'yappu_seer');
    void on(Map<String, dynamic> e) => _emit(type, e);
    void onSeer(Map<String, dynamic> e) => _emit(seerType, e);

    final Widget game = switch (type) {
      'mcq' => McqActivity(
          activity: _data,
          onAnswered: on,
          showFeedback: widget.showFeedback,
          selectedOptionId: widget.selectedOptionId,
        ),
      'fill_blanks' => FillBlanksActivity(activity: _data, onAnswered: on),
      'flashcard' => FlashcardActivity(activity: _data, onAnswered: on),
      'match' => MatchActivity(activity: _data, onAnswered: on),
      'crossword' => CrosswordActivity(activity: _data, onAnswered: on),
      'word_arrange' => WordArrangeActivity(activity: _data, onAnswered: on),
      'speaking' => SpeakingActivity(activity: _data, onAnswered: on),
      'role_play' => RolePlayActivity(activity: _data, onAnswered: on),
      'sequencing' => SequencingActivity(activity: _data, onAnswered: on),
      'parts_of_speech' => PartsOfSpeechActivity(activity: _data, onAnswered: on),
      'mind_map' => MindMapActivity(activity: _data, onAnswered: on),
      'writing' => WritingActivity(activity: _data, onAnswered: on),
      'odd_one_out' => OddOneOutActivity(activity: _data, onAnswered: on),
      'word_hunt' => WordHuntActivity(activity: _data, onAnswered: on),
      'letter_basket' => LetterBasketActivity(activity: _data, onAnswered: on),
      'balloon_pop' => BalloonPopActivity(activity: _data, onAnswered: on),
      'word_builder' => WordBuilderActivity(activity: _data, onAnswered: on),
      'yappu_flashcard' => YappuFlashcardActivity(activity: _data, onAnswered: on),
      'yappu_seer_build' => YappuSeerBuildActivity(activity: _data, onAnswered: onSeer),
      'yappu_seer_match' => YappuSeerMatchActivity(activity: _data, onAnswered: onSeer),
      'yappu_asai_slice' => YappuAsaiSliceActivity(activity: _data, onAnswered: onSeer),
      'yappu_asai_detective' => YappuAsaiDetectiveActivity(activity: _data, onAnswered: onSeer),
      'yappu_seer_basket' => YappuSeerBasketActivity(activity: _data, onAnswered: onSeer),
      'eluthu_flashcard' => EluthuFlashcardActivity(activity: _data, onAnswered: on),
      'eluthu_detective' => EluthuDetectiveActivity(activity: _data, onAnswered: on),
      'yappu_thalai' => YappuThalaiActivity(activity: _data, onAnswered: onSeer),
      'yappu_kural_puzzle' => YappuKuralPuzzleActivity(activity: _data, onAnswered: onSeer),
      'yappu_eetru_seer' => YappuEetruSeerActivity(activity: _data, onAnswered: on),
      'alahidu_fill_table' => YappuAlahiduFillTableActivity(activity: _data, onAnswered: onSeer),
      'alahidu_spot_error' => YappuAlahiduSpotErrorActivity(activity: _data, onAnswered: onSeer),
      'alahidu_fix_thalai' => YappuAlahiduFixThalaiActivity(activity: _data, onAnswered: onSeer),
      'alahidu_true_false' => YappuAlahiduTrueFalseActivity(activity: _data, onAnswered: onSeer),
      _ => const SizedBox.shrink(),
    };

    final fills = type == 'balloon_pop' || type.startsWith('yappu_seer');
    return Padding(padding: EdgeInsets.symmetric(vertical: fills ? 0 : 20), child: game);
  }
}
