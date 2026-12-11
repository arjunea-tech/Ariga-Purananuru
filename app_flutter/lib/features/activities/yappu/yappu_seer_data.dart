import '../../../core/utils/json.dart';

const neer = 'நேர்';
const nirai = 'நிரை';

class Seer {
  const Seer(this.name, this.pattern, this.mnemonic, this.fruit);

  final String name;
  final List<String> pattern;
  final String mnemonic;
  final String fruit;

  factory Seer.fromJson(Map<String, dynamic> j) =>
      Seer(str(j['name']), asList(j['pattern']).map((e) => str(e)).toList(), str(j['mnemonic']), str(j['fruit']));
}

const seers2 = [
  Seer('தேமா', [neer, neer], 'தே=நேர், மா=நேர்', '🥭'),
  Seer('புளிமா', [nirai, neer], 'புளி=நிரை, மா=நேர்', '🍋'),
  Seer('கூவிளம்', [neer, nirai], 'கூ=நேர், விளம்=நிரை', '🍈'),
  Seer('கருவிளம்', [nirai, nirai], 'கரு=நிரை, விளம்=நிரை', '🫐'),
];

const seers3 = [
  Seer('தேமாங்காய்', [neer, neer, neer], 'நேர் நேர் நேர்', '🥭'),
  Seer('புளிமாங்காய்', [nirai, neer, neer], 'நிரை நேர் நேர்', '🍋'),
  Seer('கூவிளங்காய்', [neer, nirai, neer], 'நேர் நிரை நேர்', '🍈'),
  Seer('கருவிளங்காய்', [nirai, nirai, neer], 'நிரை நிரை நேர்', '🫐'),
  Seer('தேமாங்கனி', [neer, neer, nirai], 'நேர் நேர் நிரை', '🥭'),
  Seer('புளிமாங்கனி', [nirai, neer, nirai], 'நிரை நேர் நிரை', '🍋'),
  Seer('கூவிளங்கனி', [neer, nirai, nirai], 'நேர் நிரை நிரை', '🍈'),
  Seer('கருவிளங்கனி', [nirai, nirai, nirai], 'நிரை நிரை நிரை', '🫐'),
];

/// `getSeersData`: seers from `activity.text_content`, else the defaults.
({List<Seer> seers2, List<Seer> seers3, List<Seer> all}) seersData(Map<String, dynamic> activity) {
  var s2 = seers2;
  var s3 = seers3;
  final raw = activity['text_content'];
  final parsed = raw is String ? tryDecode(raw) : raw;
  if (parsed is Map) {
    final p2 = asMapList(parsed['seers_2']);
    final p3 = asMapList(parsed['seers_3']);
    if (p2.isNotEmpty) s2 = p2.map(Seer.fromJson).toList();
    if (p3.isNotEmpty) s3 = p3.map(Seer.fromJson).toList();
  }
  return (seers2: s2, seers3: s3, all: [...s2, ...s3]);
}

/// Level 2 → 2-asai seers, 3 → 3-asai seers, anything else → all.
List<Seer> seerPool(Map<String, dynamic> activity, int level) {
  final d = seersData(activity);
  return level == 2 ? d.seers2 : (level == 3 ? d.seers3 : d.all);
}

int seerLevel(Map<String, dynamic> activity) {
  final raw = activity['level'];
  if (raw == null || raw == '') return 2;
  return asIntOrNull(raw) ?? 2;
}

/// Words for one seer from the `/yappu-seer-words` bank.
List<({String word, String hint})> seerWords(Map<String, dynamic> bank, String seer) =>
    asMapList(bank[seer]).map((w) => (word: str(w['word']), hint: str(w['hint']))).toList();
