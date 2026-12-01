import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../models/models.dart';
import '../state/app_state.dart';
import 'admin/admin_login_screen.dart';
import 'admin/theme_form_screen.dart';
import 'widgets.dart';

/// Abre la gestión de temas. Si no hay sesión de admin, la pide antes y la
/// cierra al volver (los niños no pueden borrar temas por su cuenta).
Future<void> openThemesManager(BuildContext context) async {
  final app = context.read<AppState>();
  final wasAdmin = app.isAdmin;
  if (!wasAdmin) {
    final ok = await Navigator.push<bool>(
      context,
      MaterialPageRoute(builder: (_) => const AdminLoginScreen()),
    );
    if (ok != true || !context.mounted) return;
  }
  await Navigator.push(
    context,
    MaterialPageRoute(builder: (_) => const ThemesScreen()),
  );
  if (!wasAdmin) app.logoutAdmin();
}

/// Pantalla con la lista de temas: crear, editar y borrar.
class ThemesScreen extends StatelessWidget {
  const ThemesScreen({super.key});

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Temas')),
    body: const ThemeList(),
    floatingActionButton: FloatingActionButton.extended(
      icon: const Icon(Icons.add),
      label: const Text('Nuevo tema'),
      onPressed: () => Navigator.push(
        context,
        MaterialPageRoute(builder: (_) => const ThemeFormScreen()),
      ),
    ),
  );
}

/// Lista de temas (también es la pestaña "Temas" del panel de admin).
class ThemeList extends StatelessWidget {
  /// Dentro de la página con scroll del panel de administración.
  final bool embedded;
  const ThemeList({super.key, this.embedded = false});

  Future<void> _delete(BuildContext context, ThemeDef t) async {
    final app = context.read<AppState>();
    final messenger = ScaffoldMessenger.of(context);
    if (!await confirm(
      context,
      '¿Borrar el tema "${t.name}"? Sus usuarios pasarán a otro tema.',
    )) {
      return;
    }
    final ok = await app.db.deleteTheme(t.id!);
    if (!ok) {
      messenger.showSnackBar(
        const SnackBar(content: Text('Debe existir al menos un tema.')),
      );
    }
    await app.load();
  }

  @override
  Widget build(BuildContext context) {
    final themes = context.watch<AppState>().themes;
    return ListView(
      shrinkWrap: embedded,
      physics: embedded ? const NeverScrollableScrollPhysics() : null,
      padding: EdgeInsets.only(bottom: embedded ? 0 : 88),
      children: [
        for (final t in themes)
          ListTile(
            leading: Container(
              width: 48,
              height: 48,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                gradient: LinearGradient(
                  colors: [Color(t.color1), Color(t.color2)],
                ),
              ),
              child: Text(t.emoji, style: const TextStyle(fontSize: 26)),
            ),
            title: Text(
              t.name,
              style: const TextStyle(fontWeight: FontWeight.bold),
            ),
            subtitle: Text(
              '${t.decor}\n'
              'Trato: ${t.title.isEmpty ? '—' : t.title} · '
              '"${t.phraseFor(t.phraseAsk, null)}"',
            ),
            isThreeLine: true,
            onTap: () => Navigator.push(
              context,
              MaterialPageRoute(builder: (_) => ThemeFormScreen(theme: t)),
            ),
            trailing: IconButton(
              tooltip: 'Borrar',
              icon: const Icon(Icons.delete_outline),
              onPressed: () => _delete(context, t),
            ),
          ),
      ],
    );
  }
}
