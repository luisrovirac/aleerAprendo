// Sincronización entre SQLite y PostgreSQL. Dart puro: la usan app y servidor.
//
// Los ids no coinciden entre bases de datos, así que todo se identifica por
// clave natural: nombre (usuarios y temas), texto (palabras) o clave (lecciones).
import 'dart:convert';

import 'models.dart';

typedef Row = Map<String, Object?>;

/// Columnas que viajan al sincronizar.
const syncColumns = <String, List<String>>{
  'themes': [
    'name', 'emoji', 'decor', 'color1', 'color2', 'accent', 'title', //
    'phrase_ok', 'phrase_great', 'phrase_retry', 'phrase_ask',
  ],
  'words': [
    'text', 'syllables', 'emoji', 'icon', 'image', 'position', 'active', //
  ],
  'users': [
    'name', 'photo', 'letter_case', 'error_mode', 'image_mode', //
    'flexible', 'helper_buttons', 'address_mode', 'auto_advance', //
    'tts_voice_name', 'tts_voice_locale',
  ],
  'learn_groups': [
    'key', 'section', 'level', 'title', 'position', 'item_count', //
  ],
  'learn_items': [
    'key', 'group_key', 'is_word', 'text', 'speech', 'accept', //
    'syllables', 'emoji', 'position',
  ],
};

/// Operaciones mínimas de una base de datos, dentro de una transacción.
abstract class SyncBackend {
  Future<List<Row>> rows(String table);
  Future<void> insert(String table, Row row);

  /// [idColumn] es `id`, o `key` en las tablas de lecciones.
  Future<void> update(String table, String idColumn, Object id, Row row);

  /// Inserta o reemplaza una fila de `progress` o `learn_progress`.
  Future<void> putProgress(String table, Row row);
}

class SyncResult {
  final int users, progress, content;
  const SyncResult(this.users, this.progress, this.content);
  factory SyncResult.fromJson(Map m) =>
      SyncResult(m['users'] as int, m['progress'] as int, m['content'] as int);
  Map<String, Object?> toJson() => {
    'users': users,
    'progress': progress,
    'content': content,
  };
}

const _blobs = {'photo', 'image'};

Row _toWire(Row r) => {
  for (final e in r.entries)
    e.key: _blobs.contains(e.key) && e.value != null
        ? base64Encode(e.value as List<int>)
        : e.value,
};

Row _fromWire(Row r) => {
  for (final e in r.entries)
    e.key: _blobs.contains(e.key) && e.value != null
        ? base64Decode(e.value as String)
        : e.value,
};

String _time(Object? v) =>
    (v is DateTime ? v : DateTime.parse('$v')).toUtc().toIso8601String();

String _key(Object? v) => userNameKey('${v ?? ''}');

/// Copia completa (sin cuentas ni contraseñas de administrador), lista para JSON.
Future<Row> exportSnapshot(SyncBackend b) async {
  final tables = {
    for (final t in [...syncColumns.keys, 'progress', 'learn_progress'])
      t: await b.rows(t),
  };
  final themeName = {for (final t in tables['themes']!) t['id']: t['name']};
  final userName = {for (final u in tables['users']!) u['id']: u['name']};
  final wordText = {for (final w in tables['words']!) w['id']: w['text']};
  Row stats(Row r) => {
    'user': userName[r['user_id']],
    'completed': r['completed'],
    'attempts': r['attempts'],
    'errors': r['errors'],
    'updated_at': _time(r['updated_at']),
  };
  return {
    'version': 1,
    for (final t in syncColumns.keys)
      t: [
        for (final r in tables[t]!)
          {
            ..._toWire({for (final c in syncColumns[t]!) c: r[c]}),
            if (t == 'users') 'theme': themeName[r['theme_id']],
          },
      ],
    'progress': [
      for (final r in tables['progress']!)
        if (wordText.containsKey(r['word_id']) &&
            userName.containsKey(r['user_id']))
          {...stats(r), 'word': wordText[r['word_id']], 'mode': r['mode']},
    ],
    'learn_progress': [
      for (final r in tables['learn_progress']!)
        if (userName.containsKey(r['user_id']))
          {...stats(r), 'item_key': r['item_key']},
    ],
  };
}

bool _same(Object? a, Object? b) {
  if (a is List && b is List) {
    if (a.length != b.length) return false;
    for (var i = 0; i < a.length; i++) {
      if (a[i] != b[i]) return false;
    }
    return true;
  }
  return a == b;
}

/// Guarda [snapshot] en [b]. No borra nada: lo que coincide se actualiza con lo
/// recibido, lo que falta se añade y el progreso se combina (nunca baja).
/// Repetirla da el mismo resultado. Con [content] incluye temas, palabras y
/// lecciones; sin él, solo perfiles y progreso.
Future<SyncResult> importSnapshot(
  SyncBackend b,
  Row snapshot, {
  required bool content,
}) async {
  if (snapshot['version'] != 1) {
    throw const FormatException('Versión de sincronización no compatible');
  }
  List<Row> list(String t) => [
    for (final r in snapshot[t] as List) (r as Map).cast<String, Object?>(),
  ];

  /// Inserta o actualiza cada fila según su clave natural. Las claves
  /// repetidas (palabras iguales) se emparejan por orden de aparición.
  Future<int> merge(
    String table,
    String natural, {
    String idColumn = 'id',
    Row Function(Row raw)? extra,
  }) async {
    var n = 0;
    // Las claves de lección distinguen mayúsculas; los nombres no.
    String keyOf(Object? v) => idColumn == 'key' ? '${v ?? ''}' : _key(v);
    final existing = <String, List<Row>>{};
    for (final r in await b.rows(table)) {
      (existing[keyOf(r[natural])] ??= []).add(r);
    }
    final used = <String, int>{};
    for (final raw in list(table)) {
      final k = keyOf(raw[natural]);
      if (k.isEmpty) continue;
      final i = used[k] = (used[k] ?? -1) + 1;
      // Los nombres de perfil no se repiten.
      if (table == 'users' && i > 0) continue;
      final data = {
        ..._fromWire({
          for (final c in syncColumns[table]!)
            if (raw.containsKey(c)) c: raw[c],
        }),
        ...?extra?.call(raw),
      };
      if (table == 'users') data['name'] = cleanUserName('${data['name']}');
      final olds = existing[k] ?? const <Row>[];
      if (i < olds.length) {
        final old = olds[i];
        if (data.entries.every((e) => _same(old[e.key], e.value))) continue;
        await b.update(table, idColumn, old[idColumn]!, data);
      } else {
        await b.insert(table, data);
      }
      n++;
    }
    return n;
  }

  var changed = 0;
  if (content) {
    changed += await merge('themes', 'name');
    changed += await merge('words', 'text');
    changed += await merge('learn_groups', 'key', idColumn: 'key');
    changed += await merge('learn_items', 'key', idColumn: 'key');
  }

  final themes = await b.rows('themes');
  final themeId = {for (final t in themes.reversed) _key(t['name']): t['id']};
  final oldTheme = {
    for (final u in await b.rows('users')) _key(u['name']): u['theme_id'],
  };
  final users = await merge(
    'users',
    'name',
    // Si aquí no existe su tema, conserva el que tenía (o el primero).
    extra: (raw) => {
      'theme_id':
          themeId[_key(raw['theme'])] ??
          oldTheme[_key(raw['name'])] ??
          themes.first['id'],
    },
  );

  final userId = {
    for (final u in await b.rows('users')) _key(u['name']): u['id'],
  };
  final wordId = {
    for (final w in (await b.rows('words')).reversed) _key(w['text']): w['id'],
  };

  var progress = 0;
  Future<void> mergeProgress(String table, List<String> ids) async {
    String k(Row r) => ids.map((c) => r[c]).join('|');
    final existing = {for (final r in await b.rows(table)) k(r): r};
    for (final raw in list(table)) {
      final row = <String, Object?>{
        'user_id': userId[_key(raw['user'])],
        if (table == 'progress') ...{
          'word_id': wordId[_key(raw['word'])],
          'mode': raw['mode'] as int,
        } else
          'item_key': raw['item_key'] as String,
      };
      // Usuario o palabra que aquí no existe (contenido sin sincronizar).
      if (row.values.contains(null)) continue;
      final old = existing[k(row)];
      var diff = old == null;
      for (final c in ['completed', 'attempts', 'errors']) {
        final now = raw[c] as int, before = (old?[c] as int?) ?? 0;
        row[c] = now > before ? now : before;
        if (row[c] != before) diff = true;
      }
      if (!diff) continue;
      final t = _time(raw['updated_at']);
      final before = old == null ? '' : _time(old['updated_at']);
      row['updated_at'] = t.compareTo(before) > 0 ? t : before;
      existing[k(row)] = row;
      await b.putProgress(table, row);
      progress++;
    }
  }

  await mergeProgress('progress', ['user_id', 'word_id', 'mode']);
  await mergeProgress('learn_progress', ['user_id', 'item_key']);
  return SyncResult(users, progress, changed);
}
