import 'package:aleer_core/sync.dart' show SyncResult;

import '../models/models.dart';

/// Error de datos con un mensaje para mostrar al usuario.
class DataException implements Exception {
  final String message;
  DataException(this.message);
  @override
  String toString() => message;
}

/// Operaciones de datos que usa la app. Implementaciones:
/// - `ApiDatabase` (lib/data/api_database.dart): servidor con PostgreSQL.
/// - `AppDatabase` (lib/data/database.dart): SQLite local (pruebas / sin servidor).
abstract class AppRepository {
  /// Comprueba la contraseña y, si es correcta, abre la sesión de admin.
  Future<bool> checkAdmin(String username, String password);

  /// Cierra la sesión de admin.
  void logoutAdmin();
  Future<void> changeAdminPassword(String username, String newPassword);

  Future<List<ThemeDef>> themes();
  Future<int> saveTheme(ThemeDef t);

  /// Borra un tema y pasa sus usuarios a otro. Falla si es el último tema.
  Future<bool> deleteTheme(int id);

  Future<List<AppUser>> users();
  Future<int> saveUser(AppUser u);
  Future<void> deleteUser(int id);

  Future<List<Word>> words({bool onlyActive = false});
  Future<int> saveWord(Word w);
  Future<void> deleteWord(int id);
  Future<void> reorderWords(List<int> idsInOrder);

  Future<Set<int>> completedWordIds(int userId, GameMode mode);
  Future<void> recordResult(int userId, int wordId, GameMode mode, int errors);
  Future<Map<GameMode, int>> progressCounts(int userId);

  /// Sin [mode] reinicia todo, incluidas vocales, letras y sílabas.
  Future<void> resetProgress(int userId, {GameMode? mode});

  // Vocales, letras y sílabas.
  Future<List<LearnGroup>> learnGroups();
  Future<List<LearnItem>> learnItems(String groupKey);
  Future<Set<String>> learnCompleted(int userId);
  Future<void> recordLearn(int userId, String itemKey, int errors);

  // Sincronización (ver packages/aleer_core/lib/sync.dart).
  Future<Map<String, Object?>> exportSync();

  /// [content]: también temas, palabras y lecciones.
  Future<SyncResult> importSync(
    Map<String, Object?> snapshot, {
    required bool content,
  });
}
