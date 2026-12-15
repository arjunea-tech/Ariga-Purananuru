import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../../../core/tamil/tamil_nlp.dart';
import '../../../core/utils/json.dart';
import '../../../shared/ui/bs.dart';
import '../../../shared/ui/common.dart';
import '../activity_kit.dart';

const tamilConfusables = <String, List<String>>{
  'ல': ['ள', 'ழ'], 'ள': ['ல', 'ழ'], 'ழ': ['ல', 'ள'],
  'லி': ['ளி', 'ழி'], 'ளி': ['லி', 'ழி'], 'ழி': ['லி', 'ளி'],
  'லீ': ['ளீ', 'ழீ'], 'ளீ': ['லீ', 'ழீ'], 'ழீ': ['லீ', 'ளீ'],
  'லு': ['ளு', 'ழு'], 'ளு': ['லு', 'ழு'], 'ழு': ['லு', 'ளு'],
  'லூ': ['ளூ', 'ழூ'], 'ளூ': ['லூ', 'ழூ'], 'ழூ': ['லூ', 'ளூ'],
  'லெ': ['ளெ', 'ழெ'], 'ளெ': ['லெ', 'ழெ'], 'ழெ': ['லெ', 'ளெ'],
  'லே': ['ளே', 'ழே'], 'ளே': ['லே', 'ழே'], 'ழே': ['லே', 'ளே'],
  'லை': ['ளை', 'ழை'], 'ளை': ['லை', 'ழை'], 'ழை': ['லை', 'ளை'],
  'லொ': ['ளொ', 'ழொ'], 'ளொ': ['லொ', 'ழொ'], 'ழொ': ['லொ', 'ளொ'],
  'லோ': ['ளோ', 'ழோ'], 'ளோ': ['லோ', 'ழோ'], 'ழோ': ['லோ', 'ளோ'],
  'ல்': ['ள்', 'ழ்'], 'ள்': ['ல்', 'ழ்'], 'ழ்': ['ல்', 'ள்'],
  'ர': ['ற'], 'ற': ['ர'], 'ரி': ['றி'], 'றி': ['ரி'], 'ரீ': ['றீ'], 'றீ': ['ரீ'],
  'ரு': ['று'], 'று': ['ரு'], 'ரூ': ['றூ'], 'றூ': ['ரூ'], 'ரெ': ['றெ'], 'றெ': ['ரெ'],
  'ரே': ['றே'], 'றே': ['ரே'], 'ரை': ['றை'], 'றை': ['ரை'], 'ரொ': ['றொ'], 'றொ': ['ரொ'],
  'ரோ': ['றோ'], 'றோ': ['ரோ'], 'ர்': ['ற்'], 'ற்': ['ர்'],
  'ந': ['ண', 'ன'], 'ண': ['ந', 'ன'], 'ன': ['ந', 'ண'],
  'நா': ['ணா', 'னா'], 'ணா': ['நா', 'னா'], 'னா': ['நா', 'ணா'],
  'நி': ['ணி', 'னி'], 'ணி': ['நி', 'னி'], 'னி': ['நி', 'ணி'],
  'நீ': ['ணீ', 'னீ'], 'ணீ': ['நீ', 'னீ'], 'னீ': ['நீ', 'ணீ'],
  'நு': ['ணு', 'னு'], 'ணு': ['நு', 'னு'], 'னு': ['நு', 'ணு'],
  'நூ': ['ணூ', 'னூ'], 'ணூ': ['நூ', 'னூ'], 'னூ': ['நூ', 'ணூ'],
  'நெ': ['ணெ', 'னெ'], 'ணெ': ['நெ', 'னெ'], 'னெ': ['நெ', 'ணெ'],
  'நே': ['ணே', 'னே'], 'ணே': ['நே', 'னே'], 'னே': ['நே', 'ணே'],
  'நை': ['ணை', 'னை'], 'ணை': ['நை', 'னை'], 'னை': ['நை', 'ணை'],
  'நொ': ['ணொ', 'னொ'], 'ணொ': ['நொ', 'னொ'], 'னொ': ['நொ', 'ணொ'],
  'நோ': ['ணோ', 'னோ'], 'ணோ': ['நோ', 'னோ'], 'னோ': ['நோ', 'ணோ'],
};

const _validWords = {
  'தாமரை', 'கல்வி', 'அகரம்', 'கண்ணன்', 'அம்மா', 'அப்பா', 'தம்பி', 'செல்வம்', 'பள்ளி', 'நாடு',
  'வீடு', 'காடு', 'தோட்டம்', 'வானம்', 'பூமி', 'நீதி', 'நன்மை', 'உண்மை', 'பாடல்', 'ஆடல்',
  'பேச்சு', 'பாட்டு', 'வாழ்க', 'வெற்றி', 'வீரம்', 'காலம்', 'அழகு', 'மனமே', 'உலகம்', 'நிலமே',
  'கனவு', 'நினைவு', 'பணமே', 'அறமே', 'தவமே', 'குணமே', 'சினமே', 'மரமே', 'வழியே', 'மொழியே',
  'நெறிதான்', 'உயிரோ', 'கனலோ', 'புயலோ', 'அலையோ', 'மலரோ', 'பேரழகு', 'வான்மழை', 'கார்முகில்', 'செம்மொழி',
  'தீமை', 'பொய்மை', 'மெய்மை', 'நேர்மை', 'பண்பு', 'அன்பு', 'அறிவு', 'நெறி',
  'மலர்', 'மலை', 'கனி', 'நதி', 'வழி', 'மொழி', 'தமிழ்', 'தலை', 'மனை', 'மழை', 'குடை',
  'நிலா', 'சிலை', 'நடை', 'கிளி', 'குரல்', 'கடல்', 'நகர்', 'கமல்', 'மனம்', 'கிளை',
};

const _extraPool = [
  'தா', 'பூ', 'தீ', 'கூ', 'தே', 'மா', 'யா', 'வா', 'நாள்', 'கால்', 'தேர்', 'வேர்',
  'கல்', 'மண்', 'பல்', 'வில்', 'சொல்', 'புல்', 'கண்', 'பண்', 'மகிழ்', 'பசு', 'பலா',
  'மழை', 'குடை', 'நிலா', 'மனை', 'தமிழ்', 'சிலை', 'நடை', 'கிளி', 'குரல்', 'மலர்',
  'கடல்', 'நகர்', 'கமல்', 'மனம்', 'தலை', 'கிளை', 'மலை', 'கனி', 'நதி', 'வழி', 'மொழி',
];

class _PoolItem {
  _PoolItem(this.id, this.text);
  final String id;
  final String text;
  bool used = false;
}

class _Row {
  _Row(this.target, this.formula) : boxes = List.generate(formula.length, (_) => <String>[]);
  final String target;
  final List<String> formula;
  final List<List<String>> boxes;
  bool correct = false;
  bool error = false;
  String message = '';
  String? matched;
}

/// `app-activity-word-builder`: rebuild each word from its asai pieces, with
/// ல/ள/ழ, ர/ற, ந/ண/ன look-alikes mixed into the pool.
class WordBuilderActivity extends ActivityWidget {
  const WordBuilderActivity({super.key, required super.activity, required super.onAnswered});

  @override
  State<WordBuilderActivity> createState() => _WordBuilderActivityState();
}

class _WordBuilderActivityState extends State<WordBuilderActivity> {
  final _rng = math.Random();
  List<_Row> _rows = [];
  List<_PoolItem> _pool = [];
  List<String> _targets = [];
  _PoolItem? _selected;
  bool _allCorrect = false;

  @override
  void initState() {
    super.initState();
    _init();
  }

  void _init() {
    final words = stripHtml(str(widget.activity['text'])).split(',').map((w) => w.trim()).where((w) => w.isNotEmpty).toList();
    _targets = words;
    final rows = <_Row>[];
    final pool = <_PoolItem>[];
    var counter = 0;
    for (final word in words) {
      final asais = TamilNlp.identifyAsai(word);
      rows.add(_Row(word, asais.map((a) => a.type).toList()));
      for (final asai in asais) {
        pool.add(_PoolItem('correct-${counter++}', asai.text));
        final letters = TamilNlp.splitTamilLetters(asai.text);
        for (var i = 0; i < letters.length; i++) {
          final alts = tamilConfusables[letters[i]];
          if (alts != null) {
            final modified = [...letters]..[i] = alts[_rng.nextInt(alts.length)];
            final dist = modified.join();
            if (dist != asai.text) pool.add(_PoolItem('distractor-${counter++}', dist));
            break;
          }
        }
      }
    }
    var extra = 0;
    while (pool.length < 7 && extra < _extraPool.length) {
      final c = _extraPool[extra++];
      if (!pool.any((p) => p.text == c)) pool.add(_PoolItem('extra-distractor-${counter++}', c));
    }
    _rows = rows;
    _pool = shuffled(pool);
    _selected = null;
    _allCorrect = false;
  }

  void _returnToPool(String text) {
    final p = _pool.where((l) => l.text == text && l.used).firstOrNull;
    p?.used = false;
  }

  void _place(_PoolItem item, int r, int b) {
    if (item.used) return;
    setState(() {
      final box = _rows[r].boxes[b];
      if (box.isNotEmpty) _returnToPool(box.first);
      box
        ..clear()
        ..add(item.text);
      _rows[r]
        ..message = ''
        ..error = false;
      item.used = true;
    });
    if (_rows[r].boxes.every((x) => x.isNotEmpty)) _validate(r);
  }

  void _tapBox(int r, int b) {
    if (_rows[r].correct || _allCorrect) return;
    final s = _selected;
    if (s != null) {
      _place(s, r, b);
      setState(() => _selected = null);
    }
  }

  void _removeFromBox(int r, int b, int i) {
    final row = _rows[r];
    if (row.correct || _allCorrect) return;
    setState(() {
      final t = row.boxes[b].removeAt(i);
      row
        ..message = ''
        ..error = false;
      _returnToPool(t);
    });
  }

  void _clearRow(int r) {
    final row = _rows[r];
    if (row.correct || _allCorrect) return;
    setState(() {
      for (final box in row.boxes) {
        for (final t in box) {
          _returnToPool(t);
        }
        box.clear();
      }
      row
        ..message = ''
        ..error = false;
    });
  }

  void _setRow(int r, {required bool ok, required String message, String? matched}) {
    setState(() {
      _rows[r]
        ..correct = ok
        ..error = !ok
        ..message = message;
      if (matched != null) _rows[r].matched = matched;
    });
  }

  void _validate(int r) {
    final row = _rows[r];
    final userSyl = row.boxes.map((b) => b.join()).toList();
    final userWord = userSyl.join();
    final candidates = _targets.where((w) => TamilNlp.identifyAsai(w).length == row.boxes.length).toList();
    final already = [for (final (i, x) in _rows.indexed) if (x.correct && i != r && x.matched != null) x.matched!];

    String? exact = candidates.where((w) {
      if (w != userWord) return false;
      final target = TamilNlp.identifyAsai(w).map((a) => a.text).toList();
      return userSyl.indexed.every((e) => e.$2 == target[e.$1]);
    }).firstOrNull;

    if (exact == null) {
      final userFormula = TamilNlp.identifyAsai(userWord).map((a) => a.type).join(' + ');
      if (userFormula == row.formula.join(' + ') && _validWords.contains(userWord)) exact = userWord;
    }

    if (exact != null) {
      if (already.contains(exact)) {
        _setRow(r, ok: false, message: "'$exact' என்ற சொல் ஏற்கனவே மற்றொரு சவாலில் பயன்படுத்தப்பட்டுள்ளது!");
        return;
      }
      _setRow(r, ok: true, message: 'சரியான விடை! 🎉', matched: exact);
      if (_rows.every((x) => x.correct)) {
        setState(() => _allCorrect = true);
        widget.onAnswered({'isCorrect': true, 'answer': _rows.map((x) => x.matched ?? x.target).join(', ')});
      }
      return;
    }

    final boundary = candidates.where((w) => w == userWord).firstOrNull;
    if (boundary != null) {
      final parts = TamilNlp.identifyAsai(boundary).map((a) => "'${a.text}' (${a.type})").join(' + ');
      _setRow(r, ok: false, message: "அசைப் பிரிப்புத் தவறு! '$boundary' என்ற சொல்லை $parts என பிரிக்க வேண்டும்.");
      return;
    }

    for (final target in candidates) {
      if (already.contains(target)) continue;
      final t = TamilNlp.splitTamilLetters(target);
      final u = TamilNlp.splitTamilLetters(userWord);
      if (t.length != u.length) continue;
      for (var i = 0; i < t.length; i++) {
        if (t[i] != u[i] && (tamilConfusables[t[i]]?.contains(u[i]) ?? false)) {
          _setRow(r, ok: false, message: "எழுத்துப்பிழை! '$target' என்ற சொல்லிற்கு '${t[i]}' தான் வரவேண்டும், '${u[i]}' அல்ல.");
          return;
        }
      }
    }

    _setRow(r, ok: false, message: "தவறு! இது சரியான வார்த்தை அல்ல. '${row.target}' போன்ற சொல்லை உருவாக்க முயற்சி செய்யுங்கள்.");
  }

  @override
  Widget build(BuildContext context) {
    final a = widget.activity;
    return Container(
      margin: const EdgeInsets.only(bottom: 24),
      padding: const EdgeInsets.all(24),
      decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(16), boxShadow: shadowSm),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: [
          Column(
            children: [
              Container(
                padding: const EdgeInsets.all(16),
                decoration: const BoxDecoration(color: Bs.primarySubtle, shape: BoxShape.circle, boxShadow: shadowSm),
                child: const Icon(Icons.extension, color: Bs.primary, size: 28),
              ),
              const SizedBox(height: 8),
              const Text('சொல் உருவாக்குபவர் (Word Builder)', textAlign: TextAlign.center, style: TextStyle(fontSize: 20, fontWeight: FontWeight.w800, color: Bs.dark)),
              const SizedBox(height: 4),
              Text(
                stripHtml(str(a['question'], 'சரியான அசை வாய்பாடுகளுக்கு ஏற்ப சொல்லைக் கட்டியெழுப்புங்கள்:')),
                textAlign: TextAlign.center,
                style: const TextStyle(color: Bs.secondary, fontSize: 13.6),
              ),
            ],
          ),
          const SizedBox(height: 24),
          for (final (r, row) in _rows.indexed) Padding(padding: const EdgeInsets.only(bottom: 24), child: _row(r, row)),
          Container(
            padding: const EdgeInsets.all(16),
            margin: const EdgeInsets.only(bottom: 24),
            decoration: BoxDecoration(color: Bs.light, borderRadius: BorderRadius.circular(16)),
            child: Column(
              children: [
                const Text('எழுத்துக்கள் குவியல் (Letter Pool)', style: TextStyle(fontWeight: FontWeight.w800, color: Bs.dark, fontSize: 16)),
                const SizedBox(height: 4),
                const Text('இழுத்து விடவும் (Drag & Drop) அல்லது தேர்ந்தெடுத்து பெட்டியை சொடுக்கவும்',
                    textAlign: TextAlign.center, style: TextStyle(color: Bs.muted, fontSize: 12.8)),
                const SizedBox(height: 16),
                Wrap(alignment: WrapAlignment.center, spacing: 8, runSpacing: 8, children: [for (final p in _pool) _poolBubble(p)]),
              ],
            ),
          ),
          Container(
            padding: const EdgeInsets.only(top: 16),
            decoration: const BoxDecoration(border: Border(top: BorderSide(color: Bs.border))),
            child: Wrap(
              alignment: WrapAlignment.spaceBetween,
              crossAxisAlignment: WrapCrossAlignment.center,
              runSpacing: 12,
              children: [
                OutlinedButton.icon(
                  onPressed: () => setState(_init),
                  style: OutlinedButton.styleFrom(foregroundColor: Bs.secondary, side: const BorderSide(color: Bs.secondary), shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8))),
                  icon: const Icon(Icons.replay, size: 18),
                  label: const Text('மறுதொடக்கம் (Reset)', style: TextStyle(fontWeight: FontWeight.w800)),
                ),
                if (_allCorrect)
                  const FadeIn(
                    child: Row(mainAxisSize: MainAxisSize.min, children: [
                      Icon(Icons.verified, color: Bs.success, size: 28),
                      SizedBox(width: 8),
                      Text('அனைத்தும் சரி! அருமை! 🌟', style: TextStyle(color: Bs.success, fontWeight: FontWeight.w800, fontSize: 18)),
                    ]),
                  ),
              ],
            ),
          ),
          if (_allCorrect && str(a['explanation']).isNotEmpty)
            FadeIn(
              child: Container(
                margin: const EdgeInsets.only(top: 24),
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(color: Bs.primarySubtle, borderRadius: BorderRadius.circular(8), border: Border.all(color: const Color(0xFF9EC5FE))),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Row(children: [
                      Icon(Icons.info, color: Color(0xFF052C65), size: 16),
                      SizedBox(width: 8),
                      Text('விளக்கம் (Explanation):', style: TextStyle(fontWeight: FontWeight.w800, color: Color(0xFF052C65))),
                    ]),
                    const SizedBox(height: 8),
                    HtmlView(str(a['explanation']), style: const TextStyle(fontSize: 13.6, color: Color(0xFF052C65))),
                  ],
                ),
              ),
            ),
        ],
      ),
    );
  }

  Widget _row(int r, _Row row) {
    final bg = row.correct ? const Color(0xFFF0FDF4) : (row.error ? const Color(0xFFFEF2F2) : const Color(0xFFF8FAFC));
    final border = row.correct ? const Color(0xFF86EFAC) : (row.error ? const Color(0xFFFCA5A5) : const Color(0xFFE2E8F0));
    const plus = Text('+', style: TextStyle(color: Color(0xFF64748B), fontWeight: FontWeight.w800, fontSize: 22));

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(color: bg, borderRadius: BorderRadius.circular(18), border: Border.all(color: border, width: 1.5)),
      child: Column(
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                decoration: BoxDecoration(color: Bs.primarySubtle, borderRadius: BorderRadius.circular(999)),
                child: Text('சவால் ${r + 1}', style: const TextStyle(color: Bs.primary, fontWeight: FontWeight.w800, fontSize: 14)),
              ),
              const Spacer(),
              if (!row.correct)
                GestureDetector(
                  onTap: () => _clearRow(r),
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 4),
                    decoration: BoxDecoration(
                      color: const Color(0xFFFEF2F2),
                      borderRadius: BorderRadius.circular(20),
                      border: Border.all(color: const Color(0xFFFCA5A5), width: 1.5),
                    ),
                    child: const Row(mainAxisSize: MainAxisSize.min, children: [
                      Icon(Icons.replay, color: Color(0xFFDC2626), size: 14),
                      SizedBox(width: 4),
                      Text('அழிக்க', style: TextStyle(color: Color(0xFFDC2626), fontWeight: FontWeight.w800, fontSize: 13.6)),
                    ]),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 16),
          Wrap(
            alignment: WrapAlignment.center,
            crossAxisAlignment: WrapCrossAlignment.center,
            spacing: 12,
            runSpacing: 12,
            children: [
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  for (final (i, t) in row.formula.indexed) ...[
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                      decoration: BoxDecoration(
                        color: const Color(0xFFEFF6FF),
                        borderRadius: BorderRadius.circular(8),
                        border: Border.all(color: const Color(0xFFBFDBFE), width: 2),
                      ),
                      child: Text(t, style: const TextStyle(color: Color(0xFF1D4ED8), fontWeight: FontWeight.w900, fontSize: 16.8)),
                    ),
                    if (i < row.formula.length - 1) const Padding(padding: EdgeInsets.symmetric(horizontal: 6), child: plus),
                  ],
                  const Padding(padding: EdgeInsets.only(left: 6), child: Text('=', style: TextStyle(color: Color(0xFF334155), fontWeight: FontWeight.w900, fontSize: 26))),
                ],
              ),
              Wrap(
                crossAxisAlignment: WrapCrossAlignment.center,
                spacing: 8,
                runSpacing: 8,
                children: [
                  for (final (b, box) in row.boxes.indexed) ...[
                    _box(r, b, row, box),
                    if (b < row.boxes.length - 1) plus,
                  ],
                ],
              ),
            ],
          ),
          if (row.message.isNotEmpty)
            FadeIn(
              child: Padding(
                padding: const EdgeInsets.only(top: 16),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Icon(row.correct ? Icons.check_circle : Icons.warning, color: row.correct ? Bs.success : Bs.danger),
                    const SizedBox(width: 8),
                    Flexible(
                      child: Text(row.message,
                          textAlign: TextAlign.center, style: TextStyle(color: row.correct ? Bs.success : Bs.danger, fontWeight: FontWeight.w800, fontSize: 13.6)),
                    ),
                  ],
                ),
              ),
            ),
        ],
      ),
    );
  }

  Widget _box(int r, int b, _Row row, List<String> box) {
    final empty = box.isEmpty;
    final targeting = _selected != null && empty;
    return DragTarget<_PoolItem>(
      onWillAcceptWithDetails: (_) => !row.correct && !_allCorrect,
      onAcceptWithDetails: (d) => _place(d.data, r, b),
      builder: (_, cands, _) {
        final hot = targeting || (cands.isNotEmpty && empty);
        return GestureDetector(
          onTap: () => _tapBox(r, b),
          child: AnimatedScale(
            scale: hot ? 1.04 : 1,
            duration: const Duration(milliseconds: 200),
            child: Container(
              constraints: const BoxConstraints(minWidth: 96),
              height: 52,
              padding: const EdgeInsets.symmetric(horizontal: 16),
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: row.correct ? const Color(0xFFF0FDF4) : (hot ? const Color(0xFFE0E7FF) : Colors.white),
                borderRadius: BorderRadius.circular(8),
                border: Border.all(color: row.correct ? const Color(0xFF86EFAC) : (hot ? const Color(0xFF6366F1) : const Color(0xFFCBD5E1)), width: 2.5),
                boxShadow: hot ? const [BoxShadow(color: Color(0x406366F1), spreadRadius: 3)] : null,
              ),
              child: empty
                  ? Text(row.formula[b], style: const TextStyle(color: Bs.secondary, fontWeight: FontWeight.w700, fontSize: 13.6, fontFamily: 'monospace'))
                  : Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        for (final (i, t) in box.indexed)
                          PopIn(
                            from: 0.5,
                            duration: const Duration(milliseconds: 250),
                            child: GestureDetector(
                              onTap: () => _removeFromBox(r, b, i),
                              child: Container(
                                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                                decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(6), border: Border.all(color: const Color(0xFFC4C8CB))),
                                child: Text(t, style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 16, color: Bs.dark)),
                              ),
                            ),
                          ),
                      ],
                    ),
            ),
          ),
        );
      },
    );
  }

  Widget _poolBubble(_PoolItem p) {
    final selected = _selected?.id == p.id;
    final bubble = AnimatedContainer(
      duration: const Duration(milliseconds: 200),
      constraints: const BoxConstraints(minWidth: 54),
      height: 54,
      padding: const EdgeInsets.symmetric(horizontal: 12),
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: selected ? const Color(0xFFE0E7FF) : Colors.white,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: selected ? const Color(0xFF6366F1) : Bs.border, width: selected ? 2 : 1),
        boxShadow: selected ? const [BoxShadow(color: Color(0x406366F1), spreadRadius: 3)] : shadowSm,
      ),
      child: Text(p.text, style: TextStyle(fontWeight: FontWeight.w800, fontSize: 19, color: selected ? const Color(0xFF4338CA) : Bs.dark)),
    );
    final view = Opacity(opacity: p.used ? 0.3 : 1, child: bubble);
    if (p.used || _allCorrect) return view;
    return Draggable<_PoolItem>(
      data: p,
      feedback: Material(color: Colors.transparent, child: bubble),
      childWhenDragging: Opacity(opacity: 0.3, child: bubble),
      child: GestureDetector(onTap: () => setState(() => _selected = selected ? null : p), child: view),
    );
  }
}

