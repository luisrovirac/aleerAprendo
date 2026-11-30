// Aprendizaje inicial: vocales, abecedario y sílabas. Dart puro.
import 'syllables.dart';

enum LearnSection { vowels, letters, syllables }

/// Lección: unos pocos elementos (normalmente 5) y las palabras que los usan.
class LearnGroup {
  final String key;
  final LearnSection section;

  /// Nombre de la etapa de dificultad ("1. Sílabas directas"…).
  final String level;
  final String title;
  final int position;

  /// Elementos + palabras de la lección.
  final int itemCount;

  const LearnGroup({
    required this.key,
    required this.section,
    required this.level,
    required this.title,
    required this.position,
    required this.itemCount,
  });

  factory LearnGroup.fromMap(Map<String, Object?> m) => LearnGroup(
    key: m['key'] as String,
    section: LearnSection.values[m['section'] as int],
    level: m['level'] as String,
    title: m['title'] as String,
    position: m['position'] as int,
    itemCount: m['item_count'] as int,
  );

  Map<String, Object?> toMap() => {
    'key': key,
    'section': section.index,
    'level': level,
    'title': title,
    'position': position,
    'item_count': itemCount,
  };
}

/// Vocal, letra, sílaba o palabra de una lección.
class LearnItem {
  /// `<lección>/<texto>` o `<lección>/w/<palabra>`: igual en SQLite y PostgreSQL.
  final String key;
  final String groupKey;
  final bool isWord;
  final String text;

  /// Lo que dice la voz ("hache" para la h).
  final String speech;

  /// Otras respuestas válidas, separadas por `|`.
  final String accept;

  /// Sílabas separadas por guiones (palabras).
  final String syllables;
  final String emoji;
  final int position;

  const LearnItem({
    required this.key,
    required this.groupKey,
    required this.isWord,
    required this.text,
    required this.speech,
    this.accept = '',
    this.syllables = '',
    this.emoji = '',
    required this.position,
  });

  static String groupOf(String itemKey) => itemKey.split('/').first;

  List<String> get parts => isWord ? syllables.split('-') : [text];

  factory LearnItem.fromMap(Map<String, Object?> m) => LearnItem(
    key: m['key'] as String,
    groupKey: m['group_key'] as String,
    isWord: m['is_word'] == 1,
    text: m['text'] as String,
    speech: m['speech'] as String,
    accept: m['accept'] as String,
    syllables: m['syllables'] as String,
    emoji: m['emoji'] as String,
    position: m['position'] as int,
  );

  Map<String, Object?> toMap() => {
    'key': key,
    'group_key': groupKey,
    'is_word': isWord ? 1 : 0,
    'text': text,
    'speech': speech,
    'accept': accept,
    'syllables': syllables,
    'emoji': emoji,
    'position': position,
  };
}

/// ¿Lo oído corresponde al elemento de esta lección?
bool matchLearn(
  LearnItem item,
  LearnSection section,
  List<String> heard, {
  bool flexible = true,
}) {
  if (item.isWord) return matchWord(item.text, heard, flexible: flexible);
  final isLetter = section == LearnSection.letters;
  final isSyllable = section == LearnSection.syllables;
  final targets = {
    if (isLetter) ...[
      phonetic(item.speech),
      for (final a in item.accept.split('|')) phonetic(a),
    ] else
      phonetic(item.text),
  }..remove('');
  for (final h in heard) {
    final tokens = h.toLowerCase().split(RegExp(r'[^a-zñáéíóúü]+'));
    // Una letra suelta ("b") solo vale para esa letra: por fonética se
    // confundirían b/v o c/k/q.
    if (isLetter && tokens.contains(item.text)) return true;
    final spoken = {
      for (final t in [h, ...tokens])
        if (!isLetter || t.trim().length > 1 || 'aeiou'.contains(t))
          phonetic(t),
    }..remove('');
    for (final s in spoken) {
      if (targets.contains(s)) return true;
      if (!flexible) continue;
      for (final t in targets) {
        // Vocal alargada: "aaa".
        if (t.length == 1 && s.split('').every((c) => c == t)) return true;
        // Sílabas: "los" vale por "lo", pero "pa" no vale por "pra".
        if (isSyllable && t.length > 1 && s.startsWith(t)) return true;
      }
    }
    if (isSyllable &&
        flexible &&
        tokens.any((t) => targets.contains(letterName(t)))) {
      return true;
    }
  }
  return false;
}
