import 'dart:async';
import 'dart:math';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/tamil/tamil_nlp.dart';
import '../../shared/ui/bs.dart';
import '../../shared/ui/page_header.dart';
import '../activities/activity_kit.dart' show FadeIn;
import '../learning/data/learning_repository.dart';

/// Port of the Ionic `practice-engine` component, as opened from the games hub
/// (`/practice-engine?module=..&moduleName=..`): pick explain or practice mode,
/// then split a word into asai, find its seer and the thalai between words.
class PracticeEngineScreen extends ConsumerStatefulWidget {
  const PracticeEngineScreen({super.key, required this.module, this.moduleName = ''});

  final String module;
  final String moduleName;

  @override
  ConsumerState<PracticeEngineScreen> createState() => _PracticeEngineScreenState();
}

enum _Step { selectMode, inputWord, splitWord, analyzeWord, autoExplain, identifySeer, identifyThalai, result }

class _CharInfo {
  const _CharInfo(this.char, this.type, this.mathirai);
  final String char;
  final String type;
  final double mathirai;
}

const _thalaiOptions = [
  'நேர் ஒன்றாசிரியத்தளை',
  'நிரை ஒன்றாசிரியத்தளை',
  'இயற்சீர் வெண்டளை',
  'வெண்சீர் வெண்டளை',
  'கலித்தளை',
  'ஒன்றிய வஞ்சித்தளை',
  'ஒன்றாத வஞ்சித்தளை',
];

const _lastWordOptions = ['நாள்', 'மலர்', 'காசு', 'பிறப்பு'];

const _greenGradient = LinearGradient(colors: [Color(0xFF10B981), Color(0xFF059669)]);

class _PracticeEngineScreenState extends ConsumerState<PracticeEngineScreen> {
  final _rand = Random();
  final _wordCtrl = TextEditingController();

  late final String _practiceType;
  _Step _step = _Step.selectMode;
  String _playMode = 'explain';
  String _selectedWord = '';
  SeiyulAnalysis? _analysis;
  List<_CharInfo> _charAnalysis = [];

  List<String> _wordPool = [];

  String? _feedback;
  bool _feedbackSuccess = true;
  Timer? _feedbackTimer;
  Timer? _stepTimer;
  bool _allCorrect = false;

  bool _checkedAsai = false;
  List<List<String>> _asaiGuesses = [];
  List<List<bool?>> _asaiResults = [];

  bool _checkedSeer = false;
  List<String> _seerGuesses = [];
  List<bool?> _seerResults = [];
  List<List<String>> _seerOptions = [];

  int _thalaiIndex = 0;
  final List<bool> _thalaiResults = [];

  @override
  void initState() {
    super.initState();
    _practiceType = _detectType(widget.module, widget.moduleName);
    _loadPracticeWords();
  }

  @override
  void dispose() {
    _feedbackTimer?.cancel();
    _stepTimer?.cancel();
    _wordCtrl.dispose();
    super.dispose();
  }

  static String _detectType(String mod, String modName) {
    if (mod.isEmpty || mod == 'all') return 'empty';
    var detected = mod;
    if (modName.isNotEmpty) {
      if (modName.contains('அறிமுகம்') || modName.contains('எழுத்து')) {
        detected = 'ezhuthu';
      } else if (modName.contains('அசை')) {
        detected = 'asai';
      } else if (modName.contains('சீர்')) {
        detected = 'seer';
      } else if (modName.contains('தளை')) {
        detected = 'thalai';
      } else if (modName.contains('அலகிடு')) {
        detected = 'alagidhal';
      }
    } else if (mod == '1' || mod == 'level_1' || mod == 'ezhuthu') {
      detected = 'ezhuthu';
    }
    return switch (detected) {
      'ezhuthu' => 'eluthu',
      'asai' => 'asai',
      'seer' => 'seer',
      'thalai' => 'thalai',
      'alagidhal' => 'alahidu',
      _ => 'empty',
    };
  }

  // ---------------------------------------------------------------- data

  Future<void> _loadPracticeWords() async {
    try {
      final words = await ref.read(learningRepositoryProvider).practiceWords();
      if (words.isNotEmpty) _wordPool = words;
    } catch (_) {
      // Ionic falls back silently when the API is unreachable.
    }
  }

  String _randomPoolWord() => _wordPool.isEmpty ? '' : _wordPool[_rand.nextInt(_wordPool.length)];

  Future<void> _fetchRandomWord() async {
    String word;
    try {
      word = await ref.read(learningRepositoryProvider).randomPracticeWord() ?? _randomPoolWord();
    } catch (_) {
      word = _randomPoolWord();
    }
    if (!mounted) return;
    setState(() {
      _wordCtrl.text = word;
      _selectedWord = word;
    });
  }

  // ---------------------------------------------------------------- flow

  String get _moduleTitle => switch (_practiceType) {
        'eluthu' => '1. எழுத்து இலக்கணம்',
        'asai' => '2. அசை இலக்கணம்',
        'seer' => '3. சீர் இலக்கணம்',
        'thalai' => '4. தளை இலக்கணம்',
        'alahidu' => '5. முழுமையான அலகிடுதல்',
        _ => 'இலக்கணப் பயிற்சி',
      };

  void _showFeedback(String message, bool success) {
    _feedbackTimer?.cancel();
    setState(() {
      _feedback = message;
      _feedbackSuccess = success;
    });
    _feedbackTimer = Timer(Duration(seconds: success ? 4 : 6), () {
      if (mounted) setState(() => _feedback = null);
    });
  }

  void _clearFeedback() {
    _feedbackTimer?.cancel();
    _feedback = null;
  }

  void _goBackToGames() {
    if (_step == _Step.selectMode || _step == _Step.autoExplain) {
      context.pop();
    } else {
      _goBackToInput();
    }
  }

  void _selectPlayMode(String mode) {
    setState(() {
      _playMode = mode;
      _clearFeedback();
      _wordCtrl.text = '';
      _selectedWord = '';
      _step = _Step.inputWord;
    });
    if (mode == 'practice') _fetchRandomWord();
  }

  void _goBackToInput() {
    _stepTimer?.cancel();
    setState(() {
      _wordCtrl.text = '';
      _selectedWord = '';
      _analysis = null;
      _checkedAsai = false;
      _checkedSeer = false;
      _seerGuesses = [];
      _seerResults = [];
      _seerOptions = [];
      _thalaiIndex = 0;
      _thalaiResults.clear();
      _clearFeedback();
      _step = _Step.selectMode;
    });
  }

  void _confirmSelectedWord() {
    final w = _wordCtrl.text.trim();
    if (w.isEmpty) {
      _showFeedback('தயவுசெய்து ஒரு வார்த்தையை உள்ளிடுக.', false);
      return;
    }
    setState(() {
      _selectedWord = w;
      _wordCtrl.text = w;
      _clearFeedback();
      _step = _Step.splitWord;
    });
  }

  void _submitUserWord() {
    final raw = _wordCtrl.text;
    if (raw.trim().isEmpty) {
      _showFeedback('தயவுசெய்து ஒரு வார்த்தையை உள்ளிடவும்.', false);
      return;
    }
    FocusScope.of(context).unfocus();

    if (_practiceType == 'eluthu') {
      _wordCtrl.text = raw.replaceAll('/', '').trim();
      _startEluthuAnalysis();
      return;
    }

    if (_playMode == 'explain') {
      final word = raw.replaceAll('/', '').trim();
      setState(() {
        _wordCtrl.text = word;
        _analysis = TamilNlp.analyzeSeiyulLine(word);
        _step = _Step.autoExplain;
      });
      return;
    }

    // Practice mode: the user typed the split directly.
    final attempt = raw.trim();
    final base = attempt.replaceAll('/', '').trim();
    final analysis = TamilNlp.analyzeSeiyulLine(base);
    if (analysis.wordAnalysis.isEmpty) return;
    _analysis = analysis;

    final correctRaw = analysis.wordAnalysis.map((w) => w.asaiText).join(' / ');
    String norm(String s) => s.replaceAll(RegExp(r'\s+'), '/').replaceAll(RegExp(r'/+'), '/');
    final normUser = norm(attempt);
    final normCorrect = norm(correctRaw);

    if (normUser == normCorrect) {
      setState(() {
        _clearFeedback();
        _checkedSeer = false;
        _seerGuesses = List.filled(analysis.wordAnalysis.length, '');
        _seerResults = List.filled(analysis.wordAnalysis.length, null);
        _seerOptions = analysis.wordAnalysis.map((w) => _generateSeerOptions(w.seerPattern, w.asaiGroups.length)).toList();
        if (_practiceType == 'seer') {
          _step = _Step.identifySeer;
        } else {
          _checkedAsai = false;
          _asaiGuesses = analysis.wordAnalysis.map((w) => List.filled(w.asaiGroups.length, '')).toList();
          _asaiResults = analysis.wordAnalysis.map((w) => List<bool?>.filled(w.asaiGroups.length, null)).toList();
          _step = _Step.analyzeWord;
        }
      });
    } else {
      final cleanCorrect = correctRaw.replaceAll(RegExp(r'/+'), '/');
      final rule = analysis.wordAnalysis
          .map((w) => w.asaiGroups.map((a) => '${a.text} (${_asaiExplanation(a.text)})').join(' / '))
          .join(' / ');
      _showFeedback('தவறான பிரிப்பு! சரியான விடை: $cleanCorrect. (விதி: $rule)', false);
    }
  }

  String _asaiExplanation(String asaiText) {
    final m = TamilNlp.splitTamilLetters(asaiText).map(TamilNlp.getMathirai).toList();
    bool every(bool Function(int m, int i) test) {
      for (var i = 0; i < m.length; i++) {
        if (!test(m[i], i)) return false;
      }
      return true;
    }

    if (m.isNotEmpty && m[0] == 1) {
      if (m.length == 1) return 'தனிக்குறில்';
      if (every((v, i) => i == 0 ? v == 1 : v == 0)) return 'தனிக்குறில் ஒற்று';
    }
    if (m.isNotEmpty && m[0] == 2) {
      if (m.length == 1) return 'தனிநெடில்';
      if (every((v, i) => i == 0 ? v == 2 : v == 0)) return 'தனிநெடில் ஒற்று';
    }
    if (m.length >= 2 && m[0] == 1 && m[1] == 1) {
      if (m.length == 2) return 'இருகுறில்';
      if (every((v, i) => i < 2 ? v == 1 : v == 0)) return 'இருகுறில் ஒற்று';
    }
    if (m.length >= 2 && m[0] == 1 && m[1] == 2) {
      if (m.length == 2) return 'குறில் நெடில்';
      if (every((v, i) => i == 0 ? v == 1 : (i == 1 ? v == 2 : v == 0))) return 'குறில் நெடில் ஒற்று';
    }
    return 'விளக்கம் இல்லை';
  }

  String _seerExplanation(WordAnalysis w) =>
      '${w.asaiGroups.map((a) => a.type.replaceAll('அசை', '')).join(' + ')} = ${w.seerPattern}';

  List<String> _generateSeerOptions(String correct, int asaiCount) {
    var options = <String>[];
    if (asaiCount == 1) {
      options = [..._lastWordOptions];
    } else if (asaiCount == 2) {
      options = ['தேமா', 'புளிமா', 'கருவிளம்', 'கூவிளம்'];
    } else if (asaiCount == 3) {
      options = correct.contains('கனி')
          ? ['தேமாங்கனி', 'புளிமாங்கனி', 'கருவிளங்கனி', 'கூவிளங்கனி']
          : ['தேமாங்காய்', 'புளிமாங்காய்', 'கருவிளங்காய்', 'கூவிளங்காய்'];
    } else if (asaiCount == 4) {
      final suffix = correct.contains('தண்பூ')
          ? 'ந்தண்பூ'
          : correct.contains('தண்ணிழல்')
              ? 'ந்தண்ணிழல்'
              : correct.contains('நறும்பூ')
                  ? 'நறும்பூ'
                  : 'நறுநிழல்';
      options = const ['தேமா', 'புளிமா', 'கருவிள', 'கூவிள'].map((s) => '$s$suffix').toList();
    }
    if (options.isEmpty) options = [correct];
    options.shuffle(_rand);
    return options;
  }

  void _checkAllAsais() {
    final a = _analysis;
    if (a == null) return;
    var allValid = true;
    var anyEmpty = false;
    for (var w = 0; w < a.wordAnalysis.length; w++) {
      final groups = a.wordAnalysis[w].asaiGroups;
      for (var i = 0; i < groups.length; i++) {
        final guess = _asaiGuesses[w][i];
        if (guess.isEmpty) {
          anyEmpty = true;
          _asaiResults[w][i] = null;
        } else {
          final ok = groups[i].type.contains(guess);
          _asaiResults[w][i] = ok;
          if (!ok) allValid = false;
        }
      }
    }
    if (anyEmpty) {
      _showFeedback('தயவுசெய்து அனைத்து அசைகளுக்கும் விடையளிக்கவும்!', false);
      return;
    }
    setState(() {
      _checkedAsai = true;
      _allCorrect = allValid;
    });

    if (!allValid) {
      _showFeedback('சில தவறுகள் உள்ளன. மீண்டும் முயற்சிக்கவும்!', false);
      return;
    }
    if (_practiceType == 'alahidu' || _practiceType == 'seer' || _practiceType == 'thalai') {
      _showFeedback(
        _practiceType == 'seer'
            ? 'அசை சரி! இப்போது இது என்ன சீர் என்று கண்டுபிடி.'
            : 'அசை சரியாக பிரிக்கப்பட்டுள்ளது! அடுத்து சீர் கண்டுபிடிப்போம்.',
        true,
      );
      _stepTimer = Timer(const Duration(milliseconds: 1000), () {
        if (!mounted) return;
        setState(() {
          _clearFeedback();
          _seerOptions = a.wordAnalysis.map((w) => _generateSeerOptions(w.seerPattern, w.asaiGroups.length)).toList();
          _step = _Step.identifySeer;
        });
      });
    } else {
      _showFeedback('வாழ்த்துகள்! நீங்கள் மிகச் சரியாகச் செய்துவிட்டீர்கள்! 🌟', true);
      _stepTimer = Timer(const Duration(milliseconds: 1200), () {
        if (mounted) setState(() => _step = _Step.result);
      });
    }
  }

  void _checkAllSeers() {
    final a = _analysis;
    if (a == null) return;
    var allValid = true;
    var anyEmpty = false;
    for (var w = 0; w < a.wordAnalysis.length; w++) {
      final guess = _seerGuesses[w];
      if (guess.isEmpty) {
        anyEmpty = true;
        _seerResults[w] = null;
      } else {
        final ok = guess == a.wordAnalysis[w].seerPattern;
        _seerResults[w] = ok;
        if (!ok) allValid = false;
      }
    }
    if (anyEmpty) {
      _showFeedback('தயவுசெய்து அனைத்து வார்த்தைகளுக்கும் சீர் கண்டுபிடிக்கவும்!', false);
      return;
    }
    setState(() {
      _checkedSeer = true;
      _allCorrect = allValid;
    });
    if (!allValid) {
      _showFeedback('சில தவறுகள் உள்ளன. மீண்டும் முயற்சிக்கவும்!', false);
      return;
    }
    if (a.thalaiAnalysis.isNotEmpty && (_practiceType == 'alahidu' || _practiceType == 'thalai')) {
      _showFeedback('அற்புதம்! சீர்கள் சரியாக உள்ளன. அடுத்து தளை கண்டுபிடிப்போம்.', true);
      _stepTimer = Timer(const Duration(milliseconds: 1000), () {
        if (!mounted) return;
        setState(() {
          _thalaiIndex = 0;
          _thalaiResults.clear();
          _step = _Step.identifyThalai;
        });
      });
    } else {
      _showFeedback('வாழ்த்துகள்! நீங்கள் மிகச் சரியாகச் செய்துவிட்டீர்கள்! 🌟', true);
      _stepTimer = Timer(const Duration(milliseconds: 1200), () {
        if (mounted) setState(() => _step = _Step.result);
      });
    }
  }

  void _selectThalai(String guess) {
    final a = _analysis;
    if (a == null || _thalaiIndex >= a.thalaiAnalysis.length) return;
    final t = a.thalaiAnalysis[_thalaiIndex];
    final ok = t.thalaiType == guess;
    _thalaiResults.add(ok);
    if (ok) {
      _showFeedback('சரியான தளை!', true);
    } else {
      _showFeedback(
        'தவறான விடை! சரியான தளை: ${t.thalaiType}. (விதி: ${t.firstSeerType} முன் ${t.secondWordFirstAsai} வந்தால் ${t.thalaiType} வரும்.)',
        false,
      );
    }
    setState(() => _thalaiIndex++);

    if (_thalaiIndex >= a.thalaiAnalysis.length) {
      final all = _thalaiResults.every((r) => r);
      setState(() => _allCorrect = all);
      if (all) {
        _showFeedback('வாழ்த்துகள்! நீங்கள் மிகச் சரியாகச் செய்துவிட்டீர்கள்! 🌟', true);
        _stepTimer = Timer(const Duration(milliseconds: 1200), () {
          if (mounted) setState(() => _step = _Step.result);
        });
      } else {
        _showFeedback('சில தவறுகள் உள்ளன. மீண்டும் தளைகளை முயற்சிக்கவும்.', false);
      }
    }
  }

  void _startEluthuAnalysis() {
    final word = _wordCtrl.text;
    final letters = TamilNlp.splitTamilLetters(word.replaceAll(RegExp(r'\s+'), ''));
    setState(() {
      _allCorrect = true;
      _analysis = TamilNlp.analyzeSeiyulLine(word);
      _charAnalysis = letters.map((l) {
        final m = TamilNlp.getMathirai(l);
        if (l == 'ஃ') return _CharInfo(l, 'ஆய்தம்', 0.5);
        if (m == 1) return _CharInfo(l, 'குறில்', 1);
        if (m == 2) return _CharInfo(l, 'நெடில்', 2);
        return _CharInfo(l, 'மெய்', 0.5);
      }).toList();
      _step = _Step.analyzeWord;
    });
  }

  // ---------------------------------------------------------------- UI

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: _step == _Step.selectMode || _step == _Step.autoExplain,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _goBackToInput();
      },
      child: Scaffold(
        backgroundColor: Bs.slate100,
        body: Column(
          children: [
            PageHeader(
              theme: HeaderTheme.orange,
              title: _moduleTitle,
              onBack: _goBackToGames,
              backColor: const Color(0xFFEA580C),
            ),
            Expanded(
              child: SingleChildScrollView(
                padding: EdgeInsets.fromLTRB(16, 16, 16, 24 + MediaQuery.paddingOf(context).bottom),
                child: Center(
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 650),
                    child: FadeIn(
                      key: ValueKey(_step),
                      duration: const Duration(milliseconds: 400),
                      offset: 20,
                      child: _buildStep(),
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildStep() {
    final a = _analysis;
    return switch (_step) {
      _Step.selectMode => _selectMode(),
      _Step.inputWord => _inputWord(),
      _Step.splitWord => _splitWord(),
      _Step.analyzeWord when a != null => _practiceType == 'eluthu' ? _eluthuTable() : _identifyAsai(a),
      _Step.identifySeer when a != null => _identifySeer(a),
      _Step.identifyThalai when a != null && a.thalaiAnalysis.isNotEmpty => _identifyThalai(a),
      _Step.autoExplain when a != null => _autoExplain(a),
      _Step.result when a != null => _result(a),
      _ => const SizedBox.shrink(),
    };
  }

  // ---- shared bits

  Widget _title(String text, {double size = 28, String? subtitle}) => Padding(
        padding: const EdgeInsets.only(bottom: 20),
        child: Column(
          children: [
            Text(text, textAlign: TextAlign.center, style: TextStyle(fontSize: size, fontWeight: FontWeight.w700, color: Bs.dark, height: 1.25)),
            if (subtitle != null) ...[
              const SizedBox(height: 6),
              Text(subtitle, textAlign: TextAlign.center, style: const TextStyle(fontSize: 17, color: Bs.secondary, height: 1.4)),
            ],
          ],
        ),
      );

  Widget _pillButton({
    required String label,
    required IconData icon,
    required VoidCallback onTap,
    Gradient? gradient,
    Color? color,
    Color textColor = Colors.white,
    Color? iconColor,
    BoxBorder? border,
    double fontSize = 17.6,
    EdgeInsets padding = const EdgeInsets.symmetric(horizontal: 32, vertical: 14),
  }) {
    return Material(
      color: Colors.transparent,
      child: InkWell(
        borderRadius: BorderRadius.circular(50),
        onTap: onTap,
        child: Ink(
          padding: padding,
          decoration: BoxDecoration(
            gradient: gradient,
            color: color,
            border: border,
            borderRadius: BorderRadius.circular(50),
            boxShadow: shadowMd,
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(icon, size: 20, color: iconColor ?? textColor),
              const SizedBox(width: 8),
              Flexible(child: Text(label, style: TextStyle(color: textColor, fontWeight: FontWeight.w700, fontSize: fontSize))),
            ],
          ),
        ),
      ),
    );
  }

  Widget _feedbackPill() {
    final msg = _feedback;
    if (msg == null) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.only(top: 12, bottom: 8),
      child: FadeIn(
        key: ValueKey(msg),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 22, vertical: 10),
          decoration: BoxDecoration(
            color: _feedbackSuccess ? Bs.success : Bs.danger,
            borderRadius: BorderRadius.circular(30),
            boxShadow: shadowSm,
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(_feedbackSuccess ? Icons.check_circle : Icons.error, color: Colors.white, size: 18),
              const SizedBox(width: 8),
              Flexible(child: Text(msg, style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w700))),
            ],
          ),
        ),
      ),
    );
  }

  Widget _wordField({required Color border, required String hint, VoidCallback? onEnter}) {
    return TextField(
      controller: _wordCtrl,
      minLines: 3,
      maxLines: 3,
      textAlign: TextAlign.center,
      textInputAction: onEnter != null ? TextInputAction.done : TextInputAction.newline,
      onSubmitted: onEnter == null ? null : (_) => onEnter(),
      style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w700, color: Bs.dark),
      decoration: InputDecoration(
        hintText: hint,
        hintStyle: const TextStyle(color: Color(0xFFADB5BD), fontWeight: FontWeight.w400),
        filled: true,
        fillColor: Colors.white,
        contentPadding: const EdgeInsets.all(16),
        enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(16), borderSide: BorderSide(color: border, width: 3)),
        focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(16), borderSide: BorderSide(color: border, width: 3)),
      ),
    );
  }

  Widget _card({required Widget child, Color borderColor = Bs.slate300, EdgeInsets padding = const EdgeInsets.all(10)}) => Container(
        width: double.infinity,
        padding: padding,
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: borderColor, width: 2),
          boxShadow: shadowSm,
        ),
        child: child,
      );

  Widget _wrongBox(String answer, String rule, {double ruleSize = 12}) => Container(
        margin: const EdgeInsets.only(top: 8),
        padding: const EdgeInsets.all(8),
        decoration: BoxDecoration(color: const Color(0xFFFEE2E2), borderRadius: BorderRadius.circular(8)),
        child: Column(
          children: [
            const Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(Icons.cancel, color: Bs.danger, size: 14),
                SizedBox(width: 4),
                Text('தவறான விடை', style: TextStyle(color: Bs.danger, fontWeight: FontWeight.w700, fontSize: 13.6)),
              ],
            ),
            const SizedBox(height: 4),
            Text('சரியான விடை: $answer', textAlign: TextAlign.center, style: const TextStyle(color: Bs.success, fontWeight: FontWeight.w700, fontSize: 16)),
            const SizedBox(height: 4),
            Text('விதி: $rule', textAlign: TextAlign.center, style: TextStyle(color: Bs.dark, fontSize: ruleSize)),
          ],
        ),
      );

  Widget _asaiBadge(AsaiGroup asai, {double fontSize = 12}) {
    final ner = asai.type.contains('நேர்');
    final c = ner ? Bs.primary : Bs.success;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: c.withValues(alpha: 0.1),
        border: Border.all(color: c),
        borderRadius: BorderRadius.circular(30),
      ),
      child: Text(asai.type.replaceAll('அசை', ''), style: TextStyle(color: c, fontWeight: FontWeight.w700, fontSize: fontSize)),
    );
  }

  Widget _retryButton(VoidCallback onTap) => _pillButton(
        label: 'மீண்டும் முயற்சி செய்',
        icon: Icons.replay,
        color: Bs.warning,
        textColor: Bs.dark,
        fontSize: 19,
        onTap: onTap,
      );

  Widget _checkButton(VoidCallback onTap) => _pillButton(
        label: 'சரிபார்',
        icon: Icons.done_all,
        gradient: _greenGradient,
        fontSize: 20,
        padding: const EdgeInsets.symmetric(horizontal: 40, vertical: 16),
        onTap: onTap,
      );

  Widget _playAgain() => _pillButton(
        label: 'மீண்டும் விளையாடு',
        icon: Icons.refresh,
        color: Bs.primary,
        padding: const EdgeInsets.symmetric(horizontal: 26, vertical: 12),
        onTap: _goBackToInput,
      );

  // ---- steps

  Widget _selectMode() {
    if (_practiceType == 'empty') {
      return Container(
        margin: const EdgeInsets.only(top: 24),
        padding: const EdgeInsets.symmetric(vertical: 48, horizontal: 24),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: Bs.border),
          boxShadow: shadowSm,
        ),
        child: Column(
          children: [
            Icon(Icons.inventory_2_outlined, size: 64, color: Bs.secondary.withValues(alpha: 0.5)),
            const SizedBox(height: 16),
            const Text('பயிற்சிகள் இல்லை', style: TextStyle(fontSize: 22, fontWeight: FontWeight.w700, color: Bs.secondary)),
            const SizedBox(height: 8),
            const Text('இப்பகுதிக்கு பயிற்சிகள் எதுவும் இன்னும் சேர்க்கப்படவில்லை.',
                textAlign: TextAlign.center, style: TextStyle(color: Bs.muted)),
            const SizedBox(height: 24),
            OutlinedButton.icon(
              onPressed: () => context.pop(),
              icon: const Icon(Icons.arrow_back),
              label: const Text('திரும்பிச் செல்க', style: TextStyle(fontWeight: FontWeight.w700)),
              style: OutlinedButton.styleFrom(foregroundColor: Bs.secondary, shape: const StadiumBorder()),
            ),
          ],
        ),
      );
    }

    Widget option({
      required String title,
      required String subtitle,
      required IconData icon,
      required Color border,
      required Color bg,
      required Color text,
      required Color accent,
      required VoidCallback onTap,
    }) {
      return Material(
        color: Colors.transparent,
        child: InkWell(
          borderRadius: BorderRadius.circular(16),
          onTap: onTap,
          child: Ink(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: bg,
              border: Border.all(color: border, width: 2),
              borderRadius: BorderRadius.circular(16),
              boxShadow: shadowSm,
            ),
            child: Row(
              children: [
                Container(
                  width: 44,
                  height: 44,
                  decoration: BoxDecoration(color: accent, shape: BoxShape.circle, boxShadow: shadowSm),
                  child: Icon(icon, color: Colors.white, size: 24),
                ),
                const SizedBox(width: 16),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(title, style: TextStyle(fontWeight: FontWeight.w700, fontSize: 20, color: text)),
                      Text(subtitle, style: TextStyle(fontSize: 16, color: text.withValues(alpha: 0.75))),
                    ],
                  ),
                ),
                Icon(Icons.chevron_right, color: accent, size: 28),
              ],
            ),
          ),
        ),
      );
    }

    return Padding(
      padding: const EdgeInsets.only(top: 12),
      child: Column(
        children: [
          _title('எப்படிப் பயில விரும்புகிறீர்கள்?', size: 30),
          option(
            title: '1. விளக்க முறை',
            subtitle: '(நான் சொல்லித்தர வேண்டுமா?)',
            icon: Icons.menu_book,
            border: const Color(0xFF3B82F6),
            bg: const Color(0xFFEFF6FF),
            text: const Color(0xFF1E3A8A),
            accent: Bs.primary,
            onTap: () => _selectPlayMode('explain'),
          ),
          if (_practiceType != 'eluthu') ...[
            const SizedBox(height: 16),
            option(
              title: '2. பயிற்சி முறை',
              subtitle: '(நீங்களே முயற்சி செய்கிறீர்களா?)',
              icon: Icons.sports_esports,
              border: const Color(0xFF10B981),
              bg: const Color(0xFFECFDF5),
              text: const Color(0xFF064E3B),
              accent: Bs.success,
              onTap: () => _selectPlayMode('practice'),
            ),
          ],
        ],
      ),
    );
  }

  Widget _inputWord() {
    final explain = _playMode == 'explain' || _practiceType == 'eluthu';
    return Column(
      children: [
        _title(
          explain ? 'உங்களுக்குப் பிடித்த வார்த்தையை உள்ளிடுக' : 'பயிற்சி செய்ய ஒரு வார்த்தையைத் தேர்ந்தெடுக்கவும்',
          subtitle: explain
              ? 'கீழே உள்ள பெட்டியில் வார்த்தையை தட்டச்சு செய்து பகுப்பாய்வு பட்டனை அழுத்தவும்.'
              : 'கீழே உள்ள வார்த்தையைப் பயன்படுத்தலாம் அல்லது வேறு வார்த்தை வேண்டுமானால் 🔄 பட்டனை அழுத்தவும்.',
        ),
        _wordField(border: const Color(0xFFA78BFA), hint: 'வார்த்தையை உள்ளிடுக எ.கா. அகரம்'),
        const SizedBox(height: 16),
        if (explain)
          _pillButton(
            label: 'பகுப்பாய்வு செய்',
            icon: Icons.content_cut,
            iconColor: Bs.warning,
            gradient: const LinearGradient(colors: [Color(0xFF60A5FA), Color(0xFF2563EB)]),
            border: const Border(
              top: BorderSide(color: Color(0xFF3B82F6), width: 3),
              left: BorderSide(color: Color(0xFF3B82F6), width: 3),
              right: BorderSide(color: Color(0xFF3B82F6), width: 3),
              bottom: BorderSide(color: Color(0xFF3B82F6), width: 6),
            ),
            fontSize: 19,
            onTap: _submitUserWord,
          )
        else
          Wrap(
            alignment: WrapAlignment.center,
            spacing: 12,
            runSpacing: 12,
            children: [
              _pillButton(
                label: 'வேறு வார்த்தை (Refresh)',
                icon: Icons.refresh,
                color: Colors.white,
                textColor: Bs.primary,
                border: Border.all(color: Bs.primary),
                padding: const EdgeInsets.symmetric(horizontal: 22, vertical: 10),
                fontSize: 16.8,
                onTap: () {
                  _clearFeedback();
                  _fetchRandomWord();
                },
              ),
              _pillButton(
                label: 'சரி (OK)',
                icon: Icons.check_circle,
                gradient: _greenGradient,
                padding: const EdgeInsets.symmetric(horizontal: 32, vertical: 10),
                onTap: _confirmSelectedWord,
              ),
            ],
          ),
        _feedbackPill(),
      ],
    );
  }

  Widget _splitWord() {
    final msg = _feedback;
    return Column(
      children: [
        _title('வார்த்தையை அசைகளாகப் பிரிக்கவும்!',
            size: 26, subtitle: 'கீழே உள்ள வார்த்தையில் / குறியீட்டைச் சேர்த்து சரியாகப் பிரிக்கவும். (உதாரணம்: அகழ்/வா/ரைத்)'),
        Container(
          width: double.infinity,
          margin: const EdgeInsets.only(bottom: 16),
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: const Color(0xFFEFF6FF),
            borderRadius: BorderRadius.circular(16),
            border: const Border(left: BorderSide(color: Color(0xFF3B82F6), width: 5)),
          ),
          child: Column(
            children: [
              const Text('தேர்ந்தெடுக்கப்பட்ட வார்த்தை:', style: TextStyle(color: Bs.muted, fontWeight: FontWeight.w700, fontSize: 13)),
              const SizedBox(height: 4),
              Text(_selectedWord,
                  textAlign: TextAlign.center,
                  style: const TextStyle(fontSize: 25, fontWeight: FontWeight.w800, color: Bs.primary, letterSpacing: 1)),
            ],
          ),
        ),
        _wordField(border: const Color(0xFF3B82F6), hint: 'எ.கா: அகழ்/வா/ரைத்', onEnter: _submitUserWord),
        const SizedBox(height: 16),
        Wrap(
          alignment: WrapAlignment.center,
          spacing: 12,
          runSpacing: 12,
          children: [
            _pillButton(
              label: 'வேறு வார்த்தை பெற',
              icon: Icons.arrow_back,
              color: Colors.white,
              textColor: Bs.secondary,
              border: Border.all(color: Bs.secondary),
              padding: const EdgeInsets.symmetric(horizontal: 22, vertical: 10),
              fontSize: 16,
              onTap: () => setState(() => _step = _Step.inputWord),
            ),
            _pillButton(
              label: 'சரிபார் (Check)',
              icon: Icons.done_all,
              gradient: const LinearGradient(colors: [Color(0xFF3B82F6), Color(0xFF1D4ED8)]),
              padding: const EdgeInsets.symmetric(horizontal: 32, vertical: 10),
              onTap: _submitUserWord,
            ),
          ],
        ),
        if (msg != null)
          Padding(
            padding: const EdgeInsets.only(top: 16),
            child: FadeIn(
              key: ValueKey(msg),
              child: Container(
                width: double.infinity,
                padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
                decoration: BoxDecoration(
                  color: _feedbackSuccess ? Bs.success : Bs.danger,
                  borderRadius: BorderRadius.circular(16),
                  boxShadow: shadowSm,
                ),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Icon(_feedbackSuccess ? Icons.check_circle : Icons.error, color: Colors.white, size: 22),
                    const SizedBox(width: 8),
                    Expanded(child: _splitFeedbackBody(msg)),
                  ],
                ),
              ),
            ),
          ),
      ],
    );
  }

  Widget _splitFeedbackBody(String msg) {
    const white = TextStyle(color: Colors.white, fontSize: 16.8, height: 1.5);
    if (_feedbackSuccess) return Text(msg, style: white.copyWith(fontWeight: FontWeight.w700));
    final parts = msg.split('. (விதி: ');
    final answer = parts.first.replaceFirst('தவறான பிரிப்பு! சரியான விடை: ', '');
    final rule = parts.length > 1 ? parts[1].replaceFirst(')', '') : null;
    if (rule == null) return Text(msg, style: white);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text('தவறான பிரிப்பு!', style: white.copyWith(fontWeight: FontWeight.w700)),
        const SizedBox(height: 4),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
          margin: const EdgeInsets.only(bottom: 8),
          decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(10), boxShadow: shadowSm),
          child: Text(answer, style: const TextStyle(color: Bs.danger, fontWeight: FontWeight.w700, fontSize: 16.8)),
        ),
        Text('விதி: $rule', style: white.copyWith(fontSize: 14, fontWeight: FontWeight.w700, color: Colors.white.withValues(alpha: 0.9))),
      ],
    );
  }

  Widget _eluthuTable() {
    const head = TextStyle(fontWeight: FontWeight.w700, fontSize: 16, color: Bs.dark);
    return Column(
      children: [
        _title('எழுத்து விளக்கம்', size: 28),
        Container(
          padding: const EdgeInsets.all(8),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: Bs.border),
            boxShadow: shadowSm,
          ),
          child: Table(
            defaultVerticalAlignment: TableCellVerticalAlignment.middle,
            children: [
              const TableRow(
                decoration: BoxDecoration(color: Bs.light),
                children: [
                  Padding(padding: EdgeInsets.all(8), child: Text('எழுத்து', textAlign: TextAlign.center, style: head)),
                  Padding(padding: EdgeInsets.all(8), child: Text('வகை', textAlign: TextAlign.center, style: head)),
                  Padding(padding: EdgeInsets.all(8), child: Text('மாத்திரை', textAlign: TextAlign.center, style: head)),
                ],
              ),
              for (final c in _charAnalysis)
                TableRow(
                  decoration: const BoxDecoration(border: Border(bottom: BorderSide(color: Bs.border))),
                  children: [
                    Padding(
                      padding: const EdgeInsets.all(8),
                      child: Text(c.char, textAlign: TextAlign.center, style: const TextStyle(fontWeight: FontWeight.w700, color: Bs.primary, fontSize: 26)),
                    ),
                    Text(c.type, textAlign: TextAlign.center, style: const TextStyle(color: Bs.secondary, fontSize: 17)),
                    Center(
                      child: Container(
                        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
                        decoration: BoxDecoration(color: Bs.warning, borderRadius: BorderRadius.circular(30)),
                        child: Text(c.mathirai == 0.5 ? '(1/2) மாத்திரை' : '${c.mathirai.toInt()} மாத்திரை',
                            textAlign: TextAlign.center, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 14, color: Bs.dark)),
                      ),
                    ),
                  ],
                ),
            ],
          ),
        ),
        const SizedBox(height: 40),
        _playAgain(),
      ],
    );
  }

  /// Word cards one per row on phones, two per row on wider screens
  /// (Bootstrap `col-12 col-sm-6`).
  Widget _wordGrid(int count, Widget Function(int index) builder) {
    return LayoutBuilder(builder: (context, c) {
      final perRow = c.maxWidth >= 540 ? 2 : 1;
      final w = (c.maxWidth - 12 * (perRow - 1)) / perRow;
      return Wrap(
        alignment: WrapAlignment.center,
        spacing: 12,
        runSpacing: 12,
        children: [for (var i = 0; i < count; i++) SizedBox(width: w, child: builder(i))],
      );
    });
  }

  Widget _toggleGroup(List<String> options, String selected, bool disabled, ValueChanged<String> onSelect, {double fontSize = 14.4}) {
    return Container(
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(borderRadius: BorderRadius.circular(8), boxShadow: shadowSm),
      child: Wrap(
        children: [
          for (final opt in options)
            Material(
              color: selected == opt ? Bs.primary : Colors.white,
              child: InkWell(
                onTap: disabled ? null : () => onSelect(opt),
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                  child: Text(opt,
                      style: TextStyle(
                        fontWeight: FontWeight.w700,
                        fontSize: fontSize,
                        color: (selected == opt ? Colors.white : Bs.primary).withValues(alpha: disabled ? 0.65 : 1),
                      )),
                ),
              ),
            ),
        ],
      ),
    );
  }

  Widget _identifyAsai(SeiyulAnalysis a) {
    final words = a.wordAnalysis;
    return Column(
      children: [
        _title('அசையைக் கண்டுபிடிப்போம்!', subtitle: 'ஒவ்வொரு பகுதிக்கும் கீழே உள்ள நேர் அல்லது நிரை பொத்தானை அழுத்தவும்.'),
        _wordGrid(words.length, (w) {
          final word = words[w];
          return _card(
            child: Column(
              children: [
                Text(word.word, textAlign: TextAlign.center, style: const TextStyle(fontWeight: FontWeight.w700, color: Bs.primary, fontSize: 21)),
                const SizedBox(height: 8),
                Wrap(
                  alignment: WrapAlignment.center,
                  spacing: 4,
                  runSpacing: 4,
                  children: [
                    for (var i = 0; i < word.asaiGroups.length; i++) _asaiCell(a, w, i),
                  ],
                ),
              ],
            ),
          );
        }),
        _feedbackPill(),
        const SizedBox(height: 8),
        if (!_checkedAsai) _checkButton(_checkAllAsais),
        if (_checkedAsai && !_allCorrect)
          _retryButton(() => setState(() {
                _checkedAsai = false;
                _clearFeedback();
                _allCorrect = false;
              })),
      ],
    );
  }

  Widget _asaiCell(SeiyulAnalysis a, int w, int i) {
    final asai = a.wordAnalysis[w].asaiGroups[i];
    final result = _asaiResults[w][i];
    final lastKuralWord = a.wordAnalysis.length == 7 && w == 6;
    final options = lastKuralWord ? _lastWordOptions : const ['நேர்', 'நிரை'];
    Color? bg;
    Border? border;
    if (_checkedAsai) {
      final c = result == true ? Bs.success : Bs.danger;
      bg = c.withValues(alpha: 0.1);
      border = Border.all(color: c);
    } else {
      bg = Bs.light;
    }
    return Container(
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(color: bg, border: border, borderRadius: BorderRadius.circular(8)),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(asai.text, style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w700, color: Bs.dark)),
          const SizedBox(height: 4),
          _toggleGroup(
            options,
            _asaiGuesses[w][i],
            _checkedAsai && result == true,
            (g) => setState(() => _asaiGuesses[w][i] = g),
            fontSize: lastKuralWord ? 13.6 : 14.4,
          ),
          if (_checkedAsai && result == false)
            ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 180),
              child: _wrongBox(asai.type.replaceAll('அசை', ''), _asaiExplanation(asai.text)),
            ),
        ],
      ),
    );
  }

  Widget _identifySeer(SeiyulAnalysis a) {
    final words = a.wordAnalysis;
    return Column(
      children: [
        _title('சீர் கண்டுபிடிப்போம்!', subtitle: 'மேலே உள்ள அசைகளைக் கொண்டு இது என்ன சீர் என்று சரியாகத் தேர்ந்தெடுக்கவும்.'),
        _wordGrid(words.length, (w) {
          final word = words[w];
          final result = w < _seerResults.length ? _seerResults[w] : null;
          final disabled = _checkedSeer && result == true;
          return _card(
            borderColor: _checkedSeer ? (result == true ? Bs.success : Bs.danger) : Bs.slate300,
            child: Column(
              children: [
                Text(word.word, textAlign: TextAlign.center, style: const TextStyle(fontWeight: FontWeight.w700, color: Bs.primary, fontSize: 21)),
                const SizedBox(height: 8),
                Wrap(spacing: 4, runSpacing: 4, alignment: WrapAlignment.center, children: [for (final g in word.asaiGroups) _asaiBadge(g)]),
                const SizedBox(height: 10),
                Wrap(
                  alignment: WrapAlignment.center,
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    for (final opt in (w < _seerOptions.length ? _seerOptions[w] : const <String>[]))
                      _seerChip(opt, _seerGuesses[w] == opt, disabled, () => setState(() => _seerGuesses[w] = opt)),
                  ],
                ),
                if (_checkedSeer && result == false) _wrongBox(word.seerPattern, _seerExplanation(word), ruleSize: 12.8),
              ],
            ),
          );
        }),
        _feedbackPill(),
        const SizedBox(height: 8),
        if (!_checkedSeer) _checkButton(_checkAllSeers),
        if (_checkedSeer && !_allCorrect)
          _retryButton(() => setState(() {
                _checkedSeer = false;
                _clearFeedback();
                _allCorrect = false;
              })),
      ],
    );
  }

  Widget _seerChip(String label, bool selected, bool disabled, VoidCallback onTap) {
    return Opacity(
      opacity: disabled ? 0.65 : 1,
      child: Material(
        color: selected ? Bs.warning : Bs.light,
        borderRadius: BorderRadius.circular(8),
        child: InkWell(
          borderRadius: BorderRadius.circular(8),
          onTap: disabled ? null : onTap,
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(8),
              border: selected ? Border.all(color: Bs.warning, width: 2) : null,
              boxShadow: shadowSm,
            ),
            child: Text(label, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 15.2, color: Bs.dark)),
          ),
        ),
      ),
    );
  }

  Widget _identifyThalai(SeiyulAnalysis a) {
    final total = a.thalaiAnalysis.length;
    final idx = min(_thalaiIndex, total - 1);
    final t = a.thalaiAnalysis[idx];

    Widget seerCard(String label, String word, String badge, Color color) => Container(
          width: double.infinity,
          constraints: const BoxConstraints(maxWidth: 250),
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: color, width: 2),
            boxShadow: shadowSm,
          ),
          child: Column(
            children: [
              Text(label, style: const TextStyle(color: Bs.secondary)),
              const SizedBox(height: 4),
              Text(word, textAlign: TextAlign.center, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 22, color: Bs.dark)),
              const SizedBox(height: 6),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                decoration: BoxDecoration(
                  color: color.withValues(alpha: 0.1),
                  border: Border.all(color: color),
                  borderRadius: BorderRadius.circular(30),
                ),
                child: Text(badge, textAlign: TextAlign.center, style: TextStyle(color: color, fontWeight: FontWeight.w700, fontSize: 15)),
              ),
            ],
          ),
        );

    return Column(
      children: [
        _title('தளை கண்டுபிடிப்போம்!',
            subtitle: 'நின்ற சீரின் ஈற்றசையையும் வரும் சீரின் முதல் அசையையும் கொண்டு என்ன தளை என்று கண்டுபிடிக்கவும்.'),
        Text('இணைப்பு ${_thalaiIndex + 1} / $total', style: const TextStyle(color: Bs.secondary, fontSize: 18)),
        const SizedBox(height: 16),
        seerCard('நின்ற சீர்', t.firstWord, t.firstSeerType, Bs.primary),
        const Padding(
          padding: EdgeInsets.symmetric(vertical: 8),
          child: Icon(Icons.arrow_downward, size: 32, color: Bs.warning),
        ),
        seerCard('வரும் சீர்', t.secondWord, t.secondWordFirstAsai, Bs.success),
        const SizedBox(height: 24),
        Wrap(
          alignment: WrapAlignment.center,
          spacing: 8,
          runSpacing: 8,
          children: [
            for (final opt in _thalaiOptions)
              Material(
                color: Bs.slate50,
                shape: const StadiumBorder(side: BorderSide(color: Bs.slate300, width: 2)),
                child: InkWell(
                  customBorder: const StadiumBorder(),
                  onTap: () => _selectThalai(opt),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 9),
                    child: Text(opt, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 16, color: Bs.dark)),
                  ),
                ),
              ),
          ],
        ),
        _feedbackPill(),
        if (_thalaiIndex >= total && !_allCorrect) ...[
          const SizedBox(height: 12),
          _retryButton(() => setState(() {
                _thalaiIndex = 0;
                _thalaiResults.clear();
                _clearFeedback();
                _allCorrect = false;
              })),
        ],
      ],
    );
  }

  Widget _autoExplain(SeiyulAnalysis a) {
    const head = TextStyle(fontWeight: FontWeight.w700, fontSize: 13, color: Bs.dark);
    final showSeer = _practiceType == 'seer' || _practiceType == 'alahidu';
    final showThalai = (_practiceType == 'alahidu' || _practiceType == 'thalai') && a.thalaiAnalysis.isNotEmpty;
    return Column(
      children: [
        Text(_practiceType == 'seer' ? 'சீர் விளக்கம்' : 'அசை விளக்கம்',
            style: const TextStyle(fontSize: 26, fontWeight: FontWeight.w700, color: Bs.dark)),
        const SizedBox(height: 4),
        Text.rich(
          TextSpan(
            text: 'நீங்கள் உள்ளிட்ட வார்த்தை: ',
            children: [TextSpan(text: _wordCtrl.text, style: const TextStyle(fontWeight: FontWeight.w700, color: Bs.primary))],
          ),
          textAlign: TextAlign.center,
          style: const TextStyle(color: Bs.secondary, fontSize: 16),
        ),
        for (final word in a.wordAnalysis)
          Container(
            margin: const EdgeInsets.only(top: 10),
            padding: const EdgeInsets.all(8),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: Bs.border),
              boxShadow: shadowSm,
            ),
            child: Column(
              children: [
                if (a.wordAnalysis.length > 1)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 8),
                    child: Text('வார்த்தை: ${word.word}', style: const TextStyle(color: Bs.primary, fontWeight: FontWeight.w700, fontSize: 20)),
                  ),
                Table(
                  columnWidths: const {0: FlexColumnWidth(25), 1: FlexColumnWidth(35), 2: FlexColumnWidth(40)},
                  defaultVerticalAlignment: TableCellVerticalAlignment.middle,
                  children: [
                    const TableRow(
                      decoration: BoxDecoration(
                        gradient: LinearGradient(colors: [Color(0xFFFEF3C7), Color(0xFFFEF08A)]),
                        border: Border(bottom: BorderSide(color: Color(0xFFFDE047), width: 2)),
                      ),
                      children: [
                        Padding(padding: EdgeInsets.all(6), child: Text('அசை', textAlign: TextAlign.center, style: head)),
                        Padding(padding: EdgeInsets.all(6), child: Text('வகை', textAlign: TextAlign.center, style: head)),
                        Padding(padding: EdgeInsets.all(6), child: Text('விளக்கம்', textAlign: TextAlign.center, style: head)),
                      ],
                    ),
                    for (var i = 0; i < word.asaiGroups.length; i++)
                      TableRow(
                        decoration: BoxDecoration(
                          border: i == word.asaiGroups.length - 1 ? null : const Border(bottom: BorderSide(color: Bs.slate200)),
                        ),
                        children: [
                          Padding(
                            padding: const EdgeInsets.all(6),
                            child: Text(word.asaiGroups[i].text,
                                textAlign: TextAlign.center, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 18, color: Bs.dark)),
                          ),
                          Center(
                            child: Container(
                              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                              decoration: BoxDecoration(
                                color: word.asaiGroups[i].type.contains('நேர்') ? Bs.primary : Bs.success,
                                borderRadius: BorderRadius.circular(30),
                              ),
                              child: Text(word.asaiGroups[i].type,
                                  textAlign: TextAlign.center, style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w700, fontSize: 13)),
                            ),
                          ),
                          Padding(
                            padding: const EdgeInsets.all(6),
                            child: Text(_asaiExplanation(word.asaiGroups[i].text),
                                textAlign: TextAlign.center, style: const TextStyle(color: Bs.secondary, fontWeight: FontWeight.w700, fontSize: 13)),
                          ),
                        ],
                      ),
                  ],
                ),
                if (showSeer) ...[
                  const SizedBox(height: 12),
                  const Text('இதன் சீர்:', style: TextStyle(fontWeight: FontWeight.w700, fontSize: 18, color: Bs.dark)),
                  const SizedBox(height: 4),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 8),
                    decoration: BoxDecoration(gradient: _greenGradient, borderRadius: BorderRadius.circular(30), boxShadow: shadowSm),
                    child: Text(word.seerPattern, style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w700, fontSize: 20)),
                  ),
                  const SizedBox(height: 8),
                ],
              ],
            ),
          ),
        if (showThalai) ...[
          const SizedBox(height: 24),
          const Text('தளை விளக்கம்', style: TextStyle(color: Bs.primary, fontWeight: FontWeight.w700, fontSize: 24)),
          const SizedBox(height: 12),
          _thalaiTable(a.thalaiAnalysis),
        ],
        const SizedBox(height: 24),
        _playAgain(),
      ],
    );
  }

  Widget _thalaiTable(List<ThalaiAnalysis> rows) {
    const head = TextStyle(color: Bs.secondary, fontSize: 12.5, letterSpacing: 1, fontWeight: FontWeight.w700);
    return Container(
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: Bs.border),
        boxShadow: shadowSm,
      ),
      child: Table(
        defaultVerticalAlignment: TableCellVerticalAlignment.middle,
        children: [
          const TableRow(
            decoration: BoxDecoration(color: Bs.slate50),
            children: [
              Padding(padding: EdgeInsets.all(8), child: Text('நின்ற சீர்', textAlign: TextAlign.center, style: head)),
              Padding(padding: EdgeInsets.all(8), child: Text('வரும் சீர்', textAlign: TextAlign.center, style: head)),
              Padding(padding: EdgeInsets.all(8), child: Text('இணைப்பு', textAlign: TextAlign.center, style: head)),
              Padding(padding: EdgeInsets.all(8), child: Text('தளை', textAlign: TextAlign.center, style: head)),
            ],
          ),
          for (var i = 0; i < rows.length; i++)
            TableRow(
              decoration: BoxDecoration(border: i == rows.length - 1 ? null : const Border(top: BorderSide(color: Bs.border))),
              children: [
                Padding(
                  padding: const EdgeInsets.all(8),
                  child: Text.rich(
                    TextSpan(
                      text: rows[i].firstWord,
                      style: const TextStyle(fontWeight: FontWeight.w700, color: Bs.dark),
                      children: [
                        TextSpan(text: '\n(${rows[i].firstSeer})', style: const TextStyle(fontWeight: FontWeight.w400, color: Bs.secondary, fontSize: 12)),
                      ],
                    ),
                    textAlign: TextAlign.center,
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.all(8),
                  child: Text(rows[i].secondWord, textAlign: TextAlign.center, style: const TextStyle(fontWeight: FontWeight.w700, color: Bs.dark)),
                ),
                Padding(
                  padding: const EdgeInsets.all(8),
                  child: Text('${rows[i].firstSeerType} முன் ${rows[i].secondWordFirstAsai}',
                      textAlign: TextAlign.center, style: const TextStyle(color: Bs.secondary, fontSize: 13)),
                ),
                Padding(
                  padding: const EdgeInsets.all(6),
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                    decoration: BoxDecoration(color: Bs.warning, borderRadius: BorderRadius.circular(30)),
                    child: Text(rows[i].thalaiType,
                        textAlign: TextAlign.center, style: const TextStyle(color: Bs.dark, fontWeight: FontWeight.w700, fontSize: 12.5)),
                  ),
                ),
              ],
            ),
        ],
      ),
    );
  }

  Widget _result(SeiyulAnalysis a) {
    final showSeer = _practiceType == 'seer' || _practiceType == 'thalai' || _practiceType == 'alahidu';
    final showThalai = (_practiceType == 'thalai' || _practiceType == 'alahidu') && a.thalaiAnalysis.isNotEmpty;
    final cardDeco = BoxDecoration(
      color: Colors.white,
      borderRadius: BorderRadius.circular(16),
      border: Border.all(color: Bs.slate200, width: 2),
      boxShadow: shadowSm,
    );
    return Column(
      children: [
        Container(
          width: 80,
          height: 80,
          decoration: BoxDecoration(color: Bs.success.withValues(alpha: 0.1), shape: BoxShape.circle),
          child: const Icon(Icons.star, color: Bs.warning, size: 40),
        ),
        const SizedBox(height: 16),
        Text(_practiceType == 'seer' ? 'சரியான சீர்!' : 'சிறப்பான செயல்!',
            style: const TextStyle(fontSize: 30, fontWeight: FontWeight.w700, color: Bs.dark)),
        const SizedBox(height: 12),
        Text.rich(
          TextSpan(
            text: 'வார்த்தை: ',
            children: [
              TextSpan(text: _wordCtrl.text.replaceFirst('/', ''), style: const TextStyle(fontWeight: FontWeight.w700, color: Bs.success)),
            ],
          ),
          style: const TextStyle(color: Bs.secondary, fontSize: 19),
        ),
        if (_practiceType != 'eluthu') ...[
          const SizedBox(height: 24),
          const Text('உங்கள் விடையின் முழுமையான விளக்கம்:',
              textAlign: TextAlign.center, style: TextStyle(color: Bs.secondary, fontWeight: FontWeight.w700, fontSize: 22)),
          const SizedBox(height: 16),
          for (final word in a.wordAnalysis)
            Container(
              width: double.infinity,
              margin: const EdgeInsets.only(bottom: 20),
              padding: const EdgeInsets.all(22),
              decoration: cardDeco,
              child: Column(
                children: [
                  if (a.wordAnalysis.length > 1)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 14),
                      child: Text(word.word, style: const TextStyle(color: Bs.primary, fontWeight: FontWeight.w700, fontSize: 22)),
                    ),
                  Wrap(
                    alignment: WrapAlignment.center,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      for (var i = 0; i < word.asaiGroups.length; i++) ...[
                        Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            _asaiBadge(word.asaiGroups[i], fontSize: 16),
                            const SizedBox(height: 4),
                            Text(word.asaiGroups[i].text, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 20, color: Bs.dark)),
                          ],
                        ),
                        if (i < word.asaiGroups.length - 1)
                          const Text('+', style: TextStyle(fontWeight: FontWeight.w700, color: Bs.secondary, fontSize: 24)),
                      ],
                    ],
                  ),
                  if (showSeer) ...[
                    const SizedBox(height: 12),
                    const Icon(Icons.arrow_downward, color: Bs.secondary, size: 24),
                    const SizedBox(height: 8),
                    Text(word.seerPattern, style: const TextStyle(fontWeight: FontWeight.w700, color: Bs.success, fontSize: 30)),
                  ],
                ],
              ),
            ),
          if (showThalai) ...[
            const Text('தளை விளக்கம்:', style: TextStyle(color: Bs.secondary, fontWeight: FontWeight.w700, fontSize: 22)),
            const SizedBox(height: 16),
            for (final t in a.thalaiAnalysis)
              Container(
                width: double.infinity,
                margin: const EdgeInsets.only(bottom: 20),
                padding: const EdgeInsets.all(22),
                decoration: cardDeco,
                child: Column(
                  children: [
                    _thalaiSide('நின்ற சீர்', t.firstWord, t.firstSeerType, Bs.primary),
                    const Padding(
                      padding: EdgeInsets.symmetric(vertical: 8),
                      child: Text('+', style: TextStyle(fontWeight: FontWeight.w700, color: Bs.secondary, fontSize: 24)),
                    ),
                    _thalaiSide('வரும் சீர்', t.secondWord, 'முதல் அசை: ${t.secondWordFirstAsai}', Bs.success),
                    const Padding(
                      padding: EdgeInsets.symmetric(vertical: 12),
                      child: Icon(Icons.arrow_downward, color: Bs.secondary, size: 24),
                    ),
                    Text(t.thalaiType,
                        textAlign: TextAlign.center, style: const TextStyle(fontWeight: FontWeight.w700, color: Bs.warning, fontSize: 27)),
                  ],
                ),
              ),
          ],
        ],
        const SizedBox(height: 8),
        _playAgain(),
      ],
    );
  }

  Widget _thalaiSide(String label, String word, String badge, Color color) => Column(
        children: [
          Text(label, style: const TextStyle(color: Bs.secondary, fontWeight: FontWeight.w700, fontSize: 13)),
          const SizedBox(height: 4),
          Text(word, style: const TextStyle(fontWeight: FontWeight.w700, color: Bs.dark, fontSize: 20)),
          const SizedBox(height: 4),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
            decoration: BoxDecoration(
              color: color.withValues(alpha: 0.1),
              border: Border.all(color: color),
              borderRadius: BorderRadius.circular(30),
            ),
            child: Text(badge, style: TextStyle(color: color, fontWeight: FontWeight.w700, fontSize: 13)),
          ),
        ],
      );
}
