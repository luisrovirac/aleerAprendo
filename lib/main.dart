import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import 'data/api_database.dart';
import 'data/database.dart';
import 'services/speech_service.dart';
import 'state/app_state.dart';
import 'ui/profiles_screen.dart';

/// URL de la API (carpeta `server/`). Se cambia al compilar:
///   flutter run --dart-define=API_URL=https://mi-servidor.com
const _apiUrl = String.fromEnvironment('API_URL');

/// `--dart-define=LOCAL_DB=true` arranca la primera vez sin conexión (SQLite);
/// después manda el modo que se elija en la pantalla inicial.
const _localDb = bool.fromEnvironment('LOCAL_DB');

String get apiUrl {
  if (_apiUrl.isNotEmpty) return _apiUrl;
  // El emulador de Android ve el localhost del PC como 10.0.2.2.
  final android = !kIsWeb && defaultTargetPlatform == TargetPlatform.android;
  return android ? 'http://10.0.2.2:8085' : 'http://localhost:8085';
}

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await _start();
}

Future<void> _start() async {
  final local = _local ??= await AppDatabase.open();
  final state = AppState(
    local: local,
    remote: ApiDatabase(apiUrl),
    speech: SpeechService(),
    mode: await AppState.savedMode(
      local,
      _localDb ? DataMode.offline : DataMode.online,
    ),
  );
  try {
    await state.load();
  } catch (e) {
    runApp(
      _ConnectionErrorApp(
        error: e,
        onRetry: _start,
        onOffline: () async {
          await state.setMode(DataMode.offline);
          _run(state);
        },
      ),
    );
    return;
  }
  _run(state);
}

AppDatabase? _local;

void _run(AppState state) => runApp(
  ChangeNotifierProvider.value(value: state, child: const ALeerAprendoApp()),
);

class ALeerAprendoApp extends StatelessWidget {
  const ALeerAprendoApp({super.key});

  @override
  Widget build(BuildContext context) {
    final accent = Color(context.watch<AppState>().theme.accent);
    return MaterialApp(
      title: 'A leer aprendo',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        colorScheme: ColorScheme.fromSeed(seedColor: accent),
        useMaterial3: true,
      ),
      home: const ProfilesScreen(),
    );
  }
}

class _ConnectionErrorApp extends StatelessWidget {
  final Object error;
  final VoidCallback onRetry;
  final VoidCallback onOffline;
  const _ConnectionErrorApp({
    required this.error,
    required this.onRetry,
    required this.onOffline,
  });

  @override
  Widget build(BuildContext context) => MaterialApp(
    debugShowCheckedModeBanner: false,
    home: Scaffold(
      body: Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(Icons.cloud_off, size: 64),
              const SizedBox(height: 16),
              Text(
                'No se pudo conectar con el servidor',
                style: Theme.of(context).textTheme.titleLarge,
              ),
              const SizedBox(height: 8),
              SelectableText(apiUrl),
              const SizedBox(height: 8),
              Text('$error', textAlign: TextAlign.center),
              const SizedBox(height: 24),
              FilledButton.icon(
                onPressed: onRetry,
                icon: const Icon(Icons.refresh),
                label: const Text('Reintentar'),
              ),
              const SizedBox(height: 12),
              OutlinedButton.icon(
                onPressed: onOffline,
                icon: const Icon(Icons.phone_android),
                label: const Text('Usar sin conexión'),
              ),
            ],
          ),
        ),
      ),
    ),
  );
}
