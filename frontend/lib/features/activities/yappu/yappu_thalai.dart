import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../../../core/audio/sfx.dart';
import '../../../core/utils/json.dart';
import '../../../shared/ui/bs.dart';
import '../activity_kit.dart';
import 'yappu_common.dart';

Map<String, dynamic> _t(int id, String ns, String na, String nt, String ne, String vs, String va, String vm, String rule, String name, String cat, String exp) => {
  'id': id, 'nintraSeer': ns, 'nintraAsai': na, 'nintraType': nt, 'nintraEnding': ne, 'varumSeer': vs, 'varumAsai': va,
  'varumMuthalasai': vm, 'rule': rule, 'thalaiName': name, 'category': cat, 'explanation': exp,
};

final _defaults = [
  _t(1, 'கற்பக்', 'கற்-பக்', 'தேமா', 'மா', 'கற்றபின்', 'கற்-ற-பின்', 'நேர்', 'மாமுன் நேர்', 'நேரொன்றாசிரியத் தளை', 'ஒன்றிய தளை',
      'நின்ற சீரின் இறுதியில் "மா" (தேமா) வந்து, வரும் சீரின் முதலில் "நேர்" அசை வந்ததால் இது நேரொன்றாசிரியத் தளை ஆகும்.'),
  _t(2, 'அகர', 'அ-கர', 'கருவிளம்', 'விளம்', 'முதல', 'மு-தல', 'நிரை', 'விளம்முன் நிரை', 'நிரையொன்றாசிரியத் தளை', 'ஒன்றிய தளை',
      'நின்ற சீரின் இறுதியில் "விளம்" (கருவிளம்) வந்து, வரும் சீரின் முதலில் "நிரை" அசை வந்ததால் இது நிரையொன்றாசிரியத் தளை ஆகும்.'),
  _t(3, 'எழுத்தெல்லாம்', 'எழுத்-தெல்-லாம்', 'புளிமாங்காய்', 'காய்', 'ஆதி', 'ஆ-தி', 'நேர்', 'காய்முன் நேர்', 'வெண்சீர் வெண்டளை', 'ஒன்றிய தளை',
      'நின்ற சீரின் இறுதியில் "காய்" (புளிமாங்காய்) வந்து, வரும் சீரின் முதலில் "நேர்" அசை வந்ததால் இது வெண்சீர் வெண்டளை (காய்சீர் வெண்டளை) ஆகும்.'),
  _t(4, 'செல்வக்', 'செல்-வக்', 'தேமா', 'மா', 'அறவாழி', 'அ-ற-வா-ழி', 'நிரை', 'மாமுன் நிரை', 'இயற்சீர் வெண்டளை', 'ஒன்றாத தளை',
      'நின்ற சீரின் இறுதியில் "மா" வந்து, வரும் சீரின் முதலில் "நிரை" அசை வந்ததால் இது இயற்சீர் வெண்டளை ஆகும்.'),
  _t(5, 'அகர', 'அ-கர', 'கருவிளம்', 'விளம்', 'கற்றான்', 'கற்-றான்', 'நேர்', 'விளம்முன் நேர்', 'இயற்சீர் வெண்டளை', 'ஒன்றாத தளை',
      'நின்ற சீரின் இறுதியில் "விளம்" வந்து, வரும் சீரின் முதலில் "நேர்" அசை வந்ததால் இது இயற்சீர் வெண்டளை ஆகும்.'),
  _t(6, 'வானெல்லாம்', 'வா-னெல்-லாம்', 'தேமாங்காய்', 'காய்', 'அறநெறி', 'அ-ற-நெ-றி', 'நிரை', 'காய்முன் நிரை', 'கலித்தளை', 'ஒன்றாத தளை',
      'நின்ற சீரின் இறுதியில் "காய்" வந்து, வரும் சீரின் முதலில் "நிரை" அசை வந்ததால் இது கலித்தளை ஆகும்.'),
  _t(7, 'செயற்கரிய', 'செ-யற்-க-ரிய', 'கூவிளங்கனி', 'கனி', 'அறவோன்', 'அ-ற-வோன்', 'நிரை', 'கனிமுன் நிரை', 'ஒன்றிய வஞ்சித்தளை', 'ஒன்றிய தளை',
      'நின்ற சீரின் இறுதியில் "கனி" வந்து, வரும் சீரின் முதலில் "நிரை" அசை வந்ததால் இது ஒன்றிய வஞ்சித்தளை ஆகும்.'),
  _t(8, 'செயற்கரிய', 'செ-யற்-க-ரிய', 'கூவிளங்கனி', 'கனி', 'கற்றான்', 'கற்-றான்', 'நேர்', 'கனிமுன் நேர்', 'ஒன்றாத வஞ்சித்தளை', 'ஒன்றாத தளை',
      'நின்ற சீரின் இறுதியில் "கனி" வந்து, வரும் சீரின் முதலில் "நேர்" அசை வந்ததால் இது ஒன்றாத வஞ்சித்தளை ஆகும்.'),
];

const thalaiRules = {
  'நேரொன்றாசிரியத் தளை': 'மாமுன் நேர்',
  'நிரையொன்றாசிரியத் தளை': 'விளம்முன் நிரை',
  'இயற்சீர் வெண்டளை': 'மாமுன் நிரை / விளம்முன் நேர்',
  'வெண்சீர் வெண்டளை': 'காய்முன் நேர்',
  'கலித்தளை': 'காய்முன் நிரை',
  'ஒன்றிய வஞ்சித்தளை': 'கனிமுன் நிரை',
  'ஒன்றாத வஞ்சித்தளை': 'கனிமுன் நேர்',
};

/// `app-yappu-thalai`: name the தளை joining two seers.
class YappuThalaiActivity extends ActivityWidget {
  const YappuThalaiActivity({super.key, required super.activity, required super.onAnswered});

  @override
  State<YappuThalaiActivity> createState() => _YappuThalaiActivityState();
}

class _YappuThalaiActivityState extends State<YappuThalaiActivity> {
  static const _max = 5;
  List<Map<String, dynamic>> _questions = [];
  int _index = 0;
  int _score = 0;
  int _total = 0;
  Map<String, dynamic>? _q;
  List<({String name, String rule})> _options = [];
  String? _selected;
  bool? _correct;
  bool _completed = false;
  Timer? _auto;

  @override
  void initState() {
    super.initState();
    _init();
  }

  @override
  void didUpdateWidget(YappuThalaiActivity old) {
    super.didUpdateWidget(old);
    if (!identical(old.activity, widget.activity)) _init();
  }

  @override
  void dispose() {
    _auto?.cancel();
    super.dispose();
  }

  void _init() {
    _auto?.cancel();
    _score = _total = _index = 0;
    _completed = false;
    final raw = widget.activity['questions'];
    final list = raw is List && raw.isNotEmpty ? asMapList(raw) : _defaults;
    _questions = shuffled(list).take(_max).toList();
    _load();
  }

  void _load() {
    _auto?.cancel();
    if (_index >= _questions.length) {
      _completed = true;
      widget.onAnswered({'isCorrect': true, 'score': _score, 'total': _total});
      return;
    }
    final q = _questions[_index];
    _q = q;
    _selected = null;
    _correct = null;
    final name = str(q['thalaiName']);
    final distractors = shuffled(thalaiRules.keys.where((n) => n != name).toList()).take(3).map((n) => (name: n, rule: thalaiRules[n]!));
    _options = shuffled([(name: name, rule: str(q['rule'])), ...distractors]);
  }

  void _select(String name) {
    final q = _q;
    if (_selected != null || q == null) return;
    final right = name == str(q['thalaiName']);
    setState(() {
      _selected = name;
      _correct = right;
      _total++;
      if (right) _score++;
    });
    right ? Sfx.success() : Sfx.error();
    _auto = Timer(const Duration(milliseconds: 1200), () {
      if (!mounted) return;
      setState(() {
        _index++;
        _load();
      });
    });
  }

  @override
  Widget build(BuildContext context) {
    final q = _q;
    return Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 720),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Wrap(
                alignment: WrapAlignment.center,
                spacing: 8,
                runSpacing: 8,
                children: [
                  const Badge2('🔗 தளை இணைப்பு (Thalai Linker)', fontSize: 15),
                  Badge2('🎯 Progress: ${_index + 1 > _max ? _max : _index + 1} / $_max', color: Bs.warningSubtle, textColor: Bs.warningEmphasis, fontSize: 15),
                ],
              ),
              const SizedBox(height: 16),
              if (_completed) _completion() else if (q != null) _game(q),
            ],
          ),
        ),
      ),
    );
  }

  Widget _game(Map<String, dynamic> q) {
    final narrow = MediaQuery.sizeOf(context).width <= 600;
    final nintra = _seerCard(
      label: 'நின்ற சீர்',
      word: str(q['nintraSeer']),
      tags: [_tag(str(q['nintraAsai']), true), _tag(str(q['nintraType']), false)],
      highlight: 'ஈற்றசை: ',
      value: str(q['nintraEnding']),
      colors: const [Color(0xFFEFF6FF), Color(0xFFDBEAFE)],
      border: const Color(0xFF93C5FD),
      dir: 1,
    );
    final varum = _seerCard(
      label: 'வரும் சீர்',
      word: str(q['varumSeer']),
      tags: [_tag(str(q['varumAsai']), true)],
      highlight: 'முதலசை: ',
      value: str(q['varumMuthalasai']),
      colors: const [Color(0xFFFAF5FF), Color(0xFFF3E8FF)],
      border: const Color(0xFFD8B4FE),
      dir: -1,
    );
    final joint = _joint(str(q['rule']));
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: Bs.slate200),
        boxShadow: const [BoxShadow(color: Color(0x0F000000), blurRadius: 24, offset: Offset(0, 8))],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (narrow)
            Column(children: [nintra, const SizedBox(height: 8), joint, const SizedBox(height: 8), varum])
          else
            Row(children: [Expanded(child: nintra), const SizedBox(width: 8), joint, const SizedBox(width: 8), Expanded(child: varum)]),
          const SizedBox(height: 24),
          const Text('இரு சீர்களுக்கும் இடையே அமையும் தளையைக் கண்டறிக:', style: TextStyle(fontSize: 14.7, color: Bs.slate900, fontWeight: FontWeight.w700)),
          const SizedBox(height: 10),
          LayoutBuilder(
            builder: (context, box) => Grid2(
              columns: box.maxWidth >= 376 ? 2 : 1,
              gap: 8,
              children: [for (final o in _options) _option(o.name, o.rule)],
            ),
          ),
        ],
      ),
    );
  }

  Widget _tag(String text, bool asai) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
    decoration: BoxDecoration(
      color: asai ? const Color(0xFFDBEAFE) : const Color(0xFFF3E8FF),
      borderRadius: BorderRadius.circular(8),
      border: Border.all(color: asai ? const Color(0xFFBFDBFE) : const Color(0xFFE9D5FF)),
    ),
    child: Text(text, style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w700, color: asai ? const Color(0xFF1E40AF) : const Color(0xFF6B21A8))),
  );

  Widget _seerCard({
    required String label,
    required String word,
    required List<Widget> tags,
    required String highlight,
    required String value,
    required List<Color> colors,
    required Color border,
    required int dir,
  }) {
    final card = Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
      decoration: BoxDecoration(
        gradient: LinearGradient(colors: colors, begin: Alignment.topLeft, end: Alignment.bottomRight),
        border: Border.all(color: border, width: 2),
        borderRadius: BorderRadius.circular(14),
        boxShadow: [
          const BoxShadow(color: Color(0x0D000000), blurRadius: 6, offset: Offset(0, 4)),
          if (_correct == true) const BoxShadow(color: Color(0xCCFFFFFF), blurRadius: 15),
        ],
      ),
      child: Column(
        children: [
          Text(label.toUpperCase(), style: const TextStyle(fontSize: 11, letterSpacing: 0.5, color: Bs.slate500, fontWeight: FontWeight.w700)),
          const SizedBox(height: 2),
          Text(word, textAlign: TextAlign.center, style: const TextStyle(fontSize: 21.6, fontWeight: FontWeight.w800, color: Bs.slate900, letterSpacing: 0.3)),
          const SizedBox(height: 2),
          Wrap(alignment: WrapAlignment.center, spacing: 4, runSpacing: 4, children: tags),
          const SizedBox(height: 4),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
            decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(6), border: Border.all(color: Bs.slate200)),
            child: Text.rich(
              TextSpan(
                style: const TextStyle(fontSize: 11.5, color: Bs.slate600, fontWeight: FontWeight.w600),
                children: [TextSpan(text: highlight), TextSpan(text: value, style: const TextStyle(fontWeight: FontWeight.w800))],
              ),
            ),
          ),
        ],
      ),
    );
    if (_correct == false) return Shake(trigger: _total, distance: 10, child: card);
    return TweenAnimationBuilder<double>(
      key: ValueKey('snap$_index${_correct == true}'),
      tween: Tween(begin: 0, end: _correct == true ? 1 : 0),
      duration: const Duration(milliseconds: 500),
      curve: Curves.easeOutBack,
      builder: (context, t, child) => FractionalTranslation(translation: Offset(0.08 * dir * t, 0), child: child),
      child: card,
    );
  }

  Widget _joint(String rule) {
    final locked = _correct == true;
    final broken = _correct == false;
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        AnimatedScale(
          scale: locked ? 1.2 : 1,
          duration: const Duration(milliseconds: 400),
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 400),
            width: 36,
            height: 36,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: locked || broken ? null : Colors.white,
              gradient: locked
                  ? const LinearGradient(colors: [Color(0xFF10B981), Color(0xFF059669)])
                  : (broken ? const LinearGradient(colors: [Color(0xFFEF4444), Color(0xFFDC2626)]) : null),
              border: Border.all(color: locked ? const Color(0xFF059669) : (broken ? const Color(0xFFDC2626) : Bs.slate400), width: 2),
              boxShadow: [
                BoxShadow(
                  color: locked ? const Color(0xCC10B981) : (broken ? const Color(0x4DEF4444) : const Color(0x0F000000)),
                  blurRadius: locked ? 20 : (broken ? 14 : 8),
                ),
              ],
            ),
            child: Text(locked ? '⚡' : (broken ? '❌' : '🔗'), style: const TextStyle(fontSize: 17)),
          ),
        ),
        if (locked)
          PopIn(
            child: Container(
              margin: const EdgeInsets.only(top: 4),
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
              decoration: BoxDecoration(color: const Color(0xFFECFDF5), border: Border.all(color: const Color(0xFFA7F3D0)), borderRadius: BorderRadius.circular(10)),
              child: Text(rule, style: const TextStyle(fontSize: 11.5, fontWeight: FontWeight.w700, color: Color(0xFF047857))),
            ),
          ),
      ],
    );
  }

  Widget _option(String name, String rule) {
    final sel = _selected == name;
    final good = sel && _correct == true;
    final bad = sel && _correct == false;
    final colors = good
        ? const [Color(0xFF10B981), Color(0xFF059669)]
        : (bad ? const [Color(0xFFEF4444), Color(0xFFDC2626)] : const [Bs.slate50, Bs.slate200]);
    final edge = good ? const Color(0xFF064E3B) : (bad ? const Color(0xFF7F1D1D) : Bs.slate400);
    final border = good ? const Color(0xFF047857) : (bad ? const Color(0xFFB91C1C) : Bs.slate300);
    final fg = good || bad ? Colors.white : Bs.slate900;
    return Opacity(
      opacity: 1,
      child: Press3d(
        onTap: _selected != null ? null : () => _select(name),
        colors: colors,
        edge: edge,
        border: border,
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Text(name, textAlign: TextAlign.center, style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700, color: fg)),
            const SizedBox(height: 2),
            Text('($rule)', textAlign: TextAlign.center, style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: good || bad ? Colors.white : Bs.slate500)),
          ],
        ),
      ),
    );
  }

  Widget _completion() => Container(
    padding: const EdgeInsets.symmetric(vertical: 30, horizontal: 16),
    decoration: BoxDecoration(
      color: Colors.white,
      borderRadius: BorderRadius.circular(18),
      border: Border.all(color: Bs.slate200),
      boxShadow: const [BoxShadow(color: Color(0x0F000000), blurRadius: 24, offset: Offset(0, 8))],
    ),
    child: Column(
      children: [
        const Text('🏆', style: TextStyle(fontSize: 48)),
        const SizedBox(height: 8),
        const Text('வாழ்த்துகள்! தளைப் பயிற்சி நிறைவடைந்தது', textAlign: TextAlign.center, style: TextStyle(fontSize: 24, fontWeight: FontWeight.w600, color: Bs.slate900)),
        const SizedBox(height: 12),
        Text.rich(
          TextSpan(
            style: const TextStyle(fontSize: 16.8, color: Bs.slate600),
            children: [const TextSpan(text: 'உங்கள் மதிப்பெண்: '), TextSpan(text: '$_score / $_total', style: const TextStyle(fontWeight: FontWeight.w700))],
          ),
        ),
        const SizedBox(height: 12),
        const Badge2('🌟 தளை வல்லுநர்', color: Bs.warningSubtle, textColor: Bs.warningEmphasis),
        const SizedBox(height: 12),
        GameButton(
          label: '🔄 மீண்டும் பயிற்சி செய்க',
          radius: 12,
          fontSize: 15,
          padding: const EdgeInsets.symmetric(horizontal: 22, vertical: 10),
          gradient: const LinearGradient(colors: [Color(0xFF10B981), Color(0xFF059669)]),
          onTap: () => setState(_init),
        ),
      ],
    ),
  );
}
