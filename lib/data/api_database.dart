import 'dart:convert';
import 'dart:typed_data';

import 'package:aleer_core/sync.dart' show SyncResult;
import 'package:http/http.dart' as http;

import '../models/models.dart';
import 'repository.dart';

class ApiException extends DataException {
  final int status;
  ApiException(this.status, super.message);
  @override
  String toString() =>
      status == 409 ? message : 'Error del servidor ($status): $message';
}

const _blobKeys = {'photo', 'image'};

/// Datos guardados en el servidor (API de `server/`, sobre PostgreSQL).
class ApiDatabase implements AppRepository {
  final Uri baseUrl;
  final http.Client _client;

  /// Sesión del panel de administración (la da `checkAdmin`).
  String? _token;

  ApiDatabase(String baseUrl, {http.Client? client})
    : baseUrl = Uri.parse(baseUrl.endsWith('/') ? baseUrl : '$baseUrl/'),
      _client = client ?? http.Client();

  // ---------- HTTP ----------

  static Object? _encode(Object? v) => switch (v) {
    Map<String, Object?> m => {
      for (final e in m.entries)
        e.key: e.value is Uint8List
            ? base64Encode(e.value as Uint8List)
            : e.value,
    },
    _ => v,
  };

  static Map<String, Object?> _decodeRow(Object? row) => {
    for (final e in (row as Map).cast<String, Object?>().entries)
      e.key: _blobKeys.contains(e.key) && e.value is String
          ? base64Decode(e.value as String)
          : e.value,
  };

  Future<Object?> _send(
    String method,
    String path, {
    Object? body,
    Map<String, String>? query,
    Duration timeout = const Duration(seconds: 15),
  }) async {
    var uri = baseUrl.resolve(path);
    if (query != null) uri = uri.replace(queryParameters: query);
    final req = http.Request(method, uri)
      ..headers['content-type'] = 'application/json';
    if (_token != null) req.headers['authorization'] = 'Bearer $_token';
    if (body != null) req.body = jsonEncode(_encode(body));
    final res = await _client
        .send(req)
        .then(http.Response.fromStream)
        .timeout(timeout);
    final text = utf8.decode(res.bodyBytes);
    final data = text.isEmpty ? null : jsonDecode(text);
    if (res.statusCode >= 400) {
      final msg = data is Map ? '${data['error']}' : text;
      throw ApiException(res.statusCode, msg);
    }
    return data;
  }

  Future<List<Map<String, Object?>>> _list(
    String path, [
    Map<String, String>? query,
  ]) async => [
    for (final r in await _send('GET', path, query: query) as List)
      _decodeRow(r),
  ];

  /// Crea (POST) o actualiza (PUT) y devuelve el id.
  Future<int> _save(String path, int? id, Map<String, Object?> map) async {
    if (id == null) {
      final r = await _send('POST', path, body: map) as Map;
      return r['id'] as int;
    }
    await _send('PUT', '$path/$id', body: map);
    return id;
  }

  // ---------- Admin ----------

  @override
  Future<bool> checkAdmin(String username, String password) async {
    try {
      final r =
          await _send(
                'POST',
                'admin/login',
                body: {'username': username, 'password': password},
              )
              as Map;
      _token = r['token'] as String;
      return true;
    } on ApiException catch (e) {
      if (e.status == 401) return false;
      rethrow;
    }
  }

  @override
  void logoutAdmin() => _token = null;

  @override
  Future<void> changeAdminPassword(String username, String newPassword) =>
      _send('PUT', 'admin/password', body: {'password': newPassword});

  // ---------- Temas ----------

  @override
  Future<List<ThemeDef>> themes() async =>
      (await _list('themes')).map(ThemeDef.fromMap).toList();

  @override
  Future<int> saveTheme(ThemeDef t) async =>
      t.id = await _save('themes', t.id, t.toMap());

  @override
  Future<bool> deleteTheme(int id) async =>
      ((await _send('DELETE', 'themes/$id')) as Map)['ok'] == true;

  // ---------- Usuarios ----------

  @override
  Future<List<AppUser>> users() async =>
      (await _list('users')).map(AppUser.fromMap).toList();

  @override
  Future<int> saveUser(AppUser u) async =>
      u.id = await _save('users', u.id, u.toMap());

  @override
  Future<void> deleteUser(int id) => _send('DELETE', 'users/$id');

  // ---------- Palabras ----------

  @override
  Future<List<Word>> words({bool onlyActive = false}) async => (await _list(
    'words',
    onlyActive ? {'active': '1'} : null,
  )).map(Word.fromMap).toList();

  @override
  Future<int> saveWord(Word w) async =>
      w.id = await _save('words', w.id, w.toMap());

  @override
  Future<void> deleteWord(int id) => _send('DELETE', 'words/$id');

  @override
  Future<void> reorderWords(List<int> idsInOrder) =>
      _send('PUT', 'words/order', body: {'ids': idsInOrder});

  // ---------- Progreso ----------

  @override
  Future<Set<int>> completedWordIds(int userId, GameMode mode) async =>
      ((await _send(
                'GET',
                'users/$userId/progress',
                query: {'mode': '${mode.index}'},
              ))
              as List)
          .cast<int>()
          .toSet();

  @override
  Future<void> recordResult(
    int userId,
    int wordId,
    GameMode mode,
    int errors,
  ) => _send(
    'POST',
    'users/$userId/progress',
    body: {'word_id': wordId, 'mode': mode.index, 'errors': errors},
  );

  @override
  Future<Map<GameMode, int>> progressCounts(int userId) async {
    final r = (await _send('GET', 'users/$userId/progress/counts')) as Map;
    return {for (final m in GameMode.values) m: (r['${m.index}'] as int?) ?? 0};
  }

  @override
  Future<void> resetProgress(int userId, {GameMode? mode}) => _send(
    'DELETE',
    'users/$userId/progress',
    query: mode == null ? null : {'mode': '${mode.index}'},
  );

  // ---------- Vocales, letras y sílabas ----------

  @override
  Future<List<LearnGroup>> learnGroups() async =>
      (await _list('learn/groups')).map(LearnGroup.fromMap).toList();

  @override
  Future<List<LearnItem>> learnItems(String groupKey) async => (await _list(
    'learn/items',
    {'group': groupKey},
  )).map(LearnItem.fromMap).toList();

  @override
  Future<Set<String>> learnCompleted(int userId) async =>
      ((await _send('GET', 'users/$userId/learn')) as List)
          .cast<String>()
          .toSet();

  @override
  Future<void> recordLearn(int userId, String itemKey, int errors) => _send(
    'POST',
    'users/$userId/learn',
    body: {'item_key': itemKey, 'errors': errors},
  );

  // ---------- Sincronización ----------

  static const _syncTimeout = Duration(minutes: 3);

  @override
  Future<Map<String, Object?>> exportSync() async =>
      ((await _send('GET', 'sync', timeout: _syncTimeout)) as Map)
          .cast<String, Object?>();

  @override
  Future<SyncResult> importSync(
    Map<String, Object?> snapshot, {
    required bool content,
  }) async => SyncResult.fromJson(
    await _send(
          'POST',
          'sync',
          body: snapshot,
          query: content ? {'content': '1'} : null,
          timeout: _syncTimeout,
        )
        as Map,
  );
}
