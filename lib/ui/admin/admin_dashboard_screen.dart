import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../models/models.dart';
import '../../state/app_state.dart';
import '../user_editor_screen.dart';
import '../themes_screen.dart';
import '../widgets.dart';
import 'theme_form_screen.dart';
import 'word_form_screen.dart';

/// Panel de administración con CRUD de palabras, usuarios y temas.
class AdminDashboardScreen extends StatefulWidget {
  final String username;
  const AdminDashboardScreen({super.key, required this.username});

  @override
  State<AdminDashboardScreen> createState() => _AdminDashboardScreenState();
}

class _AdminDashboardScreenState extends State<AdminDashboardScreen> {
  List<Word> _words = [];
  List<AppUser> _users = [];
  Map<int, Map<GameMode, int>> _progress = {};
  bool _loading = true;

  AppState get _app => context.read<AppState>();

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final app = _app;
    await app.load();
    final words = await app.db.words();
    final users = await app.db.users();
    final progress = {
      for (final u in users) u.id!: await app.db.progressCounts(u.id!),
    };
    if (!mounted) return;
    setState(() {
      _words = words;
      _users = users;
      _progress = progress;
      _loading = false;
    });
  }

  Future<void> _push(Widget screen) async {
    await Navigator.push(context, MaterialPageRoute(builder: (_) => screen));
    _load();
  }

  // ---------- Palabras ----------

  Widget _wordsTab() {
    return ReorderableListView.builder(
      padding: const EdgeInsets.only(bottom: 88),
      itemCount: _words.length,
      onReorderItem: (from, to) async {
        setState(() => _words.insert(to, _words.removeAt(from)));
        await _app.db.reorderWords([for (final w in _words) w.id!]);
      },
      itemBuilder: (context, i) {
        final w = _words[i];
        return ListTile(
          key: ValueKey(w.id),
          leading: SizedBox(
            width: 44,
            height: 44,
            child: Center(child: WordPicture(word: w, size: 40)),
          ),
          title: Text(
            w.text,
            style: TextStyle(
              fontWeight: FontWeight.bold,
              decoration: w.active ? null : TextDecoration.lineThrough,
            ),
          ),
          subtitle: Text(
            '${i + 1}. ${w.syllables}${w.active ? '' : ' · inactiva'}',
          ),
          onTap: () => _push(WordFormScreen(word: w)),
          trailing: Padding(
            padding: const EdgeInsets.only(right: 28),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Switch(
                  value: w.active,
                  onChanged: (v) async {
                    w.active = v;
                    await _app.db.saveWord(w);
                    setState(() {});
                  },
                ),
                IconButton(
                  icon: const Icon(Icons.delete_outline),
                  onPressed: () async {
                    if (await confirm(
                      context,
                      '¿Borrar la palabra "${w.text}"?',
                    )) {
                      await _app.db.deleteWord(w.id!);
                      _load();
                    }
                  },
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  // ---------- Usuarios ----------

  Widget _usersTab() {
    final total = _words.where((w) => w.active).length;
    if (_users.isEmpty) {
      return const Center(child: Text('Aún no hay usuarios.'));
    }
    return ListView(
      padding: const EdgeInsets.only(bottom: 88),
      children: [
        for (final u in _users)
          ListTile(
            leading: Avatar(
              photo: u.photo,
              name: u.name,
              size: 48,
              color: Color(_app.themeById(u.themeId).accent),
            ),
            title: Text(
              u.name,
              style: const TextStyle(fontWeight: FontWeight.bold),
            ),
            subtitle: Text(
              '${_app.themeById(u.themeId).emoji} ${_app.themeById(u.themeId).name}\n'
              'Sílabas ${_progress[u.id]?[GameMode.syllables] ?? 0}/$total · '
              'Palabra ${_progress[u.id]?[GameMode.wholeWord] ?? 0}/$total · '
              'Elegir ${_progress[u.id]?[GameMode.listenChoose] ?? 0}/$total',
            ),
            isThreeLine: true,
            onTap: () => _push(UserEditorScreen(user: u)),
            trailing: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                IconButton(
                  tooltip: 'Reiniciar progreso',
                  icon: const Icon(Icons.restart_alt),
                  onPressed: () async {
                    if (await confirm(
                      context,
                      '¿Reiniciar el progreso de ${u.name}?',
                    )) {
                      await _app.db.resetProgress(u.id!);
                      _load();
                    }
                  },
                ),
                IconButton(
                  tooltip: 'Borrar',
                  icon: const Icon(Icons.delete_outline),
                  onPressed: () async {
                    if (await confirm(
                      context,
                      '¿Borrar a ${u.name} y todo su progreso?',
                    )) {
                      await _app.db.deleteUser(u.id!);
                      _load();
                    }
                  },
                ),
              ],
            ),
          ),
      ],
    );
  }

  // ---------- Cuenta ----------

  Future<void> _changePassword() async {
    final current = TextEditingController();
    final next = TextEditingController();
    final messenger = ScaffoldMessenger.of(context);
    final ok = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: const Text('Cambiar contraseña'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: current,
              obscureText: true,
              decoration: const InputDecoration(labelText: 'Contraseña actual'),
            ),
            TextField(
              controller: next,
              obscureText: true,
              decoration: const InputDecoration(
                labelText: 'Nueva (mínimo 6 caracteres)',
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(c, false),
            child: const Text('Cancelar'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(c, true),
            child: const Text('Cambiar'),
          ),
        ],
      ),
    );
    if (ok != true) return;
    if (next.text.length < 6 ||
        !await _app.db.checkAdmin(widget.username, current.text)) {
      messenger.showSnackBar(
        const SnackBar(
          content: Text(
            'No se cambió: contraseña actual incorrecta o nueva muy corta.',
          ),
        ),
      );
      return;
    }
    await _app.db.changeAdminPassword(widget.username, next.text);
    messenger.showSnackBar(
      const SnackBar(content: Text('Contraseña cambiada.')),
    );
  }

  @override
  Widget build(BuildContext context) {
    return DefaultTabController(
      length: 3,
      child: Builder(
        builder: (context) {
          return Scaffold(
            appBar: AppBar(
              title: const Text('Panel de administración'),
              actions: [
                IconButton(
                  tooltip: 'Cambiar contraseña',
                  icon: const Icon(Icons.key),
                  onPressed: _changePassword,
                ),
                IconButton(
                  tooltip: 'Salir',
                  icon: const Icon(Icons.logout),
                  onPressed: () => Navigator.pop(context),
                ),
              ],
              bottom: TabBar(
                tabs: [
                  Tab(
                    icon: const Icon(Icons.abc),
                    text: 'Palabras (${_words.length})',
                  ),
                  Tab(
                    icon: const Icon(Icons.people),
                    text: 'Usuarios (${_users.length})',
                  ),
                  const Tab(icon: Icon(Icons.palette), text: 'Temas'),
                ],
              ),
            ),
            body: _loading
                ? const Center(child: CircularProgressIndicator())
                : TabBarView(
                    children: [_wordsTab(), _usersTab(), const ThemeList()],
                  ),
            floatingActionButton: FloatingActionButton.extended(
              icon: const Icon(Icons.add),
              label: const Text('Añadir'),
              onPressed: () {
                switch (DefaultTabController.of(context).index) {
                  case 0:
                    _push(const WordFormScreen());
                  case 1:
                    _push(const UserEditorScreen());
                  default:
                    _push(const ThemeFormScreen());
                }
              },
            ),
          );
        },
      ),
    );
  }
}
