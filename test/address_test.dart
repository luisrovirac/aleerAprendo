import 'dart:io';

import 'package:a_leer_aprendo/data/database.dart';
import 'package:a_leer_aprendo/data/repository.dart';
import 'package:a_leer_aprendo/models/models.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

void main() {
  group('trato en las frases', () {
    test('cambia {trato} por el trato o el nombre', () {
      expect(
        fillAddress('{trato}, ¿qué dice?', 'Alteza'),
        'Alteza, ¿qué dice?',
      );
      expect(fillAddress('{trato}, ¿qué dice?', 'Sofía'), 'Sofía, ¿qué dice?');
      expect(
        fillAddress('Vuelve a intentarlo, {trato}', 'astronauta'),
        'Vuelve a intentarlo, astronauta',
      );
    });

    test('sin trato quita la marca y su coma', () {
      expect(fillAddress('{trato}, ¿qué dice?', ''), '¿Qué dice?');
      expect(
        fillAddress('Vuelve a intentarlo, {trato}, todo el reino confía', ''),
        'Vuelve a intentarlo, todo el reino confía',
      );
      expect(
        fillAddress('Vuelve a intentarlo, {trato}', ' '),
        'Vuelve a intentarlo',
      );
      expect(fillAddress('¡Muy bien!', ''), '¡Muy bien!');
    });

    test('cada perfil elige trato del tema o su nombre', () {
      final princesas = seedThemes().first;
      final porTema = AppUser(name: 'Sofía', themeId: 1);
      final porNombre = AppUser(
        name: 'Sofía',
        themeId: 1,
        addressMode: AddressMode.name,
      );
      expect(
        princesas.phraseFor(princesas.phraseAsk, porTema),
        'Alteza, ¿qué dice?',
      );
      expect(
        princesas.phraseFor(princesas.phraseAsk, porNombre),
        'Sofía, ¿qué dice?',
      );
      expect(AppUser.fromMap(porNombre.toMap()).addressMode, AddressMode.name);
    });
  });

  test('SQLite: migra temas y usuarios de la versión 2', () async {
    sqfliteFfiInit();
    final dir = await Directory.systemTemp.createTemp('aleer_migra');
    final path = '${dir.path}/v2.db';
    // Base de datos "antigua" (v2): sin title ni address_mode y frases viejas.
    final old = await databaseFactoryFfi.openDatabase(
      path,
      options: OpenDatabaseOptions(
        version: 2,
        onCreate: (db, _) async {
          await db.execute('''CREATE TABLE themes(
            id INTEGER PRIMARY KEY AUTOINCREMENT, name TEXT NOT NULL,
            emoji TEXT NOT NULL, decor TEXT NOT NULL, color1 INTEGER NOT NULL,
            color2 INTEGER NOT NULL, accent INTEGER NOT NULL,
            phrase_ok TEXT NOT NULL, phrase_great TEXT NOT NULL,
            phrase_retry TEXT NOT NULL, phrase_ask TEXT NOT NULL)''');
          await db.execute('''CREATE TABLE users(
            id INTEGER PRIMARY KEY AUTOINCREMENT, name TEXT NOT NULL,
            photo BLOB, theme_id INTEGER NOT NULL,
            letter_case INTEGER NOT NULL DEFAULT 0,
            error_mode INTEGER NOT NULL DEFAULT 0,
            image_mode INTEGER NOT NULL DEFAULT 0,
            flexible INTEGER NOT NULL DEFAULT 1,
            helper_buttons INTEGER NOT NULL DEFAULT 0)''');
          await db.insert('themes', {
            'name': 'Princesas',
            'emoji': '👑',
            'decor': '',
            'color1': 0,
            'color2': 0,
            'accent': 0,
            'phrase_ok': 'a',
            'phrase_great': 'b',
            'phrase_retry': 'Mi frase editada',
            'phrase_ask': 'Alteza, ¿qué dice?',
          });
          await db.insert('users', {'name': 'Ana', 'theme_id': 1});
        },
      ),
    );
    await old.close();
    final app = await AppDatabase.open(factory: databaseFactoryFfi, path: path);
    final t = (await app.themes()).single;
    expect(t.title, 'Alteza');
    expect(t.phraseAsk, '{trato}, ¿qué dice?');
    expect(t.phraseRetry, 'Mi frase editada'); // no pisa lo editado
    expect((await app.users()).single.addressMode, AddressMode.theme);
    await app.db.close();
    await dir.delete(recursive: true);
  });

  test('SQLite: el nombre del perfil es obligatorio y no se repite', () async {
    sqfliteFfiInit();
    final app = await AppDatabase.open(
      factory: databaseFactoryFfi,
      path: inMemoryDatabasePath,
    );
    final theme = (await app.themes()).first.id!;
    final ana = AppUser(name: '  Ana  ', themeId: theme);
    await app.saveUser(ana);
    expect(ana.name, 'Ana');

    Future<void> fails(AppUser u, String msg) => expectLater(
      app.saveUser(u),
      throwsA(isA<DataException>().having((e) => e.message, 'msg', msg)),
    );
    await fails(AppUser(name: '   ', themeId: theme), msgUserNameEmpty);
    await fails(AppUser(name: 'ana', themeId: theme), msgUserNameTaken('ana'));
    await fails(
      AppUser(name: ' ANA ', themeId: theme),
      msgUserNameTaken('ANA'),
    );

    // Guardar el mismo perfil con su propio nombre sí se puede.
    ana.flexible = false;
    await app.saveUser(ana);
    // Renombrar otro perfil al nombre de Ana, no.
    final luis = AppUser(name: 'Luis', themeId: theme);
    await app.saveUser(luis);
    await fails(luis..name = 'Ana', msgUserNameTaken('Ana'));
    expect((await app.users()).map((u) => u.name), ['Ana', 'Luis']);
    await app.db.close();
  });
}
