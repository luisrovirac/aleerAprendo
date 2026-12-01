// Prueba de integración contra un PostgreSQL real.
// ¡Borra las tablas! Usa una base de datos de pruebas:
//   createdb a_leer_aprendo_test
//   TEST_DATABASE_URL=postgresql://postgres:pass@localhost:5432/a_leer_aprendo_test?sslmode=disable dart test
import 'dart:convert';
import 'dart:io';

import 'package:a_leer_aprendo_server/api.dart';
import 'package:a_leer_aprendo_server/store.dart';
import 'package:postgres/postgres.dart';
import 'package:shelf/shelf.dart';
import 'package:test/test.dart';

void main() {
  final url = Platform.environment['TEST_DATABASE_URL'];
  if (url == null) {
    test('requiere TEST_DATABASE_URL', () {}, skip: 'Define TEST_DATABASE_URL');
    return;
  }
  late Store store;
  late Handler api;
  String? token;

  Future<dynamic> call(String method, String path, [Object? body]) async {
    final res = await api(
      Request(
        method,
        Uri.parse('http://x/$path'),
        body: body == null ? null : jsonEncode(body),
        headers: {if (token != null) 'authorization': 'Bearer $token'},
      ),
    );
    final text = await res.readAsString();
    if (res.statusCode >= 400) throw '${res.statusCode} $text';
    return jsonDecode(text);
  }

  setUpAll(() async {
    final conn = await Connection.openFromUrl(url!);
    await conn.execute(
      'DROP TABLE IF EXISTS learn_progress, learn_items, learn_groups, progress, users, words, themes, admins CASCADE',
    );
    await conn.close();
    store = await Store.open(url);
    api = buildApi(store, AdminTokens('secreto-de-prueba'));
  });
  tearDownAll(() => store.close());

  test('datos iniciales', () async {
    expect((await call('GET', 'themes') as List).length, 4);
    expect((await call('GET', 'words') as List).length, 22);
    expect(await call('GET', 'users'), isEmpty);
    final items = await call('GET', 'learn/items?group=l-a') as List;
    expect(items.singleWhere((i) => i['text'] == 'b')['speech'], 'be');
  });

  test('los usuarios persisten (con foto) y el progreso también', () async {
    final themes = await call('GET', 'themes') as List;
    final id = (await call('POST', 'users', {
      'name': 'Ana',
      'theme_id': themes[0]['id'],
      'photo': base64Encode([1, 2, 3]),
      'auto_advance': 1,
      'tts_voice_name': 'Microsoft Aria',
      'tts_voice_locale': 'es-ES',
    }))['id'];
    // Simula reiniciar: nueva conexión al mismo PostgreSQL.
    await store.close();
    store = await Store.open(url!);
    api = buildApi(store, AdminTokens('secreto-de-prueba'));

    final users = await call('GET', 'users') as List;
    expect(users.single['name'], 'Ana');
    expect(base64Decode(users.single['photo']), [1, 2, 3]);
    expect(users.single['auto_advance'], 1);
    expect(users.single['tts_voice_name'], 'Microsoft Aria');
    expect(users.single['tts_voice_locale'], 'es-ES');

    final words = await call('GET', 'words') as List;
    await call('POST', 'users/$id/progress', {
      'word_id': words[0]['id'],
      'mode': 0,
      'errors': 2,
    });
    await call('POST', 'users/$id/progress', {
      'word_id': words[0]['id'],
      'mode': 0,
      'errors': 0,
    });
    expect(await call('GET', 'users/$id/progress?mode=0'), [words[0]['id']]);
    expect(await call('GET', 'users/$id/progress/counts'), {'0': 1});
  });

  test('el nombre del perfil es obligatorio y no se repite', () async {
    final themes = await call('GET', 'themes') as List;
    final theme = themes[0]['id'];
    // "Ana" ya existe (prueba anterior).
    expect(
      () => call('POST', 'users', {'name': ' ana ', 'theme_id': theme}),
      throwsA(startsWith('409')),
    );
    expect(
      () => call('POST', 'users', {'name': '  ', 'theme_id': theme}),
      throwsA(startsWith('409')),
    );
    final id = (await call('POST', 'users', {
      'name': '  Luis  ',
      'theme_id': theme,
    }))['id'];
    final users = await call('GET', 'users') as List;
    expect(users.map((u) => u['name']), ['Ana', 'Luis']);
    final anaId = users.first['id'];
    expect(
      () => call('PUT', 'users/$id', {'name': 'ANA'}),
      throwsA(startsWith('409')),
    );
    // Guardar un perfil con su propio nombre sí se puede.
    await call('PUT', 'users/$anaId', {'name': 'Ana', 'flexible': 0});
    token = (await call('POST', 'admin/login', {
      'username': 'admin',
      'password': 'admin123',
    }))['token'];
    await call('DELETE', 'users/$id');
    token = null;
  });

  test('las operaciones de admin piden sesión', () async {
    token = null;
    expect(() => call('DELETE', 'words/1'), throwsA(startsWith('401')));
    expect(
      () => call('POST', 'admin/login', {'username': 'admin', 'password': 'x'}),
      throwsA(startsWith('401')),
    );
    token = (await call('POST', 'admin/login', {
      'username': 'admin',
      'password': 'admin123',
    }))['token'];
    final id = (await call('POST', 'words', {
      'text': 'sol',
      'syllables': 'sol',
      'active': 0,
    }))['id'];
    expect((await call('GET', 'words?active=1') as List).length, 22);
    expect((await call('GET', 'words') as List).last['id'], id);
    await call('DELETE', 'words/$id');
    expect((await call('GET', 'words') as List).length, 22);

    final themes = await call('GET', 'themes') as List;
    expect((await call('DELETE', 'themes/${themes[0]['id']}'))['ok'], isTrue);
    expect(
      (await call('GET', 'users') as List).single['theme_id'],
      themes[1]['id'],
    );
  });
}
