import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:a_leer_aprendo/data/api_database.dart';
import 'package:a_leer_aprendo/data/database.dart';
import 'package:a_leer_aprendo/models/models.dart';
import 'package:a_leer_aprendo/services/speech_service.dart';
import 'package:a_leer_aprendo/state/app_state.dart';
import 'package:aleer_core/learn_seed.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  HttpOverrides.global = null; // deja usar la red real
  final groups = learnSeed.groups;
  final items = learnSeed.items;
  List<LearnItem> of(String g, {required bool words}) =>
      items.where((i) => i.groupKey == g && i.isWord == words).toList();
  LearnItem item(String key) => items.firstWhere((i) => i.key == key);

  group('contenido', () {
    test('vocales y abecedario completos', () {
      expect(of('v-a', words: false).map((i) => i.text).join(), 'aeiou');
      final abc = [
        for (final g in groups.where((g) => g.section == LearnSection.letters))
          ...of(g.key, words: false).map((i) => i.text),
      ].join();
      expect(abc, 'abcdefghijklmnñopqrstuvwxyz');
    });

    test('claves únicas, recuentos y ninguna palabra sin lección', () {
      expect(items.map((i) => i.key).toSet().length, items.length);
      expect(groups.map((g) => g.key).toSet().length, groups.length);
      for (final g in groups) {
        expect(items.where((i) => i.groupKey == g.key).length, g.itemCount);
      }
      expect(uncoveredLearnWords(), isEmpty);
    });

    test('siempre en gradiente: ninguna palabra usa sílabas no vistas', () {
      String plain(String s) => s.toLowerCase().replaceAllMapped(
        RegExp('[áéíóú]'),
        (m) => 'aeiou'['áéíóú'.indexOf(m[0]!)],
      );
      final known = {'a', 'e', 'i', 'o', 'u'};
      final syl = groups
          .where((g) => g.section == LearnSection.syllables)
          .toList();
      for (final (n, g) in syl.indexed) {
        known.addAll(of(g.key, words: false).map((i) => i.text));
        final words = of(g.key, words: true);
        // Palabras a partir de la segunda lección.
        expect(words.isEmpty, n == 0, reason: g.key);
        for (final w in words) {
          expect(known.containsAll(w.parts.map(plain)), isTrue, reason: w.key);
        }
      }
      expect(syl.take(2).map((g) => g.key), ['s-pa', 's-ma']);
      expect(
        of('s-ma', words: true).map((w) => w.text),
        containsAll(['papá', 'mamá', 'mapa', 'pipí', 'pupú', 'pepo']),
      );
    });

    test('lo que dice el niño', () {
      bool vowel(String k, String h) =>
          matchLearn(item('v-a/$k'), LearnSection.vowels, [h]);
      expect(vowel('a', 'ah'), isTrue);
      expect(vowel('a', 'aaa'), isTrue);
      expect(vowel('a', 'abeja'), isFalse);
      expect(vowel('e', 'a'), isFalse);

      bool letter(String l, String h) => matchLearn(
        items.firstWhere((i) => i.key.startsWith('l-') && i.text == l),
        LearnSection.letters,
        [h],
      );
      for (final l in 'abcdefghijklmnñopqrstuvwxyz'.split('')) {
        expect(letter(l, l), isTrue, reason: l);
        final speech = items
            .firstWhere((i) => i.key.startsWith('l-') && i.text == l)
            .speech;
        expect(letter(l, speech), isTrue, reason: speech);
      }
      expect(letter('b', 'v'), isFalse);
      expect(letter('c', 'q'), isFalse);
      expect(letter('m', 'ene'), isFalse);
      expect(letter('y', 'i griega'), isTrue);
      expect(letter('w', 'doble v'), isTrue);

      bool syl(String k, String h, {bool flexible = true}) =>
          matchLearn(item(k), LearnSection.syllables, [h], flexible: flexible);
      expect(syl('s-pa/pa', 'Pa'), isTrue);
      expect(syl('s-pa/pe', 'p'), isTrue);
      expect(syl('s-pa/pe', 'p', flexible: false), isFalse);
      expect(syl('s-pra/pra', 'pa'), isFalse);
      expect(syl('s-pra/pra', 'prado'), isTrue);
      for (final i in items.where((i) => !i.isWord && i.key.startsWith('s-'))) {
        expect(
          matchLearn(i, LearnSection.syllables, [i.text], flexible: false),
          isTrue,
          reason: i.key,
        );
      }
      expect(syl('s-ma/w/mamá', 'mama'), isTrue);
    });
  });

  group('SQLite', () {
    late Directory dir;
    setUp(() async {
      sqfliteFfiInit();
      dir = await Directory.systemTemp.createTemp('aleer_sync');
    });
    tearDown(() => dir.delete(recursive: true));
    Future<AppDatabase> open(String name) => AppDatabase.open(
      factory: databaseFactoryFfi,
      path: '${dir.path}/$name',
    );

    test('el archivo conserva lecciones, progreso y modo', () async {
      var db = await open('a.db');
      final u = AppUser(name: 'Ana', themeId: 1);
      await db.saveUser(u);
      await db.recordLearn(u.id!, 's-pa/pa', 1);
      final app = AppState(
        local: db,
        remote: ApiDatabase('http://127.0.0.1:1'),
        speech: SpeechService(),
      );
      await app.setMode(DataMode.offline);
      await db.db.close();

      db = await open('a.db');
      expect(await AppState.savedMode(db, DataMode.online), DataMode.offline);
      expect((await db.learnGroups()).length, groups.length);
      expect((await db.learnItems('s-ma')).map((i) => i.text).take(5), [
        'ma',
        'me',
        'mi',
        'mo',
        'mu',
      ]);
      expect(await db.learnCompleted(u.id!), {'s-pa/pa'});
      await db.resetProgress(u.id!);
      expect(await db.learnCompleted(u.id!), isEmpty);
      await db.db.close();
    });

    test('si el servidor no responde, el modo no cambia', () async {
      final db = await open('m.db');
      final app = AppState(
        local: db,
        remote: ApiDatabase('http://127.0.0.1:1'),
        speech: SpeechService(),
        mode: DataMode.offline,
      );
      await expectLater(app.setMode(DataMode.online), throwsA(anything));
      expect(app.mode, DataMode.offline);
      await db.db.close();
    });

    test('sincronizar combina con ids distintos y es repetible', () async {
      final a = await open('a.db'), b = await open('b.db');
      final extra = ThemeDef(
        name: 'Mar',
        emoji: '🐠',
        decor: '',
        color1: 1,
        color2: 2,
        accent: 3,
      );
      await a.saveTheme(extra);
      final w = Word(text: 'zorro', syllables: 'zo-rro');
      await a.saveWord(w);
      final ana = AppUser(
        name: 'Ana',
        themeId: extra.id!,
        photo: Uint8List.fromList([1, 2, 3]),
      );
      await a.saveUser(ana);
      await a.recordLearn(ana.id!, 's-pa/pa', 2);
      await a.recordResult(ana.id!, w.id!, GameMode.wholeWord, 1);

      await b.saveUser(AppUser(name: 'Luis', themeId: 1));
      final anaB = AppUser(name: ' ANA', themeId: 1);
      await b.saveUser(anaB);
      await b.recordLearn(anaB.id!, 's-pa/pe', 0);

      Future<Map<String, Object?>> wire(AppDatabase d) async =>
          (jsonDecode(jsonEncode(await d.exportSync())) as Map).cast();
      final r = await b.importSync(await wire(a), content: true);
      expect(r.users, 1);
      expect(r.progress, 2);
      expect(r.content, 2);

      final users = await b.users();
      expect(users.map((u) => u.name), ['Ana', 'Luis']);
      expect(users.first.id, anaB.id);
      expect(users.first.photo, [1, 2, 3]);
      final theme = (await b.themes()).firstWhere((t) => t.name == 'Mar');
      expect(users.first.themeId, theme.id);
      expect(await b.learnCompleted(anaB.id!), {'s-pa/pa', 's-pa/pe'});
      final wb = (await b.words()).firstWhere((x) => x.text == 'zorro');
      expect(await b.completedWordIds(anaB.id!, GameMode.wholeWord), {wb.id});

      final again = await b.importSync(await wire(a), content: true);
      expect([again.users, again.progress, again.content], [0, 0, 0]);

      // Y de vuelta: a recibe lo que le faltaba.
      await a.importSync(await wire(b), content: false);
      expect((await a.users()).map((u) => u.name), ['Ana', 'Luis']);
      expect(await a.learnCompleted(ana.id!), {'s-pa/pa', 's-pa/pe'});
      await a.db.close();
      await b.db.close();
    });
  });

  // Extremo a extremo con la API real: TEST_API_URL=http://localhost:8099
  final api = Platform.environment['TEST_API_URL'];
  test('API real: SQLite ↔ PostgreSQL', skip: api == null, () async {
    sqfliteFfiInit();
    final dir = await Directory.systemTemp.createTemp('aleer_e2e');
    Future<AppDatabase> open(String n) =>
        AppDatabase.open(factory: databaseFactoryFfi, path: '${dir.path}/$n');
    final local = await open('1.db');
    final remote = ApiDatabase(api!);
    final name = 'E2E ${DateTime.now().microsecondsSinceEpoch}';
    final u = AppUser(
      name: name,
      themeId: 2,
      photo: Uint8List.fromList([9, 8]),
    );
    await local.saveUser(u);
    await local.recordLearn(u.id!, 's-ma/w/papá', 1);
    await local.saveWord(Word(text: name, syllables: 'e-2-e'));
    final app = AppState(
      local: local,
      remote: remote,
      speech: SpeechService(),
      mode: DataMode.offline,
    );
    // Sin contraseña correcta no se sube contenido.
    await expectLater(
      app.sync(from: DataMode.offline, adminUser: 'admin', adminPassword: 'x'),
      throwsA(anything),
    );
    await expectLater(
      remote.importSync(await local.exportSync(), content: true),
      throwsA(isA<ApiException>()),
    );
    // Sin contenido sí se suben perfiles y progreso.
    final up = await app.sync(from: DataMode.offline, content: false);
    expect(up.users, 1);
    expect(up.content, 0);
    final ru = (await remote.users()).firstWhere((x) => x.name == name);
    expect(ru.photo, [9, 8]);
    expect(await remote.learnCompleted(ru.id!), {'s-ma/w/papá'});
    final up2 = await app.sync(
      from: DataMode.offline,
      adminUser: 'admin',
      adminPassword: 'admin123',
    );
    expect(up2.users, 0);
    expect((await remote.words()).any((w) => w.text == name), isTrue);

    await app.setMode(DataMode.online);
    await remote.recordLearn(ru.id!, 'v-a/a', 0);
    expect((await remote.learnGroups()).length, learnSeed.groups.length);
    expect((await remote.learnItems('s-pra')).first.text, 'pra');

    // Otro dispositivo, vacío, descarga todo.
    final other = await open('2.db');
    final app2 = AppState(
      local: other,
      remote: remote,
      speech: SpeechService(),
    );
    await app2.sync(from: DataMode.online);
    final ou = (await other.users()).firstWhere((x) => x.name == name);
    expect(await other.learnCompleted(ou.id!), {'s-ma/w/papá', 'v-a/a'});
    expect(ou.photo, [9, 8]);
    expect((await other.words()).any((w) => w.text == name), isTrue);
    await local.db.close();
    await other.db.close();
    await dir.delete(recursive: true);
  });
}
