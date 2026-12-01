import 'package:flutter/foundation.dart';

/// API publicada (túnel de Cloudflare → `server/` en el servidor). Es la que
/// usan las compilaciones `--release`, incluida la web de Netlify.
const productionApiUrl = 'https://aleer-api.devsax.site';

/// Otra API al compilar: `--dart-define=API_URL=https://mi-servidor.com`.
const _apiUrl = String.fromEnvironment('API_URL');

/// `--dart-define=LOCAL_DB=true` arranca la primera vez sin conexión (SQLite);
/// después manda el modo que se elija en la app.
const localDb = bool.fromEnvironment('LOCAL_DB');

String get apiUrl {
  if (_apiUrl.isNotEmpty) return _apiUrl;
  if (kReleaseMode) return productionApiUrl;
  // El emulador de Android ve el localhost del PC como 10.0.2.2.
  final android = !kIsWeb && defaultTargetPlatform == TargetPlatform.android;
  return android ? 'http://10.0.2.2:8085' : 'http://localhost:8085';
}
