import 'package:material_ui/material_ui.dart';

import '../../../core/audio/sfx.dart';
import '../../../core/utils/json.dart';
import '../../../shared/ui/bs.dart';
import '../../../shared/ui/common.dart';
import '../activity_kit.dart';
import 'yappu_common.dart';

const _defaults = [
  {
    'id': 1,
    'kuralNo': 1,
    'line1': ['அகர', 'முதல', 'எழுத்தெல்லாம்', 'ஆதி'],
    'line2': ['பகவன்', 'முதற்றே', 'உலகு'],
    'meaning': 'எழுத்துக்கள் எல்லாம் அகரத்தை முதலாகக் கொண்டுள்ளன; அதுபோல உலகம் இறைவனை முதலாகக் கொண்டுள்ளது.',
    'chapter': 'கடவுள் வாழ்த்து',
  },
  {
    'id': 2,
    'kuralNo': 391,
    'line1': ['கற்க', 'கசடறக்', 'கற்பவை', 'கற்றபின்'],
    'line2': ['நிற்க', 'அதற்குத்', 'தக'],
    'meaning': 'கற்கத் தகுந்த நூல்களைக் குற்றமறக் கற்க வேண்டும்; கற்ற பிறகு அதன் விதிகளுக்கு ஏற்ப வாழ வேண்டும்.',
    'chapter': 'கல்வி',
  },
  {
    'id': 3,
    'kuralNo': 26,
    'line1': ['செயற்கரிய', 'செய்வார்', 'பெரியர்', 'சிறியர்'],
    'line2': ['செயற்கரிய', 'செய்கலா', 'தார்'],
    'meaning': 'செய்வதற்கு அரிய செயல்களைச் செய்பவரே பெரியோர்; செய்ய இயலாதவர் சிறியோர் ஆவார்.',
    'chapter': 'நீத்தார் பெருமை',
  },
  {
    'id': 4,
    'kuralNo': 139,
    'line1': ['இனிய', 'உளவாக', 'இன்னாத', 'கூறல்'],
    'line2': ['கனிஇருப்பக்', 'காய்வர்ந்த', 'தற்று'],
    'meaning': 'இனிய சொற்கள் இருக்கும்போது கடுமையான சொற்களைப் பேசுவது கனி இருக்கக் காயைத் தின்பது போன்றது.',
    'chapter': 'இனியவை கூறல்',
  },
  {
    'id': 5,
    'kuralNo': 423,
    'line1': ['எப்பொருள்', 'யார்யார்வாய்', 'கேட்பினும்', 'அப்பொருள்'],
    'line2': ['மெய்ப்பொருள்', 'காண்பது', 'அறிவு'],
    'meaning': 'எப்பொருளை யார் யார் சொல்லக் கேட்டாலும், அப்பொருளின் மெய்யான உண்மையை ஆராய்ந்து அறிவதே அறிவாகும்.',
    'chapter': 'அறிவுடைமை',
  },
];

class _Card {
  const _Card(this.id, this.text);

  final int id;
  final String text;
}

/// `app-yappu-kural-puzzle`: rebuild a jumbled Thirukkural, 4 + 3 seers.
class YappuKuralPuzzleActivity extends ActivityWidget {
  const YappuKuralPuzzleActivity({super.key, required super.activity, required super.onAnswered});

  @override
  State<YappuKuralPuzzleActivity> createState() => _YappuKuralPuzzleActivityState();
}

class _YappuKuralPuzzleActivityState extends State<YappuKuralPuzzleActivity> {
  static const _max = 5;
  List<Map<String, dynamic>> _kurals = [];
  int _index = 0;
  int _score = 0;
  int _total = 0;
  Map<String, dynamic>? _k;
  List<_Card?> _slots = List.filled(7, null);
  List<_Card> _pool = [];
  bool _verified = false;
  bool? _correct;
  bool _completed = false;
  int _wrongTick = 0;

  List<String> _line(Map<String, dynamic> k, String key) => asList(k[key]).map((e) => str(e)).toList();

  @override
  void initState() {
    super.initState();
    _init();
  }

  @override
  void didUpdateWidget(YappuKuralPuzzleActivity old) {
    super.didUpdateWidget(old);
    if (!identical(old.activity, widget.activity)) _init();
  }

  void _init() {
    _score = _total = _index = 0;
    _completed = false;
    final raw = asMapList(widget.activity['kurals']);
    final list = raw.isNotEmpty ? raw : _defaults.map((m) => Map<String, dynamic>.from(m)).toList();
    _kurals = shuffled(list).take(_max).toList();
    _load();
  }

  void _load() {
    if (_index >= _kurals.length) {
      _completed = true;
      widget.onAnswered({'isCorrect': true, 'score': _score, 'total': _total});
      return;
    }
    _k = _kurals[_index];
    _verified = false;
    _correct = null;
    _resetCards();
  }

  void _resetCards() {
    final k = _k;
    if (k == null) return;
    final seers = [..._line(k, 'line1'), ..._line(k, 'line2')];
    _slots = List.filled(7, null);
    _pool = shuffled([for (var i = 0; i < seers.length; i++) _Card(i + 1, seers[i])]);
  }

  void _place(_Card c) {
    if (_verified) return;
    final empty = _slots.indexWhere((s) => s == null);
    if (empty == -1) return;
    setState(() {
      _slots[empty] = c;
      _pool = _pool.where((p) => p.id != c.id).toList();
    });
  }

  void _remove(int i) {
    if (_verified) return;
    final c = _slots[i];
    if (c == null) return;
    setState(() {
      _slots[i] = null;
      _pool = [..._pool, c];
    });
  }

  void _verify() {
    final k = _k;
    if (k == null || _slots.any((s) => s == null)) return;
    final expected = [..._line(k, 'line1'), ..._line(k, 'line2')];
    var right = true;
    for (var i = 0; i < expected.length; i++) {
      if (i >= _slots.length || _slots[i]?.text != expected[i]) right = false;
    }
    setState(() {
      _verified = true;
      _correct = right;
      _total++;
      if (right) {
        _score++;
      } else {
        _wrongTick++;
      }
    });
    right ? Sfx.success() : Sfx.error();
  }

  @override
  Widget build(BuildContext context) {
    final k = _k;
    return Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 760),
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
                  const Badge2('🧩 குறள் புதிர் (Kural Puzzle)', fontSize: 15),
                  Badge2('🎯 Progress: ${_index + 1 > _max ? _max : _index + 1} / $_max', color: Bs.warningSubtle, textColor: Bs.warningEmphasis, fontSize: 15),
                ],
              ),
              const SizedBox(height: 16),
              if (_completed) _completion() else if (k != null) _game(k),
            ],
          ),
        ),
      ),
    );
  }

  Widget _game(Map<String, dynamic> k) {
    final narrow = MediaQuery.sizeOf(context).width <= 600;
    final chapter = str(k['chapter']);
    final no = str(k['kuralNo']);
    final boardBorder = _correct == true ? const Color(0xFF10B981) : (_correct == false ? const Color(0xFFEF4444) : const Color(0xFFD97706));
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
          if (chapter.isNotEmpty)
            Align(
              alignment: Alignment.centerLeft,
              child: Container(
                margin: const EdgeInsets.only(bottom: 8),
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                decoration: BoxDecoration(color: const Color(0xFFE0F2FE), border: Border.all(color: const Color(0xFFBAE6FD)), borderRadius: BorderRadius.circular(10)),
                child: Text('📖 $chapter${no.isNotEmpty ? ' (குறள் #$no)' : ''}', style: const TextStyle(color: Color(0xFF0369A1), fontSize: 12.8, fontWeight: FontWeight.w700)),
              ),
            ),
          Shake(
            trigger: _wrongTick,
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 400),
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 14),
              margin: const EdgeInsets.only(bottom: 12),
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  colors: _correct == true ? const [Color(0xFFD1FAE5), Color(0xFFA7F3D0)] : const [Color(0xFFFEF3C7), Color(0xFFFDE68A)],
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                ),
                border: Border.all(color: boardBorder, width: 3),
                borderRadius: BorderRadius.circular(14),
                boxShadow: const [BoxShadow(color: Color(0x0D000000), blurRadius: 10, offset: Offset(0, 4))],
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text('முதல் அடி (4 சீர்கள்):', style: TextStyle(fontSize: 12, color: Bs.slate500, fontWeight: FontWeight.w700, letterSpacing: 0.3)),
                  const SizedBox(height: 4),
                  _slotRow(0, 4, narrow),
                  const SizedBox(height: 16),
                  const Text('இரண்டாம் அடி (3 சீர்கள்):', style: TextStyle(fontSize: 12, color: Bs.slate500, fontWeight: FontWeight.w700, letterSpacing: 0.3)),
                  const SizedBox(height: 4),
                  FractionallySizedBox(widthFactor: narrow ? 1 : 0.85, alignment: Alignment.centerLeft, child: _slotRow(4, 7, narrow)),
                ],
              ),
            ),
          ),
          const Text('கலைந்துள்ள சீர்கள் (Tap to place):', style: TextStyle(fontSize: 12, color: Bs.slate600, fontWeight: FontWeight.w700)),
          const SizedBox(height: 6),
          ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 44),
            child: _pool.isEmpty
                ? const Align(
                    alignment: Alignment.centerLeft,
                    child: Text('✨ அனைத்து சீர்களும் பலகையில் பொருத்தப்பட்டுவிட்டன!', style: TextStyle(color: Bs.slate400, fontSize: 12.8, fontStyle: FontStyle.italic)),
                  )
                : Wrap(
                    spacing: 6,
                    runSpacing: 6,
                    children: [
                      for (final c in _pool)
                        IntrinsicWidth(
                          child: Press3d(
                            onTap: () => _place(c),
                            colors: const [Color(0xFFFEF08A), Color(0xFFFDE047)],
                            edge: const Color(0xFFA16207),
                            border: const Color(0xFFCA8A04),
                            radius: 8,
                            padding: narrow ? const EdgeInsets.symmetric(horizontal: 10, vertical: 6) : const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                            child: Text(c.text, textAlign: TextAlign.center, style: TextStyle(color: const Color(0xFF451A03), fontSize: narrow ? 12 : 14.4, fontWeight: FontWeight.w800)),
                          ),
                        ),
                    ],
                  ),
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: _ctrl('🔄 மீண்டும் அமை', Bs.slate100, Bs.slate600, _verified ? null : () => setState(_resetCards), border: Bs.slate300),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: _ctrl('✅ சரிபார் (Check Kural)', null, Colors.white, _pool.isNotEmpty || _verified ? null : _verify,
                    gradient: const LinearGradient(colors: [Color(0xFF10B981), Color(0xFF059669)])),
              ),
            ],
          ),
          if (_verified && _correct == false)
            Container(
              margin: const EdgeInsets.only(top: 10),
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(color: const Color(0xFFFEF2F2), border: Border.all(color: const Color(0xFFFCA5A5)), borderRadius: BorderRadius.circular(10)),
              child: Column(
                children: [
                  const Text('❌ தவறான வரிசை! மீண்டும் சீர்களை மாற்றி அமைக்க முயற்சிக்கவும்.', textAlign: TextAlign.center, style: TextStyle(color: Color(0xFFB91C1C), fontSize: 13.6, fontWeight: FontWeight.w600)),
                  const SizedBox(height: 6),
                  GameButton(
                    label: '🔄 மீண்டும் முயற்சி செய்',
                    color: const Color(0xFFEF4444),
                    radius: 6,
                    fontSize: 12.8,
                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                    shadow: const [],
                    onTap: () => setState(() {
                      _verified = false;
                      _correct = null;
                      _resetCards();
                    }),
                  ),
                ],
              ),
            ),
          if (_verified && _correct == true)
            FadeIn(
              child: Container(
                margin: const EdgeInsets.only(top: 14),
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(color: Bs.slate50, border: Border.all(color: const Color(0xFFA7F3D0)), borderRadius: BorderRadius.circular(14)),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    const Text('🎉 மிகச் சரி! திருக்குறள் சீரமைக்கப்பட்டது!', style: TextStyle(color: Color(0xFF047857), fontWeight: FontWeight.w800, fontSize: 15)),
                    Container(
                      margin: const EdgeInsets.symmetric(vertical: 8),
                      padding: const EdgeInsets.all(10),
                      decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(10), border: Border.all(color: Bs.slate200)),
                      child: Column(
                        children: [
                          for (final l in [_line(k, 'line1'), _line(k, 'line2')])
                            Padding(
                              padding: const EdgeInsets.symmetric(vertical: 2),
                              child: Text(l.join(' '), textAlign: TextAlign.center, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800, color: Color(0xFF0284C7))),
                            ),
                        ],
                      ),
                    ),
                    Text.rich(
                      TextSpan(
                        style: const TextStyle(color: Bs.slate700, height: 1.5, fontSize: 13.6),
                        children: [const TextSpan(text: 'பொருள்: ', style: TextStyle(fontWeight: FontWeight.w700)), TextSpan(text: str(k['meaning']))],
                      ),
                    ),
                    const SizedBox(height: 10),
                    GameButton(
                      label: 'அடுத்த குறள் (Next Kural) ➡️',
                      expand: true,
                      radius: 10,
                      fontSize: 15,
                      padding: const EdgeInsets.all(10),
                      gradient: const LinearGradient(colors: [Color(0xFF2563EB), Color(0xFF1D4ED8)]),
                      onTap: () => setState(() {
                        _index++;
                        _load();
                      }),
                    ),
                  ],
                ),
              ),
            ),
        ],
      ),
    );
  }

  Widget _slotRow(int from, int to, bool narrow) {
    return Row(
      children: [
        for (var i = from; i < to; i++) ...[
          if (i > from) SizedBox(width: narrow ? 4 : 6),
          Expanded(child: _slot(i, narrow)),
        ],
      ],
    );
  }

  Widget _slot(int i, bool narrow) {
    final c = _slots[i];
    const shape = BorderRadius.only(topLeft: Radius.circular(12), bottomRight: Radius.circular(12));
    final box = Container(
      constraints: BoxConstraints(minHeight: narrow ? 40 : 48),
      padding: narrow ? const EdgeInsets.symmetric(horizontal: 4, vertical: 2) : const EdgeInsets.symmetric(horizontal: 6, vertical: 4),
      decoration: c == null
          ? BoxDecoration(color: Colors.white.withValues(alpha: 0.5), border: Border.all(color: const Color(0xFFB45309), width: 2), borderRadius: shape)
          : BoxDecoration(
              gradient: const LinearGradient(colors: [Color(0xFFFACC15), Color(0xFFEAB308)], begin: Alignment.topLeft, end: Alignment.bottomRight),
              border: Border.all(color: const Color(0xFFCA8A04), width: 2),
              borderRadius: shape,
              boxShadow: const [BoxShadow(color: Color(0x66B45309), blurRadius: 6, offset: Offset(0, 4))],
            ),
      child: Stack(
        children: [
          Positioned(
            top: 0,
            left: 0,
            child: Text('${i + 1}', style: TextStyle(fontSize: 10.4, fontWeight: FontWeight.w700, color: c == null ? Bs.slate400 : Colors.white.withValues(alpha: 0.6))),
          ),
          if (c != null)
            Center(
              child: Padding(
                padding: const EdgeInsets.only(top: 6),
                child: Text(c.text, textAlign: TextAlign.center, style: TextStyle(fontSize: narrow ? 11 : 14, fontWeight: FontWeight.w700, color: Colors.white, height: 1.2)),
              ),
            ),
        ],
      ),
    );
    return GestureDetector(
      onTap: () => _remove(i),
      child: c == null ? box : PopIn(key: ValueKey('s$i${c.id}'), from: 0.8, duration: const Duration(milliseconds: 300), child: box),
    );
  }

  Widget _ctrl(String label, Color? bg, Color fg, VoidCallback? onTap, {Color? border, Gradient? gradient}) {
    return Opacity(
      opacity: onTap == null ? 0.5 : 1,
      child: Pressable(
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.all(10),
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: bg,
            gradient: gradient,
            borderRadius: BorderRadius.circular(10),
            border: border == null ? null : Border.all(color: border),
            boxShadow: gradient == null ? null : const [BoxShadow(color: Color(0x4010B981), blurRadius: 10, offset: Offset(0, 3))],
          ),
          child: Text(label, textAlign: TextAlign.center, style: TextStyle(color: fg, fontWeight: FontWeight.w700, fontSize: 14.4)),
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
        const Text('வாழ்த்துகள்! திருக்குறள் சீரமைப்புப் பயிற்சி நிறைவடைந்தது', textAlign: TextAlign.center, style: TextStyle(fontSize: 24, fontWeight: FontWeight.w600, color: Bs.slate900)),
        const SizedBox(height: 12),
        Text.rich(
          TextSpan(
            style: const TextStyle(fontSize: 16.8, color: Bs.slate600),
            children: [const TextSpan(text: 'உங்கள் மதிப்பெண்: '), TextSpan(text: '$_score / $_total', style: const TextStyle(fontWeight: FontWeight.w700))],
          ),
        ),
        const SizedBox(height: 12),
        const Badge2('🌟 குறள் புதிராளி', color: Bs.warningSubtle, textColor: Bs.warningEmphasis),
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
