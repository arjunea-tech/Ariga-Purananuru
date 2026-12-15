/// Tamil prosody (யாப்பு) analysis, ported line for line from the Angular
/// `TamilNLPService`. Dart strings index UTF-16 code units like JavaScript
/// strings, and all Tamil letters are in the BMP, so the indexing matches.
library;

class AsaiGroup {
  const AsaiGroup(this.text, this.type);

  final String text;

  /// 'நேர்' or 'நிரை' (or a seer name for the last word of a kural).
  final String type;
}

class WordAnalysis {
  const WordAnalysis({
    required this.word,
    required this.asaiGroups,
    required this.asaiTypes,
    required this.asaiText,
    required this.seerPattern,
    required this.asaiTypeText,
  });

  final String word;
  final List<AsaiGroup> asaiGroups;
  final List<String> asaiTypes;
  final String asaiText; // e.g. "அகழ்/வா/ரைத்"
  final String seerPattern; // e.g. "புளிமாங்காய்"
  final String asaiTypeText; // e.g. "நிரை நேர் நேர்"
}

class ThalaiAnalysis {
  const ThalaiAnalysis({
    required this.firstWord,
    required this.secondWord,
    required this.firstSeer,
    required this.firstSeerType,
    required this.secondWordFirstAsai,
    required this.thalaiType,
  });

  final String firstWord;
  final String secondWord;
  final String firstSeer;
  final String firstSeerType;
  final String secondWordFirstAsai;
  final String thalaiType;
}

class SeiyulAnalysis {
  const SeiyulAnalysis({required this.wordAnalysis, required this.thalaiAnalysis, this.error});

  final List<WordAnalysis> wordAnalysis;
  final List<ThalaiAnalysis> thalaiAnalysis;
  final String? error;
}

class TamilNlp {
  TamilNlp._();

  static const meiLetters = ['க்', 'ங்', 'ச்', 'ஞ்', 'ட்', 'ண்', 'த்', 'ந்', 'ப்', 'ம்', 'ய்', 'ர்', 'ல்', 'வ்', 'ழ்', 'ள்', 'ற்', 'ன்'];
  static const nedilLetters = ['ஆ', 'ஈ', 'ஊ', 'ஏ', 'ஐ', 'ஓ', 'ஔ'];
  static const nedilCombinations = ['ா', 'ீ', 'ூ', 'ே', 'ை', 'ோ', 'ௌ'];
  static const _modifiers = ['்', 'ா', 'ி', 'ீ', 'ு', 'ூ', 'ெ', 'ே', 'ை', 'ொ', 'ோ', 'ௌ'];

  static List<String> splitTamilLetters(String str) {
    final letters = <String>[];
    var i = 0;
    while (i < str.length) {
      if (i + 1 < str.length && _modifiers.contains(str[i + 1])) {
        letters.add(str.substring(i, i + 2));
        i += 2;
        continue;
      }
      letters.add(str[i]);
      i += 1;
    }
    return letters;
  }

  static int getMathirai(String letter) {
    if (letter == 'ஃ') return 0; // ஆய்தம் → 1/2 மாத்திரை
    if (meiLetters.contains(letter) || letter.contains('்')) return 0;
    if (nedilLetters.contains(letter)) return 2;
    for (final combo in nedilCombinations) {
      if (letter.contains(combo)) return 2;
    }
    return 1;
  }

  static List<AsaiGroup> identifyAsai(String word) {
    final letters = splitTamilLetters(word);
    final m = letters.map(getMathirai).toList();
    final groups = <AsaiGroup>[];
    String join(int from, int to) => letters.sublist(from, to).join();
    bool kurilOrNedil(int v) => v == 1 || v == 2;
    var i = 0;

    while (i < letters.length) {
      final curr = m[i];
      if (curr == 2) {
        if (i + 2 < letters.length && m[i + 1] == 0 && m[i + 2] == 0) {
          groups.add(AsaiGroup(join(i, i + 3), 'நேர்'));
          i += 3;
        } else if (i + 1 < letters.length && m[i + 1] == 0) {
          groups.add(AsaiGroup(join(i, i + 2), 'நேர்'));
          i += 2;
        } else {
          groups.add(AsaiGroup(letters[i], 'நேர்'));
          i += 1;
        }
      } else if (curr == 1) {
        if (i + 3 < letters.length && kurilOrNedil(m[i + 1]) && m[i + 2] == 0 && m[i + 3] == 0) {
          groups.add(AsaiGroup(join(i, i + 4), 'நிரை'));
          i += 4;
          continue;
        }
        if (i + 2 < letters.length && kurilOrNedil(m[i + 1]) && m[i + 2] == 0) {
          groups.add(AsaiGroup(join(i, i + 3), 'நிரை'));
          i += 3;
          continue;
        }
        if (i + 1 < letters.length && kurilOrNedil(m[i + 1])) {
          groups.add(AsaiGroup(join(i, i + 2), 'நிரை'));
          i += 2;
          continue;
        }
        if (i + 2 < letters.length && m[i + 1] == 0 && m[i + 2] == 0) {
          groups.add(AsaiGroup(join(i, i + 3), 'நேர்'));
          i += 3;
        } else if (i + 1 < letters.length && m[i + 1] == 0) {
          groups.add(AsaiGroup(join(i, i + 2), 'நேர்'));
          i += 2;
        } else {
          groups.add(AsaiGroup(letters[i], 'நேர்'));
          i += 1;
        }
      } else {
        if (i + 1 < letters.length) {
          groups.add(AsaiGroup(join(i, i + 2), 'நேர்'));
          i += 2;
        } else {
          groups.add(AsaiGroup(letters[i], 'நேர்'));
          i += 1;
        }
      }
    }
    return groups;
  }

  static List<String> splitTamilWordIntoSyllables(String word) => identifyAsai(word).map((a) => a.text).toList();

  static String classifySyllable(String syllable) {
    final groups = identifyAsai(syllable);
    return groups.isNotEmpty ? groups.first.type : 'நேர்';
  }

  static const _seerRules = <String, String>{
    'நேர்': 'நாள்',
    'நிரை': 'மலர்',
    'நேர்பு': 'காசு',
    'நிரைபு': 'பிறப்பு',
    'நேர்,நேர்': 'தேமா',
    'நிரை,நேர்': 'புளிமா',
    'நேர்,நிரை': 'கூவிளம்',
    'நிரை,நிரை': 'கருவிளம்',
    'நேர்,நேர்,நேர்': 'தேமாங்காய்',
    'நிரை,நேர்,நேர்': 'புளிமாங்காய்',
    'நிரை,நிரை,நேர்': 'கருவிளங்காய்',
    'நேர்,நிரை,நேர்': 'கூவிளங்காய்',
    'நேர்,நேர்,நிரை': 'தேமாங்கனி',
    'நிரை,நேர்,நிரை': 'புளிமாங்கனி',
    'நிரை,நிரை,நிரை': 'கருவிளங்கனி',
    'நேர்,நிரை,நிரை': 'கூவிளங்கனி',
    'நேர்,நேர்,நேர்,நேர்': 'தேமாந்தண்பூ',
    'நிரை,நேர்,நேர்,நேர்': 'புளிமாந்தண்பூ',
    'நிரை,நிரை,நேர்,நேர்': 'கருவிளந்தண்பூ',
    'நேர்,நிரை,நேர்,நேர்': 'கூவிளந்தண்பூ',
    'நேர்,நேர்,நேர்,நிரை': 'தேமாந்தண்ணிழல்',
    'நிரை,நேர்,நேர்,நிரை': 'புளிமாந்தண்ணிழல்',
    'நிரை,நிரை,நேர்,நிரை': 'கருவிளந்தண்ணிழல்',
    'நேர்,நிரை,நேர்,நிரை': 'கூவிளந்தண்ணிழல்',
    'நேர்,நேர்,நிரை,நேர்': 'தேமாநறும்பூ',
    'நிரை,நேர்,நிரை,நேர்': 'புளிமாநறும்பூ',
    'நிரை,நிரை,நிரை,நேர்': 'கருவிளநறும்பூ',
    'நேர்,நிரை,நிரை,நேர்': 'கூவிளநறும்பூ',
    'நேர்,நேர்,நிரை,நிரை': 'தேமாநறுநிழல்',
    'நிரை,நேர்,நிரை,நிரை': 'புளிமாநறுநிழல்',
    'நிரை,நிரை,நிரை,நிரை': 'கருவிளநறுநிழல்',
    'நேர்,நிரை,நிரை,நிரை': 'கூவிளநறுநிழல்',
  };

  static String validateSeerPattern(List<String> asaiTypes) => _seerRules[asaiTypes.join(',')] ?? 'Unknown';

  static String identifySeerTypeForThalai(String seerName) {
    if (seerName.isEmpty || seerName == 'Unknown') return 'unknown';
    if (seerName.contains('காய்')) return 'காய்';
    if (seerName == 'தேமா' || seerName == 'புளிமா' || seerName.contains('மா')) return 'மா';
    if (seerName.contains('விளம்')) return 'விளம்';
    if (seerName.contains('கனி')) return 'கனி';
    if (seerName == 'மலர்') return 'நிரை';
    if (seerName == 'நாள்') return 'நேர்';
    return 'unknown';
  }

  static String identifyThalai(String firstSeerType, String secondSeerFirstAsai) {
    if (firstSeerType.isEmpty || secondSeerFirstAsai.isEmpty) return 'Unknown';
    final isNer = secondSeerFirstAsai == 'நேர்';
    final isNirai = secondSeerFirstAsai == 'நிரை';
    if (firstSeerType == 'காய்' && isNer) return 'வெண்சீர் வெண்டளை';
    if (firstSeerType == 'மா' && isNirai) return 'இயற்சீர் வெண்டளை';
    if (firstSeerType == 'மா' && isNer) return 'நேரொன்று ஆசிரியத்தளை';
    if (firstSeerType == 'விளம்' && isNirai) return 'நிரையொன்று ஆசிரியத்தளை';
    if (firstSeerType == 'விளம்' && isNer) return 'இயற்சீர் வெண்டளை';
    if (firstSeerType == 'காய்' && isNirai) return 'கலித்தளை';
    if (firstSeerType == 'கனி' && isNer) return 'ஒன்றாத வஞ்சித்தளை';
    if (firstSeerType == 'கனி' && isNirai) return 'ஒன்றிய வஞ்சித்தளை';
    return 'Unknown';
  }

  static SeiyulAnalysis analyzeSeiyulLine(String line) {
    final words = line.replaceAll('\n', ' ').trim().split(RegExp(r'\s+')).where((w) => w.isNotEmpty).toList();
    if (words.isEmpty) {
      return const SeiyulAnalysis(wordAnalysis: [], thalaiAnalysis: [], error: 'No words to analyze');
    }

    final wordAnalysis = <WordAnalysis>[];
    final seerNames = <String>[];

    for (var i = 0; i < words.length; i++) {
      final word = words[i];
      var groups = identifyAsai(word);
      var types = groups.map((a) => a.type).toList();
      var asaiText = groups.map((a) => a.text).join('/');
      var seer = validateSeerPattern(types);

      // Special handling for the last word of a Thirukkural (7 words).
      if (words.length == 7 && i == 6) {
        if (types.length == 1) {
          if (types[0] == 'நேர்') seer = 'நாள்';
          if (types[0] == 'நிரை') seer = 'மலர்';
        } else if (types.length >= 2) {
          if (types[0] == 'நேர்') seer = 'காசு';
          if (types[0] == 'நிரை') seer = 'பிறப்பு';
        }
        groups = [AsaiGroup(word, seer)];
        types = [seer];
        asaiText = word;
      }

      wordAnalysis.add(WordAnalysis(
        word: word,
        asaiGroups: groups,
        asaiTypes: types,
        asaiText: asaiText,
        seerPattern: seer,
        asaiTypeText: types.join(' '),
      ));
      seerNames.add(seer != 'Unknown' ? seer : '');
    }

    final thalai = <ThalaiAnalysis>[];
    for (var i = 0; i < words.length - 1; i++) {
      final firstSeer = seerNames[i];
      final firstSeerType = identifySeerTypeForThalai(firstSeer);
      final next = wordAnalysis[i + 1].asaiGroups;
      final secondFirstAsai = next.isNotEmpty ? next.first.type : '';
      if (firstSeer.isNotEmpty && secondFirstAsai.isNotEmpty) {
        thalai.add(ThalaiAnalysis(
          firstWord: words[i],
          secondWord: words[i + 1],
          firstSeer: firstSeer,
          firstSeerType: firstSeerType,
          secondWordFirstAsai: secondFirstAsai,
          thalaiType: identifyThalai(firstSeerType, secondFirstAsai),
        ));
      }
    }
    return SeiyulAnalysis(wordAnalysis: wordAnalysis, thalaiAnalysis: thalai);
  }
}
