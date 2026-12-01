import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../models/models.dart';
import '../state/app_state.dart';
import '../theme/app_colors.dart';
import 'app_card.dart';
import 'bento_grid.dart';
import 'page_header.dart';
import 'user_editor_screen.dart';
import 'widgets.dart';

/// Pantalla inicial: "¿Quién va a leer?"
class ProfilesScreen extends StatefulWidget {
  const ProfilesScreen({super.key, required this.onOpen, required this.onData});

  final ValueChanged<AppUser> onOpen;

  /// Ir a "Datos y conexión".
  final VoidCallback onData;

  @override
  State<ProfilesScreen> createState() => _ProfilesScreenState();
}

class _ProfilesScreenState extends State<ProfilesScreen> {
  List<AppUser>? _users;
  bool _failed = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final app = context.read<AppState>();
    try {
      await app.load();
      final users = await app.db.users();
      if (mounted) {
        setState(() {
          _users = users;
          _failed = false;
        });
      }
    } catch (e) {
      debugPrint('No se pudieron cargar los perfiles: $e');
      if (mounted) setState(() => _failed = true);
    }
  }

  Future<void> _create() async {
    await Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => const UserEditorScreen()),
    );
    if (mounted) _load();
  }

  Widget _error() => AppCard(
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'No se pudo conectar con el servidor',
          style: Theme.of(context).textTheme.titleMedium,
        ),
        const SizedBox(height: 4),
        const Text('Reintenta o cambia a "Sin conexión".'),
        const SizedBox(height: 16),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            FilledButton.icon(
              onPressed: _load,
              icon: const Icon(Icons.refresh, size: 18),
              label: const Text('Reintentar'),
            ),
            OutlinedButton(
              onPressed: widget.onData,
              child: const Text('Datos y conexión'),
            ),
          ],
        ),
      ],
    ),
  );

  Widget _profile(AppState app, AppUser u) {
    final c = context.colors;
    final text = Theme.of(context).textTheme;
    final theme = app.themeById(u.themeId);
    return AppCard(
      onTap: () => widget.onOpen(u),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Avatar(
                photo: u.photo,
                name: u.name,
                size: 64,
                color: Color(theme.accent),
              ),
              const Spacer(),
              Text(theme.emoji, style: const TextStyle(fontSize: 32)),
            ],
          ),
          const Spacer(),
          Text(
            u.name,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: text.titleLarge,
          ),
          Row(
            children: [
              Expanded(
                child: Text(
                  theme.name,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: text.bodySmall,
                ),
              ),
              Icon(Icons.arrow_forward, size: 16, color: c.textMuted),
            ],
          ),
        ],
      ),
    );
  }

  Widget _new() {
    final text = Theme.of(context).textTheme;
    return AppCard(
      onTap: _create,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const TintedIcon(Icons.add, size: 64),
          const Spacer(),
          Text('Nuevo perfil', style: text.titleLarge),
          Text('Añade a otro lector', style: text.bodySmall),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final app = context.watch<AppState>();
    final users = _users;
    return Scaffold(
      body: ListView(
        padding: pagePadding(context),
        children: [
          PageHeader(
            title: '¿Quién va a leer?',
            subtitle: 'Elige un perfil para empezar.',
            crumbs: const ['Menú', 'Perfiles'],
            actions: [
              OutlinedButton.icon(
                onPressed: widget.onData,
                icon: Icon(
                  app.isOffline
                      ? Icons.phone_android
                      : Icons.cloud_done_outlined,
                  size: 18,
                ),
                label: Text(app.isOffline ? 'Sin conexión' : 'En línea'),
              ),
            ],
          ),
          const SizedBox(height: 28),
          if (_failed)
            _error()
          else if (users == null)
            const Padding(
              padding: EdgeInsets.all(48),
              child: Center(child: CircularProgressIndicator()),
            )
          else
            BentoGrid(
              items: [
                for (final u in users)
                  BentoItem(height: 176, child: _profile(app, u)),
                BentoItem(height: 176, child: _new()),
              ],
            ),
        ],
      ),
    );
  }
}
