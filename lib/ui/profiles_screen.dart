import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../models/models.dart';
import '../state/app_state.dart';
import 'admin/admin_login_screen.dart';
import 'data_mode_bar.dart';
import 'home_screen.dart';
import 'user_editor_screen.dart';
import 'widgets.dart';

/// Pantalla inicial: "¿Quién va a leer?"
class ProfilesScreen extends StatefulWidget {
  const ProfilesScreen({super.key});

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

  Future<void> _open(AppUser u) async {
    final app = context.read<AppState>();
    app.selectUser(u);
    await Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => const HomeScreen()),
    );
    app.selectUser(null);
    _load();
  }

  Future<void> _create() async {
    await Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => const UserEditorScreen()),
    );
    _load();
  }

  @override
  Widget build(BuildContext context) {
    final app = context.watch<AppState>();
    final users = _users;
    return Scaffold(
      body: ThemedBackground(
        theme: app.theme,
        child: SafeArea(
          child: Column(
            children: [
              Align(
                alignment: Alignment.topRight,
                child: IconButton(
                  tooltip: 'Administración',
                  icon: const Icon(Icons.lock_outline),
                  onPressed: () async {
                    await Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder: (_) => const AdminLoginScreen(),
                      ),
                    );
                    app.logoutAdmin();
                    _load();
                  },
                ),
              ),
              const Text('📖', style: TextStyle(fontSize: 56)),
              Text(
                'A leer aprendo',
                style: Theme.of(context).textTheme.headlineLarge?.copyWith(
                  fontWeight: FontWeight.w900,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                '¿Quién va a leer?',
                style: Theme.of(context).textTheme.titleLarge,
              ),
              const SizedBox(height: 8),
              DataModeBar(onChanged: _load),
              const SizedBox(height: 8),
              Expanded(
                child: _failed
                    ? Center(
                        child: Panel(
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              const Text(
                                'No se pudo conectar con el servidor.\n'
                                'Reintenta o cambia a "Sin conexión".',
                                textAlign: TextAlign.center,
                              ),
                              TextButton.icon(
                                onPressed: _load,
                                icon: const Icon(Icons.refresh),
                                label: const Text('Reintentar'),
                              ),
                            ],
                          ),
                        ),
                      )
                    : users == null
                    ? const Center(child: CircularProgressIndicator())
                    : SingleChildScrollView(
                        padding: const EdgeInsets.all(16),
                        child: Wrap(
                          alignment: WrapAlignment.center,
                          spacing: 20,
                          runSpacing: 20,
                          children: [
                            for (final u in users)
                              _ProfileTile(
                                onTap: () => _open(u),
                                label: u.name,
                                child: Stack(
                                  clipBehavior: Clip.none,
                                  children: [
                                    Avatar(
                                      photo: u.photo,
                                      name: u.name,
                                      size: 110,
                                      color: Color(
                                        app.themeById(u.themeId).accent,
                                      ),
                                    ),
                                    Positioned(
                                      right: -6,
                                      bottom: -6,
                                      child: Text(
                                        app.themeById(u.themeId).emoji,
                                        style: const TextStyle(fontSize: 34),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            _ProfileTile(
                              onTap: _create,
                              label: 'Nuevo',
                              child: Container(
                                width: 110,
                                height: 110,
                                decoration: BoxDecoration(
                                  shape: BoxShape.circle,
                                  color: Colors.white.withValues(alpha: 0.8),
                                ),
                                child: const Icon(Icons.add, size: 56),
                              ),
                            ),
                          ],
                        ),
                      ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _ProfileTile extends StatelessWidget {
  final VoidCallback onTap;
  final String label;
  final Widget child;
  const _ProfileTile({
    required this.onTap,
    required this.label,
    required this.child,
  });

  @override
  Widget build(BuildContext context) => InkWell(
    onTap: onTap,
    borderRadius: BorderRadius.circular(24),
    child: Padding(
      padding: const EdgeInsets.all(8),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          child,
          const SizedBox(height: 8),
          SizedBox(
            width: 130,
            child: Text(
              label,
              textAlign: TextAlign.center,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(fontSize: 22, fontWeight: FontWeight.bold),
            ),
          ),
        ],
      ),
    ),
  );
}
