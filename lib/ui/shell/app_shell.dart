import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../../models/models.dart';
import '../../state/app_state.dart';
import '../../theme/app_colors.dart';
import '../admin/admin_dashboard_screen.dart';
import '../admin/admin_login_screen.dart';
import '../data_screen.dart';
import '../home_screen.dart';
import '../learn_map_screen.dart';
import '../profiles_screen.dart';
import '../user_editor_screen.dart';
import 'sidebar.dart';

enum _Section {
  profiles,
  data,
  adminLogin,
  // Con un niño elegido.
  home,
  vowels,
  letters,
  syllables,
  settings,
  // Administración.
  words,
  users,
  themes,
}

/// Entorno de la app: menú lateral fijo y, a la derecha, la sección.
///
/// - ≥ 1024 px: menú con texto.
/// - 600–1023 px: solo iconos.
/// - < 600 px: menú desplegable.
///
/// Los formularios se abren dentro de la sección; los juegos, a pantalla
/// completa (navegador raíz).
class AppShell extends StatefulWidget {
  const AppShell({super.key});

  static const wideBreakpoint = 1024.0;
  static const drawerBreakpoint = 600.0;

  @override
  State<AppShell> createState() => _AppShellState();
}

class _AppShellState extends State<AppShell> {
  final _scaffold = GlobalKey<ScaffoldState>();
  final _nav = GlobalKey<NavigatorState>();
  _Section _section = _Section.profiles;

  /// Administrador con la sesión abierta en el panel.
  String? _admin;

  /// Cambia para recargar la sección actual.
  int _revision = 0;

  AppState get _app => context.read<AppState>();

  /// Cambiar de página también cierra los formularios abiertos sobre ella.
  void _go(_Section s) {
    _scaffold.currentState?.closeDrawer();
    setState(() {
      _section = s;
      _revision++;
    });
  }

  void _openProfile(AppUser u) {
    _app.selectUser(u);
    _go(_Section.home);
  }

  void _leave() {
    if (_admin != null) {
      _admin = null;
      _app.logoutAdmin();
    }
    _app.selectUser(null);
    _go(_Section.profiles);
  }

  Future<void> _play(GameMode mode) async {
    _go(_Section.home);
    await playWords(context, mode);
    if (mounted) setState(() => _revision++);
  }

  /// Botón atrás: cierra el menú o el formulario y vuelve al inicio del área;
  /// desde el inicio, a los perfiles.
  Future<void> _back() async {
    if (_scaffold.currentState?.isDrawerOpen ?? false) {
      _scaffold.currentState!.closeDrawer();
      return;
    }
    if (_nav.currentState?.canPop() ?? false) {
      await _nav.currentState!.maybePop();
      return;
    }
    if (!mounted) return;
    if (_section == _Section.profiles) return SystemNavigator.pop();
    if (_admin != null || _section == _Section.home) return _leave();
    _go(_app.user != null ? _Section.home : _Section.profiles);
  }

  Widget _page() => switch (_section) {
    _Section.profiles => ProfilesScreen(
      onOpen: _openProfile,
      onData: () => _go(_Section.data),
    ),
    _Section.data => const DataScreen(),
    _Section.adminLogin => AdminLoginScreen(
      onSuccess: (name) {
        _admin = name;
        _go(_Section.words);
      },
    ),
    _Section.home => HomeScreen(
      onSection: (s) => _go(switch (s) {
        LearnSection.vowels => _Section.vowels,
        LearnSection.letters => _Section.letters,
        LearnSection.syllables => _Section.syllables,
      }),
      onSettings: () => _go(_Section.settings),
    ),
    _Section.vowels => const LearnMapScreen(section: LearnSection.vowels),
    _Section.letters => const LearnMapScreen(section: LearnSection.letters),
    _Section.syllables => const LearnMapScreen(section: LearnSection.syllables),
    _Section.settings => UserEditorScreen(
      user: _app.user,
      onSaved: () => _go(_Section.home),
    ),
    _Section.words => _adminPage(AdminTab.words),
    _Section.users => _adminPage(AdminTab.users),
    _Section.themes => _adminPage(AdminTab.themes),
  };

  Widget _adminPage(AdminTab tab) =>
      AdminDashboardScreen(username: _admin ?? '', tab: tab);

  NavEntry _item(_Section s, IconData icon, String label) =>
      (icon: icon, label: label, active: s == _section, onTap: () => _go(s));

  NavEntry _game(GameMode m, IconData icon, String label) =>
      (icon: icon, label: label, active: false, onTap: () => _play(m));

  Widget _sidebar(AppState app, {required bool wide}) {
    final user = app.user;
    if (_admin != null) {
      return Sidebar(
        wide: wide,
        area: 'Administración',
        groups: [
          (
            title: 'Contenido',
            items: [
              _item(_Section.words, Icons.abc, 'Palabras'),
              _item(_Section.themes, Icons.palette_outlined, 'Temas'),
            ],
          ),
          (
            title: 'Personas',
            items: [_item(_Section.users, Icons.group_outlined, 'Usuarios')],
          ),
        ],
        footer: (
          icon: Icons.logout,
          label: 'Salir · $_admin',
          active: false,
          onTap: _leave,
        ),
      );
    }
    if (user != null) {
      return Sidebar(
        wide: wide,
        area: user.name,
        groups: [
          (
            title: 'Aprende',
            items: [
              _item(_Section.home, Icons.home_outlined, 'Inicio'),
              _item(
                _Section.vowels,
                Icons.record_voice_over_outlined,
                'Las vocales',
              ),
              _item(_Section.letters, Icons.abc, 'Las letras'),
              _item(
                _Section.syllables,
                Icons.extension_outlined,
                'Las sílabas',
              ),
            ],
          ),
          (
            title: 'Lee palabras',
            items: [
              _game(
                GameMode.syllables,
                Icons.mic_none_outlined,
                'Sílaba a sílaba',
              ),
              _game(
                GameMode.wholeWord,
                Icons.menu_book_outlined,
                'Palabra completa',
              ),
              _game(
                GameMode.listenChoose,
                Icons.hearing_outlined,
                'Escucha y elige',
              ),
            ],
          ),
          (
            title: 'Perfil',
            items: [
              _item(
                _Section.settings,
                Icons.settings_outlined,
                'Configuración',
              ),
            ],
          ),
        ],
        footer: (
          icon: Icons.switch_account_outlined,
          label: 'Cambiar de perfil',
          active: false,
          onTap: _leave,
        ),
      );
    }
    return Sidebar(
      wide: wide,
      area: app.isOffline ? 'Sin conexión' : 'En línea',
      groups: [
        (
          title: 'Menú',
          items: [
            _item(_Section.profiles, Icons.group_outlined, 'Perfiles'),
            _item(_Section.data, Icons.sync, 'Datos y conexión'),
            _item(
              _Section.adminLogin,
              Icons.admin_panel_settings_outlined,
              'Administración',
            ),
          ],
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final app = context.watch<AppState>();
    final c = context.colors;
    final width = MediaQuery.sizeOf(context).width;
    final wide = width >= AppShell.wideBreakpoint;
    final drawer = width < AppShell.drawerBreakpoint;

    final content = Navigator(
      key: _nav,
      pages: [
        _SectionPage(key: ValueKey((_section, _revision)), child: _page()),
      ],
      onDidRemovePage: (_) {},
    );

    // Un solo Row siempre: al girar el móvil no se pierde lo escrito.
    return PopScope(
      // Lo decide _back: en la lista de perfiles, sale de la app.
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _back();
      },
      child: Scaffold(
        key: _scaffold,
        appBar: drawer
            ? AppBar(
                titleSpacing: 0,
                title: const Row(
                  children: [
                    AppLogo(size: 28),
                    SizedBox(width: 10),
                    Text('A leer aprendo'),
                  ],
                ),
              )
            : null,
        drawer: drawer
            ? Drawer(
                width: 260,
                child: SafeArea(child: _sidebar(app, wide: true)),
              )
            : null,
        body: Row(
          children: [
            Container(
              key: const ValueKey('sidebar'),
              width: drawer
                  ? 0
                  : wide
                  ? 240
                  : 64,
              decoration: BoxDecoration(
                color: c.bg,
                border: drawer
                    ? null
                    : Border(right: BorderSide(color: c.border)),
              ),
              child: drawer
                  ? null
                  : SafeArea(right: false, child: _sidebar(app, wide: wide)),
            ),
            Expanded(key: const ValueKey('content'), child: content),
          ],
        ),
      ),
    );
  }
}

/// Las secciones cambian sin animación, como en una web.
class _SectionPage extends Page<void> {
  const _SectionPage({super.key, required this.child});

  final Widget child;

  @override
  Route<void> createRoute(BuildContext context) => _SectionRoute(this);
}

class _SectionRoute extends PageRoute<void> {
  _SectionRoute(_SectionPage page) : super(settings: page);

  @override
  Color? get barrierColor => null;
  @override
  String? get barrierLabel => null;
  @override
  bool get maintainState => true;
  @override
  Duration get transitionDuration => Duration.zero;

  // El hijo se lee de los settings: se actualiza si la página cambia.
  @override
  Widget buildPage(
    BuildContext context,
    Animation<double> a,
    Animation<double> b,
  ) => (settings as _SectionPage).child;
}
