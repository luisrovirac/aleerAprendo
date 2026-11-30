import 'package:a_leer_aprendo/core/syllables.dart';
import 'package:a_leer_aprendo/data/database.dart';
import 'package:a_leer_aprendo/models/models.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

void main() {
  group('silabeo', () {
    const expected = {
      'papá': 'pa-pá',
      'mamá': 'ma-má',
      'casa': 'ca-sa',
      'pelota': 'pe-lo-ta',
      'mesa': 'me-sa',
      'cole': 'co-le',
      'media': 'me-dia',
      'gato': 'ga-to',
      'sal': 'sal',
      'comida': 'co-mi-da',
      'el': 'el',
      'la': 'la',
      'tu': 'tu',
      'viento': 'vien-to',
      'luna': 'lu-na',
      'sol': 'sol',
      'cama': 'ca-ma',
      'agua': 'a-gua',
      'dormir': 'dor-mir',
      'pan': 'pan',
      'coche': 'co-che',
      'vaca': 'va-ca',
      // extras
      'guitarra': 'gui-ta-rra',
      'queso': 'que-so',
      'león': 'le-ón',
      'día': 'dí-a',
      'tren': 'tren',
      'libro': 'li-bro',
      'instante': 'ins-tan-te',
      'calle': 'ca-lle',
      'ciudad': 'ciu-dad',
      'Pelota': 'Pe-lo-ta',
    };
    expected.forEach((word, syl) {
      test(word, () => expect(syllabify(word).join('-'), syl));
    });

    test('todas las palabras iniciales están cubiertas', () {
      expect(seedWords.keys.every(expected.containsKey), isTrue);
      expect(seedWords.length, 22);
    });
  });

  group('comparación de voz', () {
    test('sílabas', () {
      expect(matchSyllable('pa', ['pa']), isTrue);
      expect(matchSyllable('pá', ['Pa.']), isTrue);
      expect(matchSyllable('ca', ['ka']), isTrue);
      expect(matchSyllable('va', ['ba']), isTrue);
      expect(matchSyllable('che', ['che']), isTrue);
      expect(matchSyllable('pe', ['p']), isTrue);
      expect(matchSyllable('lo', ['los']), isTrue);
      expect(matchSyllable('lo', ['los'], flexible: false), isFalse);
      expect(matchSyllable('pa', ['ta']), isFalse);
      expect(matchSyllable('ta', ['no', 'ta']), isTrue);
    });
    test('palabras', () {
      expect(matchWord('pelota', ['pelota']), isTrue);
      expect(matchWord('papá', ['papa']), isTrue);
      expect(matchWord('vaca', ['baca']), isTrue);
      expect(matchWord('casa', ['la casa']), isTrue);
      expect(matchWord('pelota', ['pelotas']), isTrue);
      expect(matchWord('pelota', ['pelotas'], flexible: false), isFalse);
      expect(matchWord('sol', ['sal']), isFalse);
      expect(matchWord('gato', ['pato']), isTrue); // tolerancia de 1 letra
      expect(matchWord('gato', ['pato'], flexible: false), isFalse);
    });
    test('mayúsculas', () {
      expect(applyCase('pe', LetterCase.upper), 'PE');
      expect(applyCase('PE', LetterCase.lower), 'pe');
      expect(applyCase('pe', LetterCase.capitalized), 'Pe');
      expect(applyCase('lo', LetterCase.capitalized, first: false), 'lo');
    });
  });

  group('base de datos', () {
    late AppDatabase db;
    setUp(() async {
      sqfliteFfiInit();
      db = await AppDatabase.open(
        factory: databaseFactoryFfi,
        path: inMemoryDatabasePath,
      );
    });
    tearDown(() => db.db.close());

    test('datos iniciales', () async {
      final words = await db.words();
      expect(words.length, 22);
      expect(words.first.text, 'papá');
      expect(words.firstWhere((w) => w.text == 'pelota').syllableList, [
        'pe',
        'lo',
        'ta',
      ]);
      expect((await db.themes()).length, 4);
    });

    test('admin', () async {
      expect(await db.checkAdmin('admin', defaultAdminPassword), isTrue);
      expect(await db.checkAdmin('admin', 'otra'), isFalse);
      await db.changeAdminPassword('admin', 'nueva123');
      expect(await db.checkAdmin('admin', 'nueva123'), isTrue);
      expect(await db.checkAdmin('admin', defaultAdminPassword), isFalse);
    });

    test('usuarios y progreso', () async {
      final themes = await db.themes();
      final u = AppUser(
        name: 'Ana',
        themeId: themes.first.id!,
        letterCase: LetterCase.capitalized,
        imageMode: ImageMode.wordThenImage,
      );
      await db.saveUser(u);
      final loaded = (await db.users()).single;
      expect(loaded.name, 'Ana');
      expect(loaded.letterCase, LetterCase.capitalized);
      expect(loaded.imageMode, ImageMode.wordThenImage);

      final words = await db.words();
      await db.recordResult(u.id!, words[0].id!, GameMode.syllables, 2);
      await db.recordResult(u.id!, words[0].id!, GameMode.syllables, 0);
      await db.recordResult(u.id!, words[1].id!, GameMode.listenChoose, 0);
      expect(await db.completedWordIds(u.id!, GameMode.syllables), {
        words[0].id,
      });
      final counts = await db.progressCounts(u.id!);
      expect(counts[GameMode.syllables], 1);
      expect(counts[GameMode.wholeWord], 0);
      expect(counts[GameMode.listenChoose], 1);

      // Borrar el tema reasigna al usuario; borrar el usuario limpia su progreso.
      expect(await db.deleteTheme(themes.first.id!), isTrue);
      expect((await db.users()).single.themeId, themes[1].id);
      await db.deleteUser(u.id!);
      expect(await db.users(), isEmpty);
      expect(await db.progressCounts(u.id!), {
        for (final m in GameMode.values) m: 0,
      });
    });

    test('palabras: alta, orden y borrado', () async {
      final w = Word(text: 'perro', syllables: 'pe-rro', emoji: '🐕');
      await db.saveWord(w);
      var words = await db.words();
      expect(words.last.text, 'perro');
      await db.reorderWords([
        w.id!,
        ...words.where((x) => x.id != w.id).map((x) => x.id!),
      ]);
      words = await db.words();
      expect(words.first.text, 'perro');
      w.active = false;
      w.position = 0;
      await db.saveWord(w);
      expect((await db.words(onlyActive: true)).length, 22);
      await db.deleteWord(w.id!);
      expect((await db.words()).length, 22);
    });
  });
}
