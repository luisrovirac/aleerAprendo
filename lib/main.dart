import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import 'config.dart';
import 'data/api_database.dart';
import 'data/database.dart';
import 'services/speech_service.dart';
import 'state/app_state.dart';
import 'theme/app_theme.dart';
import 'ui/app_card.dart';
import 'ui/shell/app_shell.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  // Mientras responde el servidor, que no se vea la página en blanco.
  runApp(
    MaterialApp(
      debugShowCheckedModeBanner: false,
      theme: AppTheme.light(),
      darkTheme: AppTheme.dark(),
      home: const Scaffold(body: Center(child: CircularProgressIndicator())),
    ),
  );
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
      localDb ? DataMode.offline : DataMode.online,
    ),
    themeMode: await AppState.savedThemeMode(local),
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

  static final _light = AppTheme.light();
  static final _dark = AppTheme.dark();

  @override
  Widget build(BuildContext context) => MaterialApp(
    title: 'A leer aprendo',
    debugShowCheckedModeBanner: false,
    theme: _light,
    darkTheme: _dark,
    themeMode: context.select<AppState, ThemeMode>((a) => a.themeMode),
    home: const AppShell(),
  );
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
    title: 'A leer aprendo',
    debugShowCheckedModeBanner: false,
    theme: AppTheme.light(),
    darkTheme: AppTheme.dark(),
    home: Builder(
      builder: (context) {
        final text = Theme.of(context).textTheme;
        return Scaffold(
          body: Center(
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(24),
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 440),
                child: AppCard(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const TintedIcon(Icons.cloud_off_outlined),
                      const SizedBox(height: 16),
                      Text(
                        'No se pudo conectar con el servidor',
                        style: text.titleLarge,
                      ),
                      const SizedBox(height: 8),
                      SelectableText(apiUrl, style: text.bodySmall),
                      const SizedBox(height: 4),
                      Text('$error', style: text.bodySmall),
                      const SizedBox(height: 24),
                      Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        children: [
                          FilledButton.icon(
                            onPressed: onRetry,
                            icon: const Icon(Icons.refresh, size: 18),
                            label: const Text('Reintentar'),
                          ),
                          OutlinedButton.icon(
                            onPressed: onOffline,
                            icon: const Icon(Icons.phone_android, size: 18),
                            label: const Text('Usar sin conexión'),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        );
      },
    ),
  );
}
