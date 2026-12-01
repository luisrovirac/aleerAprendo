import 'dart:convert';
import 'dart:math';

import 'package:aleer_core/learn_seed.dart';
import 'package:aleer_core/sync.dart' as sync;
import 'package:crypto/crypto.dart';
import 'package:sqflite_common/sqlite_api.dart';

import '../core/syllables.dart';
import '../models/models.dart';
import 'db_factory.dart';
import 'repository.dart';
import 'seed.dart';

export 'seed.dart';

/// Base de datos SQLite en un archivo del dispositivo (modo sin conexión).
class AppDatabase implements AppRepository {
  final Database db;
  AppDatabase._(this.db);

  static Future<AppDatabase> open({
    DatabaseFactory? factory,
    String? path,
  }) async {
    final f = factory ?? platformDatabaseFactory();
    final dbPath = path ?? await platformDatabasePath(f, 'a_leer_aprendo.db');
    final db = await f.openDatabase(
      dbPath,
      options: OpenDatabaseOptions(
        version: 5,
        onCreate: _create,
        onUpgrade: _upgrade,
      ),
    );
    // La B se decía "bi" en bases antiguas; el contenido inicial ya es "be".
    await _fixLetterB(db);
    return AppDatabase._(db);
  }

  /// Corrige el nombre de la B allí donde se guardó como "bi" (inglés).
  static Future<void> _fixLetterB(Database db) async {
    await db.rawUpdate(
      "UPDATE learn_items SET speech = 'be', accept = 'be larga|be grande' "
      "WHERE text = 'b' AND group_key = 'l-a' AND is_word = 0",
    );
  }

  static Future<void> _upgrade(Database db, int from, int to) async {
    if (from < 2) {
      await db.execute(
        "ALTER TABLE words ADD COLUMN icon TEXT NOT NULL DEFAULT ''",
      );
    }
    if (from < 3) {
      await db.execute(
        "ALTER TABLE themes ADD COLUMN title TEXT NOT NULL DEFAULT ''",
      );
      await db.execute(
        'ALTER TABLE users ADD COLUMN address_mode INTEGER NOT NULL DEFAULT 0',
      );
      for (final (name, title, column, before, after) in seedThemeUpgrades) {
        await db.rawUpdate(
          'UPDATE themes SET $column = ?, '
          "title = CASE WHEN title = '' THEN ? ELSE title END "
          'WHERE name = ? AND $column = ?',
          [after, title, name, before],
        );
      }
    }
    if (from < 4) await _createLearn(db);
    if (from < 5) {
      await db.execute(
        'ALTER TABLE users ADD COLUMN auto_advance INTEGER NOT NULL DEFAULT 0',
      );
      await db.execute(
        "ALTER TABLE users ADD COLUMN tts_voice_name TEXT NOT NULL DEFAULT ''",
      );
      await db.execute(
        "ALTER TABLE users ADD COLUMN tts_voice_locale TEXT NOT NULL DEFAULT ''",
      );
    }
  }

  /// Vocales, letras y sílabas (con su contenido) y preferencias locales.
  static Future<void> _createLearn(Database db) async {
    await db.execute('''
        CREATE TABLE IF NOT EXISTS learn_groups(
          key TEXT PRIMARY KEY,
          section INTEGER NOT NULL,
          level TEXT NOT NULL,
          title TEXT NOT NULL,
          position INTEGER NOT NULL,
          item_count INTEGER NOT NULL
        )''');
    await db.execute('''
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
    await db.execute(
      '''
        CREATE INDEX IF NOT EXISTS learn_items_group ON learn_items(group_key)''',
    );
    await db.execute('''
        CREATE TABLE IF NOT EXISTS learn_progress(
          user_id INTEGER NOT NULL,
          item_key TEXT NOT NULL,
          completed INTEGER NOT NULL DEFAULT 0,
          attempts INTEGER NOT NULL DEFAULT 0,
          errors INTEGER NOT NULL DEFAULT 0,
          updated_at TEXT NOT NULL,
          PRIMARY KEY(user_id, item_key)
        )''');
    await db.execute(
      'CREATE TABLE settings(key TEXT PRIMARY KEY, value TEXT NOT NULL)',
    );
    final batch = db.batch();
    for (final g in learnSeed.groups) {
      batch.insert('learn_groups', g.toMap());
    }
    for (final i in learnSeed.items) {
      batch.insert('learn_items', i.toMap());
    }
    await batch.commit(noResult: true);
  }

  static Future<void> _create(Database db, int version) async {
    await db.execute('''
      CREATE TABLE themes(
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        name TEXT NOT NULL,
        emoji TEXT NOT NULL,
        decor TEXT NOT NULL,
        color1 INTEGER NOT NULL,
        color2 INTEGER NOT NULL,
        accent INTEGER NOT NULL,
        title TEXT NOT NULL DEFAULT '',
        phrase_ok TEXT NOT NULL,
        phrase_great TEXT NOT NULL,
        phrase_retry TEXT NOT NULL,
        phrase_ask TEXT NOT NULL
      )''');
    await db.execute('''
      CREATE TABLE users(
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        name TEXT NOT NULL,
        photo BLOB,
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
    await db.execute('''
      CREATE TABLE words(
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        text TEXT NOT NULL,
        syllables TEXT NOT NULL,
        emoji TEXT NOT NULL DEFAULT '',
        icon TEXT NOT NULL DEFAULT '',
        image BLOB,
        position INTEGER NOT NULL DEFAULT 0,
        active INTEGER NOT NULL DEFAULT 1
      )''');
    await db.execute('''
      CREATE TABLE progress(
        user_id INTEGER NOT NULL,
        word_id INTEGER NOT NULL,
        mode INTEGER NOT NULL,
        completed INTEGER NOT NULL DEFAULT 0,
        attempts INTEGER NOT NULL DEFAULT 0,
        errors INTEGER NOT NULL DEFAULT 0,
        updated_at TEXT NOT NULL,
        PRIMARY KEY(user_id, word_id, mode)
      )''');
    await db.execute('''
      CREATE TABLE admins(
        username TEXT PRIMARY KEY,
        salt TEXT NOT NULL,
        hash TEXT NOT NULL
      )''');

    for (final t in seedThemes()) {
      await db.insert('themes', t.toMap());
    }
    var pos = 0;
    for (final e in seedWords.entries) {
      await db.insert(
        'words',
        Word(
          text: e.key,
          syllables: syllabify(e.key).join('-'),
          emoji: e.value,
          position: pos++,
        ).toMap(),
      );
    }
    final salt = _newSalt();
    await db.insert('admins', {
      'username': defaultAdminUser,
      'salt': salt,
      'hash': _hash(salt, defaultAdminPassword),
    });
    await _createLearn(db);
  }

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

  @override
  void logoutAdmin() {}

  @override
  Future<bool> checkAdmin(String username, String password) async {
    final rows = await db.query(
      'admins',
      where: 'username = ?',
      whereArgs: [username.trim().toLowerCase()],
    );
    if (rows.isEmpty) return false;
    final r = rows.first;
    return _hash(r['salt'] as String, password) == r['hash'];
  }

  @override
  Future<void> changeAdminPassword(String username, String newPassword) async {
    final salt = _newSalt();
    await db.update(
      'admins',
      {'salt': salt, 'hash': _hash(salt, newPassword)},
      where: 'username = ?',
      whereArgs: [username.trim().toLowerCase()],
    );
  }

  // ---------- Temas ----------

  @override
  Future<List<ThemeDef>> themes() async =>
      (await db.query('themes', orderBy: 'id')).map(ThemeDef.fromMap).toList();

  @override
  Future<int> saveTheme(ThemeDef t) async {
    if (t.id == null) return t.id = await db.insert('themes', t.toMap());
    await db.update('themes', t.toMap(), where: 'id = ?', whereArgs: [t.id]);
    return t.id!;
  }

  /// Borra un tema y pasa sus usuarios a otro. Falla si es el último tema.
  @override
  Future<bool> deleteTheme(int id) async {
    final others = await db.query(
      'themes',
      columns: ['id'],
      where: 'id != ?',
      whereArgs: [id],
      orderBy: 'id',
      limit: 1,
    );
    if (others.isEmpty) return false;
    await db.update(
      'users',
      {'theme_id': others.first['id']},
      where: 'theme_id = ?',
      whereArgs: [id],
    );
    await db.delete('themes', where: 'id = ?', whereArgs: [id]);
    return true;
  }

  // ---------- Usuarios ----------

  @override
  Future<List<AppUser>> users() async => (await db.query(
    'users',
    orderBy: 'name COLLATE NOCASE',
  )).map(AppUser.fromMap).toList();

  @override
  Future<int> saveUser(AppUser u) async {
    u.name = cleanUserName(u.name);
    if (u.name.isEmpty) throw DataException(msgUserNameEmpty);
    final taken = (await db.query('users', columns: ['id', 'name'])).any(
      (r) =>
          r['id'] != u.id &&
          userNameKey(r['name'] as String) == userNameKey(u.name),
    );
    if (taken) throw DataException(msgUserNameTaken(u.name));
    if (u.id == null) return u.id = await db.insert('users', u.toMap());
    await db.update('users', u.toMap(), where: 'id = ?', whereArgs: [u.id]);
    return u.id!;
  }

  @override
  Future<void> deleteUser(int id) async {
    await db.delete('progress', where: 'user_id = ?', whereArgs: [id]);
    await db.delete('learn_progress', where: 'user_id = ?', whereArgs: [id]);
    await db.delete('users', where: 'id = ?', whereArgs: [id]);
  }

  // ---------- Palabras ----------

  @override
  Future<List<Word>> words({bool onlyActive = false}) async => (await db.query(
    'words',
    where: onlyActive ? 'active = 1' : null,
    orderBy: 'position, id',
  )).map(Word.fromMap).toList();

  @override
  Future<int> saveWord(Word w) async {
    if (w.id == null) {
      final max = await db.rawQuery('SELECT MAX(position) AS m FROM words');
      w.position = ((max.first['m'] as int?) ?? -1) + 1;
      return w.id = await db.insert('words', w.toMap());
    }
    await db.update('words', w.toMap(), where: 'id = ?', whereArgs: [w.id]);
    return w.id!;
  }

  @override
  Future<void> deleteWord(int id) async {
    await db.delete('progress', where: 'word_id = ?', whereArgs: [id]);
    await db.delete('words', where: 'id = ?', whereArgs: [id]);
  }

  @override
  Future<void> reorderWords(List<int> idsInOrder) async {
    final batch = db.batch();
    for (var i = 0; i < idsInOrder.length; i++) {
      batch.update(
        'words',
        {'position': i},
        where: 'id = ?',
        whereArgs: [idsInOrder[i]],
      );
    }
    await batch.commit(noResult: true);
  }

  // ---------- Progreso ----------

  @override
  Future<Set<int>> completedWordIds(int userId, GameMode mode) async {
    final rows = await db.query(
      'progress',
      columns: ['word_id'],
      where: 'user_id = ? AND mode = ? AND completed = 1',
      whereArgs: [userId, mode.index],
    );
    return rows.map((r) => r['word_id'] as int).toSet();
  }

  /// Registra que el usuario completó una palabra con [errors] fallos.
  @override
  Future<void> recordResult(
    int userId,
    int wordId,
    GameMode mode,
    int errors,
  ) async {
    final now = DateTime.now().toIso8601String();
    final updated = await db.rawUpdate(
      'UPDATE progress SET completed = 1, attempts = attempts + 1, '
      'errors = errors + ?, updated_at = ? '
      'WHERE user_id = ? AND word_id = ? AND mode = ?',
      [errors, now, userId, wordId, mode.index],
    );
    if (updated == 0) {
      await db.insert('progress', {
        'user_id': userId,
        'word_id': wordId,
        'mode': mode.index,
        'completed': 1,
        'attempts': 1,
        'errors': errors,
        'updated_at': now,
      });
    }
  }

  /// Palabras activas completadas por modalidad.
  @override
  Future<Map<GameMode, int>> progressCounts(int userId) async {
    final rows = await db.rawQuery(
      'SELECT p.mode AS mode, COUNT(*) AS c FROM progress p '
      'JOIN words w ON w.id = p.word_id AND w.active = 1 '
      'WHERE p.user_id = ? AND p.completed = 1 GROUP BY p.mode',
      [userId],
    );
    return {
      for (final m in GameMode.values) m: 0,
      for (final r in rows) GameMode.values[r['mode'] as int]: r['c'] as int,
    };
  }

  @override
  Future<void> resetProgress(int userId, {GameMode? mode}) async {
    await db.delete(
      'progress',
      where: mode == null ? 'user_id = ?' : 'user_id = ? AND mode = ?',
      whereArgs: mode == null ? [userId] : [userId, mode.index],
    );
    if (mode == null) {
      await db.delete(
        'learn_progress',
        where: 'user_id = ?',
        whereArgs: [userId],
      );
    }
  }

  // ---------- Preferencias de este dispositivo ----------

  Future<String?> setting(String key) async {
    final r = await db.query('settings', where: 'key = ?', whereArgs: [key]);
    return r.isEmpty ? null : r.first['value'] as String;
  }

  Future<void> setSetting(String key, String value) => db.insert('settings', {
    'key': key,
    'value': value,
  }, conflictAlgorithm: ConflictAlgorithm.replace);

  // ---------- Vocales, letras y sílabas ----------

  @override
  Future<List<LearnGroup>> learnGroups() async => (await db.query(
    'learn_groups',
    orderBy: 'position',
  )).map(LearnGroup.fromMap).toList();

  @override
  Future<List<LearnItem>> learnItems(String groupKey) async => (await db.query(
    'learn_items',
    where: 'group_key = ?',
    whereArgs: [groupKey],
    orderBy: 'position',
  )).map(LearnItem.fromMap).toList();

  @override
  Future<Set<String>> learnCompleted(int userId) async => (await db.query(
    'learn_progress',
    columns: ['item_key'],
    where: 'user_id = ? AND completed = 1',
    whereArgs: [userId],
  )).map((r) => r['item_key'] as String).toSet();

  @override
  Future<void> recordLearn(int userId, String itemKey, int errors) async {
    final now = DateTime.now().toIso8601String();
    final updated = await db.rawUpdate(
      'UPDATE learn_progress SET completed = 1, attempts = attempts + 1, '
      'errors = errors + ?, updated_at = ? WHERE user_id = ? AND item_key = ?',
      [errors, now, userId, itemKey],
    );
    if (updated == 0) {
      await db.insert('learn_progress', {
        'user_id': userId,
        'item_key': itemKey,
        'completed': 1,
        'attempts': 1,
        'errors': errors,
        'updated_at': now,
      });
    }
  }

  // ---------- Sincronización ----------

  @override
  Future<Map<String, Object?>> exportSync() =>
      db.transaction((t) => sync.exportSnapshot(_SqliteSync(t)));

  @override
  Future<sync.SyncResult> importSync(
    Map<String, Object?> snapshot, {
    required bool content,
  }) async {
    final result = await db.transaction(
      (t) => sync.importSnapshot(_SqliteSync(t), snapshot, content: content),
    );
    await _fixLetterB(db);
    return result;
  }
}

class _SqliteSync implements sync.SyncBackend {
  final Transaction t;
  _SqliteSync(this.t);

  @override
  Future<List<sync.Row>> rows(String table) => t.query(
    table,
    orderBy: switch (table) {
      'words' => 'position, id',
      'themes' || 'users' => 'id',
      _ => null,
    },
  );

  @override
  Future<void> insert(String table, sync.Row row) => t.insert(table, row);

  @override
  Future<void> update(String table, String idColumn, Object id, sync.Row row) =>
      t.update(table, row, where: '$idColumn = ?', whereArgs: [id]);

  @override
  Future<void> putProgress(String table, sync.Row row) =>
      t.insert(table, row, conflictAlgorithm: ConflictAlgorithm.replace);
}
