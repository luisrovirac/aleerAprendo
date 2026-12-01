import 'package:aleer_core/sync.dart' show SyncResult;
import 'package:flutter/material.dart';

import '../data/database.dart';
import '../data/repository.dart';
import '../models/models.dart';
import '../services/speech_service.dart';

/// Dónde se leen y guardan los datos.
enum DataMode {
  /// PostgreSQL, a través de la API.
  online,

  /// Archivo SQLite de este dispositivo.
  offline,
}

class AppState extends ChangeNotifier {
  /// SQLite de este dispositivo.
  final AppDatabase local;

  /// Servidor con PostgreSQL.
  final AppRepository remote;
  final SpeechService speech;

  DataMode _mode;
  ThemeMode _themeMode;

  AppState({
    required this.local,
    required this.remote,
    required this.speech,
    this._mode = DataMode.online,
    this._themeMode = ThemeMode.system,
  });

  static const _modeKey = 'data_mode';

  /// Último modo elegido en este dispositivo (o [fallback]).
  static Future<DataMode> savedMode(
    AppDatabase local,
    DataMode fallback,
  ) async {
    final s = await local.setting(_modeKey);
    return DataMode.values.firstWhere(
      (m) => m.name == s,
      orElse: () => fallback,
    );
  }

  static const _themeModeKey = 'theme_mode';

  /// Apariencia elegida en este dispositivo.
  static Future<ThemeMode> savedThemeMode(AppDatabase local) async {
    final s = await local.setting(_themeModeKey);
    return ThemeMode.values.firstWhere(
      (m) => m.name == s,
      orElse: () => ThemeMode.system,
    );
  }

  ThemeMode get themeMode => _themeMode;

  Future<void> setThemeMode(ThemeMode m) async {
    _themeMode = m;
    notifyListeners();
    await local.setSetting(_themeModeKey, m.name);
  }

  DataMode get mode => _mode;
  bool get isOffline => _mode == DataMode.offline;

  /// Datos del modo actual.
  AppRepository get db => isOffline ? local : remote;

  AppUser? user;
  List<ThemeDef> themes = [];

  /// Hay una sesión de administrador abierta (para editar temas, palabras…).
  bool isAdmin = false;

  /// Tema del usuario actual (o el primero si no hay usuario).
  ThemeDef get theme => themeById(user?.themeId);

  ThemeDef themeById(int? id) =>
      themes.firstWhere((t) => t.id == id, orElse: () => themes.first);

  Future<void> load() async {
    themes = await db.themes();
    notifyListeners();
  }

  /// Cambia de modo y lo recuerda. Si el otro modo no responde, no cambia nada.
  Future<void> setMode(DataMode m) async {
    if (m == _mode) return;
    final target = m == DataMode.offline ? local : remote;
    final newThemes = await target.themes();
    await local.setSetting(_modeKey, m.name);
    logoutAdmin();
    _mode = m;
    user = null;
    speech.setVoicePreference('', '');
    themes = newThemes;
    notifyListeners();
  }

  /// Copia los datos de [from] al otro modo, combinando (no borra nada).
  /// [content]: también temas, palabras y lecciones; hacia el servidor
  /// necesita [adminUser] y [adminPassword].
  Future<SyncResult> sync({
    required DataMode from,
    bool content = true,
    String adminUser = '',
    String adminPassword = '',
  }) async {
    final SyncResult result;
    if (from == DataMode.online) {
      result = await local.importSync(
        await remote.exportSync(),
        content: content,
      );
    } else {
      if (content && !await remote.checkAdmin(adminUser, adminPassword)) {
        throw DataException(
          'Usuario o contraseña de administrador incorrectos',
        );
      }
      try {
        result = await remote.importSync(
          await local.exportSync(),
          content: content,
        );
      } finally {
        if (content) remote.logoutAdmin();
      }
    }
    await load();
    return result;
  }

  /// Frase del tema actual dirigida al usuario actual (trato o nombre).
  String phrase(String text) => theme.phraseFor(text, user);

  Future<bool> loginAdmin(String username, String password) async {
    final ok = await db.checkAdmin(username, password);
    if (ok) isAdmin = true;
    return ok;
  }

  void logoutAdmin() {
    db.logoutAdmin();
    isAdmin = false;
  }

  void selectUser(AppUser? u) {
    user = u;
    speech.setVoicePreference(u?.ttsVoiceName ?? '', u?.ttsVoiceLocale ?? '');
    notifyListeners();
  }

  Future<void> saveUser(AppUser u) async {
    await db.saveUser(u);
    if (user?.id == u.id) {
      user = u;
      speech.setVoicePreference(u.ttsVoiceName, u.ttsVoiceLocale);
    }
    notifyListeners();
  }
}
