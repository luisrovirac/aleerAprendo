import 'models.dart';

const _vowels = 'aeiouáéíóúü';
const _strong = 'aeoáéóíú'; // las débiles acentuadas rompen el diptongo
const _accents = {
  'á': 'a', 'é': 'e', 'í': 'i', 'ó': 'o', 'ú': 'u', 'ü': 'u', //
};

class _Unit {
  final String text;
  final bool vowel;
  _Unit(this.text, this.vowel);
  String get lc => text.toLowerCase();
}

/// Separa una palabra española en sílabas: "viento" -> [vien, to].
List<String> syllabify(String word) {
  final w = word.trim();
  if (w.isEmpty) return [];
  final lc = w.toLowerCase();
  final units = <_Unit>[];
  for (var i = 0; i < w.length; i++) {
    final c = lc[i];
    final next = i + 1 < w.length ? lc[i + 1] : '';
    final next2 = i + 2 < w.length ? lc[i + 2] : '';
    final two = c + next;
    if (two == 'ch' || two == 'll' || two == 'rr' || two == 'qu') {
      units.add(_Unit(w.substring(i, i + 2), false));
      i++;
    } else if (two == 'gu' && next2.isNotEmpty && 'eiéí'.contains(next2)) {
      units.add(_Unit(w.substring(i, i + 2), false));
      i++;
    } else if (c == 'y') {
      // "y" final o sola actúa como vocal débil (rey, muy, y).
      units.add(_Unit(w[i], i == w.length - 1));
    } else {
      units.add(_Unit(w[i], _vowels.contains(c)));
    }
  }
  if (!units.any((u) => u.vowel)) return [w];

  // Cada elemento: lista de índices de unidades que forman el núcleo vocálico.
  final nuclei = <List<int>>[];
  for (var i = 0; i < units.length; i++) {
    if (!units[i].vowel) continue;
    final prevIsVowel = i > 0 && units[i - 1].vowel;
    final hiatus =
        prevIsVowel &&
        _strong.contains(units[i - 1].lc) &&
        _strong.contains(units[i].lc);
    if (prevIsVowel && !hiatus) {
      nuclei.last.add(i);
    } else {
      nuclei.add([i]);
    }
  }

  bool inseparable(_Unit a, _Unit b) {
    if (a.text.length != 1 || b.text.length != 1) return false;
    if (b.lc == 'l') return 'pbfcgk'.contains(a.lc);
    if (b.lc == 'r') return 'pbfcgktd'.contains(a.lc);
    return false;
  }

  final result = <String>[];
  var start = 0;
  for (var n = 0; n < nuclei.length; n++) {
    int end; // índice exclusivo de la última unidad de esta sílaba
    if (n == nuclei.length - 1) {
      end = units.length;
    } else {
      final cStart = nuclei[n].last + 1;
      final cEnd = nuclei[n + 1].first;
      final count = cEnd - cStart;
      int stay;
      if (count <= 1) {
        stay = 0;
      } else if (count == 2) {
        stay = inseparable(units[cStart], units[cStart + 1]) ? 0 : 1;
      } else if (count == 3) {
        stay = inseparable(units[cStart + 1], units[cStart + 2]) ? 1 : 2;
      } else {
        stay = count - 2;
      }
      end = cStart + stay;
    }
    result.add(units.sublist(start, end).map((u) => u.text).join());
    start = end;
  }
  return result;
}

/// Aplica la configuración de mayúsculas/minúsculas a una sílaba.
String applyCase(String s, LetterCase c, {bool first = true}) {
  switch (c) {
    case LetterCase.upper:
      return s.toUpperCase();
    case LetterCase.lower:
      return s.toLowerCase();
    case LetterCase.capitalized:
      final l = s.toLowerCase();
      if (!first || l.isEmpty) return l;
      return l[0].toUpperCase() + l.substring(1);
  }
}

String _plain(String s) {
  final b = StringBuffer();
  for (final ch in s.toLowerCase().split('')) {
    final c = _accents[ch] ?? ch;
    if (RegExp(r'[a-zñ ]').hasMatch(c)) b.write(c);
  }
  return b.toString();
}

/// Forma fonética aproximada: iguala b/v, c/k/q, z/s, ll/y y quita la h muda.
String phonetic(String s) {
  var p = _plain(s).replaceAll(' ', '');
  p = p
      .replaceAll('ch', 'X')
      .replaceAll('ll', 'y')
      .replaceAll('rr', 'r')
      .replaceAll('qu', 'k')
      .replaceAll('gue', 'Ge')
      .replaceAll('gui', 'Gi')
      .replaceAll('ge', 'je')
      .replaceAll('gi', 'ji')
      .replaceAll('g', 'G')
      .replaceAll('ce', 'se')
      .replaceAll('ci', 'si')
      .replaceAll('c', 'k')
      .replaceAll('q', 'k')
      .replaceAll('z', 's')
      .replaceAll('v', 'b')
      .replaceAll('w', 'u')
      .replaceAll('h', '');
  if (p.endsWith('y')) p = '${p.substring(0, p.length - 1)}i';
  return p;
}

const _letterNames = {
  'b': 'be', 'c': 'se', 'd': 'de', 'f': 'efe', 'g': 'je', 'k': 'ka', //
  'l': 'ele', 'm': 'eme', 'n': 'ene', 'p': 'pe', 'q': 'ku', 'r': 'ere',
  's': 'ese', 't': 'te', 'v': 'ube', 'z': 'seta',
};

/// Nombre fonético de una letra suelta ("p" -> "pe").
String? letterName(String letter) => _letterNames[letter];

int _distance(String a, String b) {
  var prev = List<int>.generate(b.length + 1, (i) => i);
  for (var i = 1; i <= a.length; i++) {
    final cur = List<int>.filled(b.length + 1, 0);
    cur[0] = i;
    for (var j = 1; j <= b.length; j++) {
      final cost = a[i - 1] == b[j - 1] ? 0 : 1;
      cur[j] = [
        prev[j] + 1,
        cur[j - 1] + 1,
        prev[j - 1] + cost,
      ].reduce((x, y) => x < y ? x : y);
    }
    prev = cur;
  }
  return prev[b.length];
}

/// ¿Alguna de las transcripciones [heard] corresponde a la sílaba [target]?
bool matchSyllable(String target, List<String> heard, {bool flexible = true}) {
  final t = phonetic(target);
  if (t.isEmpty) return false;
  for (final h in heard) {
    if (phonetic(h) == t) return true;
    for (final raw in _plain(h).split(' ').where((w) => w.isNotEmpty)) {
      final w = phonetic(raw);
      if (w == t) return true;
      if (!flexible) continue;
      if (_letterNames[raw] == t) return true;
      if (w.startsWith(t)) return true;
      if (t.length >= 3 && _distance(w, t) <= 1) return true;
    }
  }
  return false;
}

/// ¿Alguna de las transcripciones [heard] corresponde a la palabra [target]?
bool matchWord(String target, List<String> heard, {bool flexible = true}) {
  final t = phonetic(target);
  if (t.isEmpty) return false;
  for (final h in heard) {
    final whole = phonetic(h);
    if (whole == t) return true;
    if (flexible && t.length >= 4 && _distance(whole, t) <= 1) return true;
    for (final raw in _plain(h).split(' ').where((w) => w.isNotEmpty)) {
      final w = phonetic(raw);
      if (w == t) return true;
      if (flexible && t.length >= 4 && _distance(w, t) <= 1) return true;
    }
  }
  return false;
}
