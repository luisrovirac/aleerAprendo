import 'dart:convert';
import 'dart:math';
import 'dart:typed_data';

import 'package:aleer_core/learn_seed.dart';
import 'package:aleer_core/models.dart';
import 'package:aleer_core/seed.dart';
import 'package:aleer_core/syllables.dart';
import 'package:aleer_core/sync.dart' as sync;
import 'package:crypto/crypto.dart';
import 'package:postgres/postgres.dart';

/// Nombre de perfil vacío o repetido.
class UserNameException implements Exception {
  final String message;
  UserNameException(this.message);
  @override
  String toString() => message;
}

/// Columnas que se aceptan desde el cliente para cada tabla.
const _columns = {
  'themes': [
    'name', 'emoji', 'decor', 'color1', 'color2', 'accent', 'title', //
    'phrase_ok', 'phrase_great', 'phrase_retry', 'phrase_ask',
  ],
  'users': [
    'name', 'photo', 'theme_id', 'letter_case', 'error_mode', //
    'image_mode', 'flexible', 'helper_buttons', 'address_mode', //
    'auto_advance', 'tts_voice_name', 'tts_voice_locale',
  ],
  'words': [
    'text',
    'syllables',
    'emoji',
    'icon',
    'image',
    'position',
    'active',
  ],
};
const _blobColumns = {'photo', 'image'};

/// Acceso a PostgreSQL. Las filas salen como mapas con los mismos nombres de
/// columna que usan los modelos de la app (`toMap` / `fromMap`).
class Store {
  final Pool pool;
  Store(this.pool);

  /// [adminPassword]: contraseña del administrador si aún no existe ninguno.
  static Future<Store> open(
    String url, {
    String adminPassword = defaultAdminPassword,
  }) async {
    final store = Store(Pool.withUrl(url));
    await store._migrate(adminPassword);
    return store;
  }

  Future<void> close() => pool.close();

  Future<void> _migrate(String adminPassword) async {
    await pool.runTx((s) async {
      await s.execute('''
        CREATE TABLE IF NOT EXISTS themes(
          id SERIAL PRIMARY KEY,
          name TEXT NOT NULL,
          emoji TEXT NOT NULL,
          decor TEXT NOT NULL,
          color1 BIGINT NOT NULL,
          color2 BIGINT NOT NULL,
          accent BIGINT NOT NULL,
          title TEXT NOT NULL DEFAULT '',
          phrase_ok TEXT NOT NULL,
          phrase_great TEXT NOT NULL,
          phrase_retry TEXT NOT NULL,
          phrase_ask TEXT NOT NULL
        )''');
      await s.execute('''
        CREATE TABLE IF NOT EXISTS users(
          id SERIAL PRIMARY KEY,
          name TEXT NOT NULL,
          photo BYTEA,
          theme_id INTEGER NOT NULL,
          letter_case INTEGER NOT NULL DEFAULT 0,
          error_mode INTEGER NOT NULL DEFAULT 0,
          image_mode INTEGER NOT NULL DEFAULT 0,
          flexible INTEGER NOT NULL DEFAULT 1,
          helper_buttons INTEGER NOT NULL DEFAULT 0,
          address_mode INTEGER NOT NULL DEFAULT 0,
          auto_advance INTEGER NOT NULL DEFAULT 0,
          tts_voice_name TEXT NOT NULL DEFAULT '',
          tts_voice_locale TEXT NOT NULL DEFAULT ''
        )''');
      await s.execute('''
        CREATE TABLE IF NOT EXISTS words(
          id SERIAL PRIMARY KEY,
          text TEXT NOT NULL,
          syllables TEXT NOT NULL,
          emoji TEXT NOT NULL DEFAULT '',
          icon TEXT NOT NULL DEFAULT '',
          image BYTEA,
          position INTEGER NOT NULL DEFAULT 0,
          active INTEGER NOT NULL DEFAULT 1
        )''');
      await s.execute('''
        CREATE TABLE IF NOT EXISTS progress(
          user_id INTEGER NOT NULL REFERENCES users(id) ON DELETE CASCADE,
          word_id INTEGER NOT NULL REFERENCES words(id) ON DELETE CASCADE,
          mode INTEGER NOT NULL,
          completed INTEGER NOT NULL DEFAULT 0,
          attempts INTEGER NOT NULL DEFAULT 0,
          errors INTEGER NOT NULL DEFAULT 0,
          updated_at TIMESTAMPTZ NOT NULL DEFAULT now(),
          PRIMARY KEY(user_id, word_id, mode)
        )''');
      await s.execute('''
        CREATE TABLE IF NOT EXISTS admins(
          username TEXT PRIMARY KEY,
          salt TEXT NOT NULL,
          hash TEXT NOT NULL
        )''');
      await s.execute('''
        CREATE TABLE IF NOT EXISTS learn_groups(
          key TEXT PRIMARY KEY,
          section INTEGER NOT NULL,
          level TEXT NOT NULL,
          title TEXT NOT NULL,
          position INTEGER NOT NULL,
          item_count INTEGER NOT NULL
        )''');
      await s.execute('''
        CREATE TABLE IF NOT EXISTS learn_items(
          key TEXT PRIMARY KEY,
          group_key TEXT NOT NULL,
          is_word INTEGER NOT NULL,
          text TEXT NOT NULL,
          speech TEXT NOT NULL,
          accept TEXT NOT NULL DEFAULT '',
          syllables TEXT NOT NULL DEFAULT '',
          emoji TEXT NOT NULL DEFAULT '',
          position INTEGER NOT NULL
        )''');
      await s.execute(
        '''
        CREATE INDEX IF NOT EXISTS learn_items_group ON learn_items(group_key)''',
      );
      await s.execute('''
        CREATE TABLE IF NOT EXISTS learn_progress(
          user_id INTEGER NOT NULL REFERENCES users(id) ON DELETE CASCADE,
          item_key TEXT NOT NULL,
          completed INTEGER NOT NULL DEFAULT 0,
          attempts INTEGER NOT NULL DEFAULT 0,
          errors INTEGER NOT NULL DEFAULT 0,
          updated_at TIMESTAMPTZ NOT NULL DEFAULT now(),
          PRIMARY KEY(user_id, item_key)
        )''');

      // Columnas añadidas después de la primera versión.
      await s.execute(
        "ALTER TABLE themes ADD COLUMN IF NOT EXISTS title TEXT NOT NULL DEFAULT ''",
      );
      await s.execute(
        'ALTER TABLE users ADD COLUMN IF NOT EXISTS address_mode INTEGER NOT NULL DEFAULT 0',
      );
      await s.execute(
        'ALTER TABLE users ADD COLUMN IF NOT EXISTS auto_advance INTEGER NOT NULL DEFAULT 0',
      );
      await s.execute(
        "ALTER TABLE users ADD COLUMN IF NOT EXISTS tts_voice_name TEXT NOT NULL DEFAULT ''",
      );
      await s.execute(
        "ALTER TABLE users ADD COLUMN IF NOT EXISTS tts_voice_locale TEXT NOT NULL DEFAULT ''",
      );
      // Temas iniciales antiguos: el trato pasa de la frase a `{trato}`.
      for (final (name, title, column, before, after) in seedThemeUpgrades) {
        await s.execute(
          Sql.named(
            'UPDATE themes SET $column = @after, '
            "title = CASE WHEN title = '' THEN @title ELSE title END "
            'WHERE name = @name AND $column = @before',
          ),
          parameters: {
            'name': name,
            'title': title,
            'before': before,
            'after': after,
          },
        );
      }

      // Datos iniciales solo la primera vez (tablas vacías).
      final themes = await s.execute('SELECT COUNT(*) FROM themes');
      if (themes.first[0] == 0) {
        for (final t in seedThemes()) {
          await _insert(s, 'themes', t.toMap());
        }
      }
      final words = await s.execute('SELECT COUNT(*) FROM words');
      if (words.first[0] == 0) {
        var pos = 0;
        for (final e in seedWords.entries) {
          await _insert(
            s,
            'words',
            Word(
              text: e.key,
              syllables: syllabify(e.key).join('-'),
              emoji: e.value,
              position: pos++,
            ).toMap(),
          );
        }
      }
      final learn = await s.execute('SELECT COUNT(*) FROM learn_groups');
      if (learn.first[0] == 0) {
        await _insertMany(s, 'learn_groups', [
          for (final g in learnSeed.groups) g.toMap(),
        ]);
        await _insertMany(s, 'learn_items', [
          for (final i in learnSeed.items) i.toMap(),
        ]);
      }
      // La B se decía "bi" en bases antiguas; el contenido inicial ya es "be".
      await s.execute(
        "UPDATE learn_items SET speech = 'be', accept = 'be larga|be grande' "
        "WHERE text = 'b' AND group_key = 'l-a' AND is_word = 0",
      );
      final admins = await s.execute('SELECT COUNT(*) FROM admins');
      if (admins.first[0] == 0) {
        final salt = _newSalt();
        await s.execute(
          Sql.named('INSERT INTO admins VALUES (@u, @s, @h)'),
          parameters: {
            'u': defaultAdminUser,
            's': salt,
            'h': _hash(salt, adminPassword),
          },
        );
      }
    });
  }

  // ---------- utilidades ----------

  /// Inserta muchas filas con las mismas columnas, por lotes.
  static Future<void> _insertMany(
    Session s,
    String table,
    List<Map<String, Object?>> rows,
  ) async {
    const size = 500;
    for (var from = 0; from < rows.length; from += size) {
      final chunk = rows.skip(from).take(size).toList();
      final cols = chunk.first.keys.toList();
      final values = [
        for (var i = 0; i < chunk.length; i++)
          '(${cols.map((c) => '@$c$i').join(', ')})',
      ].join(', ');
      await s.execute(
        Sql.named('INSERT INTO $table (${cols.join(', ')}) VALUES $values'),
        parameters: {
          for (var i = 0; i < chunk.length; i++)
            for (final c in cols) '$c$i': chunk[i][c],
        },
      );
    }
  }

  static Object? _param(String col, Object? v) {
    if (_blobColumns.contains(col)) {
      return TypedValue(
        Type.byteArray,
        v == null ? null : Uint8List.fromList(v as List<int>),
      );
    }
    return v;
  }

  static Map<String, Object?> _clean(String table, Map<String, Object?> m) => {
    for (final c in _columns[table]!)
      if (m.containsKey(c)) c: _param(c, m[c]),
  };

  static Future<int> _insert(
    Session s,
    String table,
    Map<String, Object?> data,
  ) async {
    final m = _clean(table, data);
    final cols = m.keys.toList();
    final r = await s.execute(
      Sql.named(
        'INSERT INTO $table (${cols.join(', ')}) '
        'VALUES (${cols.map((c) => '@$c').join(', ')}) RETURNING id',
      ),
      parameters: m,
    );
    return r.first[0] as int;
  }

  Future<bool> _update(String table, int id, Map<String, Object?> data) async {
    final m = _clean(table, data);
    if (m.isEmpty) return false;
    final r = await pool.execute(
      Sql.named(
        'UPDATE $table SET ${m.keys.map((c) => '$c = @$c').join(', ')} '
        'WHERE id = @id',
      ),
      parameters: {...m, 'id': id},
    );
    return r.affectedRows > 0;
  }

  static List<Map<String, Object?>> _rows(Result r) => [
    for (final row in r) row.toColumnMap(),
  ];

  static String _newSalt() {
    final r = Random.secure();
    return List.generate(
      16,
      (_) => r.nextInt(256).toRadixString(16).padLeft(2, '0'),
    ).join();
  }

  static String _hash(String salt, String password) =>
      sha256.convert(utf8.encode('$salt:$password')).toString();

  // ---------- Admin ----------

  Future<bool> checkAdmin(String username, String password) async {
    final r = await pool.execute(
      Sql.named('SELECT salt, hash FROM admins WHERE username = @u'),
      parameters: {'u': username.trim().toLowerCase()},
    );
    if (r.isEmpty) return false;
    return _hash(r.first[0] as String, password) == r.first[1];
  }

  Future<void> changeAdminPassword(String username, String password) async {
    final salt = _newSalt();
    await pool.execute(
      Sql.named('UPDATE admins SET salt = @s, hash = @h WHERE username = @u'),
      parameters: {
        's': salt,
        'h': _hash(salt, password),
        'u': username.trim().toLowerCase(),
      },
    );
  }

  // ---------- Temas ----------

  Future<List<Map<String, Object?>>> themes() async =>
      _rows(await pool.execute('SELECT * FROM themes ORDER BY id'));

  Future<int> createTheme(Map<String, Object?> m) => _insert(pool, 'themes', m);

  Future<bool> updateTheme(int id, Map<String, Object?> m) =>
      _update('themes', id, m);

  /// Borra un tema y pasa sus usuarios a otro. Falla si es el último tema.
  Future<bool> deleteTheme(int id) => pool.runTx((s) async {
    final other = await s.execute(
      Sql.named('SELECT id FROM themes WHERE id <> @id ORDER BY id LIMIT 1'),
      parameters: {'id': id},
    );
    if (other.isEmpty) return false;
    await s.execute(
      Sql.named('UPDATE users SET theme_id = @o WHERE theme_id = @id'),
      parameters: {'o': other.first[0], 'id': id},
    );
    await s.execute(
      Sql.named('DELETE FROM themes WHERE id = @id'),
      parameters: {'id': id},
    );
    return true;
  });

  // ---------- Usuarios ----------

  Future<List<Map<String, Object?>>> users() async =>
      _rows(await pool.execute('SELECT * FROM users ORDER BY lower(name), id'));

  /// Limpia el nombre y comprueba que exista y no esté repetido.
  /// Lanza [UserNameException] si no es válido.
  Future<Map<String, Object?>> _checkUserName(
    Session s,
    Map<String, Object?> m, {
    int? id,
    bool required = true,
  }) async {
    if (!m.containsKey('name') && !required) return m;
    final name = cleanUserName('${m['name'] ?? ''}');
    if (name.isEmpty) throw UserNameException(msgUserNameEmpty);
    final r = await s.execute(
      Sql.named(
        "SELECT 1 FROM users WHERE lower(regexp_replace(trim(name), '\\s+', ' ', 'g')) = @k "
        'AND id <> @id LIMIT 1',
      ),
      parameters: {'k': userNameKey(name), 'id': id ?? -1},
    );
    if (r.isNotEmpty) throw UserNameException(msgUserNameTaken(name));
    return {...m, 'name': name};
  }

  Future<int> createUser(Map<String, Object?> m) =>
      pool.runTx((s) async => _insert(s, 'users', await _checkUserName(s, m)));

  Future<bool> updateUser(int id, Map<String, Object?> m) async {
    final checked = await pool.run(
      (s) => _checkUserName(s, m, id: id, required: false),
    );
    return _update('users', id, checked);
  }

  Future<void> deleteUser(int id) async => pool.execute(
    Sql.named('DELETE FROM users WHERE id = @id'),
    parameters: {'id': id},
  );

  // ---------- Palabras ----------

  Future<List<Map<String, Object?>>> words({bool onlyActive = false}) async =>
      _rows(
        await pool.execute(
          'SELECT * FROM words ${onlyActive ? 'WHERE active = 1' : ''} '
          'ORDER BY position, id',
        ),
      );

  Future<int> createWord(Map<String, Object?> m) => pool.runTx((s) async {
    final max = await s.execute(
      'SELECT COALESCE(MAX(position), -1) + 1 FROM words',
    );
    return _insert(s, 'words', {...m, 'position': max.first[0]});
  });

  Future<bool> updateWord(int id, Map<String, Object?> m) =>
      _update('words', id, m);

  Future<void> deleteWord(int id) async => pool.execute(
    Sql.named('DELETE FROM words WHERE id = @id'),
    parameters: {'id': id},
  );

  Future<void> reorderWords(List<int> ids) => pool.runTx((s) async {
    for (var i = 0; i < ids.length; i++) {
      await s.execute(
        Sql.named('UPDATE words SET position = @p WHERE id = @id'),
        parameters: {'p': i, 'id': ids[i]},
      );
    }
  });

  // ---------- Progreso ----------

  Future<List<int>> completedWordIds(int userId, int mode) async {
    final r = await pool.execute(
      Sql.named(
        'SELECT word_id FROM progress '
        'WHERE user_id = @u AND mode = @m AND completed = 1',
      ),
      parameters: {'u': userId, 'm': mode},
    );
    return [for (final row in r) row[0] as int];
  }

  Future<void> recordResult(int userId, int wordId, int mode, int errors) =>
      pool.execute(
        Sql.named('''
          INSERT INTO progress (user_id, word_id, mode, completed, attempts, errors, updated_at)
          VALUES (@u, @w, @m, 1, 1, @e, now())
          ON CONFLICT (user_id, word_id, mode) DO UPDATE SET
            completed = 1,
            attempts = progress.attempts + 1,
            errors = progress.errors + EXCLUDED.errors,
            updated_at = now()'''),
        parameters: {'u': userId, 'w': wordId, 'm': mode, 'e': errors},
      );

  /// Palabras activas completadas, por modalidad (índice de `GameMode`).
  Future<Map<String, int>> progressCounts(int userId) async {
    final r = await pool.execute(
      Sql.named(
        'SELECT p.mode, COUNT(*) FROM progress p '
        'JOIN words w ON w.id = p.word_id AND w.active = 1 '
        'WHERE p.user_id = @u AND p.completed = 1 GROUP BY p.mode',
      ),
      parameters: {'u': userId},
    );
    return {for (final row in r) '${row[0]}': row[1] as int};
  }

  /// Sin [mode] reinicia todo, incluidas vocales, letras y sílabas.
  Future<void> resetProgress(int userId, {int? mode}) => pool.runTx((s) async {
    await s.execute(
      Sql.named(
        'DELETE FROM progress WHERE user_id = @u'
        '${mode == null ? '' : ' AND mode = @m'}',
      ),
      parameters: {'u': userId, if (mode != null) 'm': mode},
    );
    if (mode == null) {
      await s.execute(
        Sql.named('DELETE FROM learn_progress WHERE user_id = @u'),
        parameters: {'u': userId},
      );
    }
  });

  // ---------- Vocales, letras y sílabas ----------

  Future<List<Map<String, Object?>>> learnGroups() async =>
      _rows(await pool.execute('SELECT * FROM learn_groups ORDER BY position'));

  Future<List<Map<String, Object?>>> learnItems(String group) async => _rows(
    await pool.execute(
      Sql.named(
        'SELECT * FROM learn_items WHERE group_key = @g ORDER BY position',
      ),
      parameters: {'g': group},
    ),
  );

  Future<List<String>> learnCompleted(int userId) async {
    final r = await pool.execute(
      Sql.named(
        'SELECT item_key FROM learn_progress '
        'WHERE user_id = @u AND completed = 1',
      ),
      parameters: {'u': userId},
    );
    return [for (final row in r) row[0] as String];
  }

  Future<void> recordLearn(int userId, String itemKey, int errors) =>
      pool.execute(
        Sql.named('''
          INSERT INTO learn_progress (user_id, item_key, completed, attempts, errors)
          VALUES (@u, @k, 1, 1, @e)
          ON CONFLICT (user_id, item_key) DO UPDATE SET
            completed = 1,
            attempts = learn_progress.attempts + 1,
            errors = learn_progress.errors + EXCLUDED.errors,
            updated_at = now()'''),
        parameters: {'u': userId, 'k': itemKey, 'e': errors},
      );

  // ---------- Sincronización ----------

  Future<Map<String, Object?>> exportSync() =>
      pool.runTx((s) => sync.exportSnapshot(_PgSync(s)));

  /// [content]: también temas, palabras y lecciones (la API exige admin).
  Future<sync.SyncResult> importSync(
    Map<String, Object?> snapshot, {
    required bool content,
  }) => pool.runTx((s) async {
    final result = await sync.importSnapshot(
      _PgSync(s),
      snapshot,
      content: content,
    );
    await s.execute(
      "UPDATE learn_items SET speech = 'be', accept = 'be larga|be grande' "
      "WHERE text = 'b' AND group_key = 'l-a' AND is_word = 0",
    );
    return result;
  });
}

class _PgSync implements sync.SyncBackend {
  final Session s;
  _PgSync(this.s);

  static Map<String, Object?> _params(Map<String, Object?> row) => {
    for (final e in row.entries) e.key: Store._param(e.key, e.value),
  };

  @override
  Future<List<sync.Row>> rows(String table) async {
    final order = switch (table) {
      'words' => ' ORDER BY position, id',
      'themes' || 'users' => ' ORDER BY id',
      _ => '',
    };
    return Store._rows(await s.execute('SELECT * FROM $table$order'));
  }

  @override
  Future<void> insert(String table, sync.Row row) => s.execute(
    Sql.named(
      'INSERT INTO $table (${row.keys.join(', ')}) '
      'VALUES (${row.keys.map((c) => '@$c').join(', ')})',
    ),
    parameters: _params(row),
  );

  @override
  Future<void> update(String table, String idColumn, Object id, sync.Row row) =>
      s.execute(
        Sql.named(
          'UPDATE $table SET ${row.keys.map((c) => '$c = @$c').join(', ')} '
          'WHERE $idColumn = @where_id',
        ),
        parameters: {..._params(row), 'where_id': id},
      );

  @override
  Future<void> putProgress(String table, sync.Row row) {
    const stats = ['completed', 'attempts', 'errors', 'updated_at'];
    final ids = row.keys.where((c) => !stats.contains(c));
    return s.execute(
      Sql.named(
        'INSERT INTO $table (${row.keys.join(', ')}) '
        'VALUES (${row.keys.map((c) => '@$c').join(', ')}) '
        'ON CONFLICT (${ids.join(', ')}) DO UPDATE SET '
        '${stats.map((c) => '$c = EXCLUDED.$c').join(', ')}',
      ),
      parameters: {
        ...row,
        'updated_at': DateTime.parse(row['updated_at'] as String),
      },
    );
  }
}
