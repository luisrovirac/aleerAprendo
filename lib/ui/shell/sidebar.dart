import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../state/app_state.dart';
import '../../theme/app_colors.dart';
import '../../theme/app_theme.dart';

/// Una entrada del menú lateral.
typedef NavEntry = ({
  IconData icon,
  String label,
  bool active,
  VoidCallback onTap,
});

/// Menú lateral: marca y área, secciones y, al pie, tema y salida.
/// Con [wide] a false solo muestra iconos (con tooltip).
class Sidebar extends StatelessWidget {
  const Sidebar({
    super.key,
    required this.wide,
    required this.area,
    required this.groups,
    this.footer,
  });

  final bool wide;
  final String area;

  /// Grupos de entradas con su título.
  final List<({String title, List<NavEntry> items})> groups;

  /// Salir del área (cambiar de perfil, cerrar sesión).
  final NavEntry? footer;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final text = Theme.of(context).textTheme;
    final footer = this.footer;
    return Padding(
      padding: EdgeInsets.symmetric(horizontal: wide ? 12 : 10, vertical: 14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SizedBox(
            height: 44,
            child: Row(
              mainAxisAlignment: wide
                  ? MainAxisAlignment.start
                  : MainAxisAlignment.center,
              children: [
                if (wide) const SizedBox(width: 6),
                const AppLogo(size: 30),
                if (wide) ...[
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Text(
                          'A leer aprendo',
                          style: text.titleSmall?.copyWith(
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        Text(
                          area,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: text.bodySmall,
                        ),
                      ],
                    ),
                  ),
                ],
              ],
            ),
          ),
          const SizedBox(height: 20),
          Expanded(
            child: ListView(
              padding: EdgeInsets.zero,
              children: [
                for (final (i, g) in groups.indexed) ...[
                  if (i > 0) const SizedBox(height: 16),
                  if (wide)
                    Padding(
                      padding: const EdgeInsets.only(left: 10, bottom: 6),
                      child: Text(
                        g.title.toUpperCase(),
                        style: text.labelSmall,
                      ),
                    ),
                  for (final e in g.items) _NavItem(wide: wide, entry: e),
                ],
              ],
            ),
          ),
          Divider(color: c.border, height: 24),
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 6),
            child: wide
                ? const Align(
                    alignment: Alignment.centerLeft,
                    child: ThemeToggle(),
                  )
                : const ThemeToggle(compact: true),
          ),
          if (footer != null) _NavItem(wide: wide, entry: footer),
        ],
      ),
    );
  }
}

/// Icono de la app.
class AppLogo extends StatelessWidget {
  const AppLogo({super.key, this.size = 44});

  final double size;

  @override
  Widget build(BuildContext context) => Container(
    width: size,
    height: size,
    decoration: BoxDecoration(
      color: context.colors.primary,
      borderRadius: BorderRadius.circular(size * 0.25),
    ),
    child: Icon(
      Icons.auto_stories,
      size: size * 0.6,
      color: context.colors.onPrimary,
    ),
  );
}

/// Selector de apariencia: sistema, claro u oscuro.
class ThemeToggle extends StatelessWidget {
  const ThemeToggle({super.key, this.compact = false});

  /// Un solo botón que va rotando (para el menú estrecho).
  final bool compact;

  static const _options = [
    (ThemeMode.system, Icons.brightness_auto_outlined, 'Sistema'),
    (ThemeMode.light, Icons.light_mode_outlined, 'Claro'),
    (ThemeMode.dark, Icons.dark_mode_outlined, 'Oscuro'),
  ];

  @override
  Widget build(BuildContext context) {
    final app = context.watch<AppState>();
    if (compact) {
      final i = _options.indexWhere((o) => o.$1 == app.themeMode);
      return IconButton(
        tooltip: 'Apariencia: ${_options[i].$3}',
        icon: Icon(_options[i].$2),
        onPressed: () =>
            app.setThemeMode(_options[(i + 1) % _options.length].$1),
      );
    }
    return SegmentedButton<ThemeMode>(
      showSelectedIcon: false,
      segments: [
        for (final o in _options)
          ButtonSegment(value: o.$1, icon: Icon(o.$2, size: 16), tooltip: o.$3),
      ],
      selected: {app.themeMode},
      onSelectionChanged: (s) => app.setThemeMode(s.first),
    );
  }
}

/// Activo: fondo elevado y barra de acento a la izquierda.
class _NavItem extends StatefulWidget {
  const _NavItem({required this.wide, required this.entry});

  final bool wide;
  final NavEntry entry;

  @override
  State<_NavItem> createState() => _NavItemState();
}

class _NavItemState extends State<_NavItem> {
  bool _hover = false;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final e = widget.entry;
    final wide = widget.wide;
    final fg = e.active || _hover ? c.text : c.textSecondary;
    final radius = BorderRadius.circular(AppRadius.control);
    // InkWell: también se puede recorrer con el teclado.
    final item = Semantics(
      button: true,
      selected: e.active,
      child: Material(
        color: e.active ? c.surfaceElevated : Colors.transparent,
        borderRadius: radius,
        child: InkWell(
          borderRadius: radius,
          onTap: e.onTap,
          onHover: (v) => setState(() => _hover = v),
          child: Container(
            height: 38,
            padding: EdgeInsets.symmetric(horizontal: wide ? 10 : 0),
            child: Row(
              mainAxisAlignment: wide
                  ? MainAxisAlignment.start
                  : MainAxisAlignment.center,
              children: [
                if (wide)
                  Container(
                    width: 2,
                    height: 16,
                    margin: const EdgeInsets.only(right: 8),
                    decoration: BoxDecoration(
                      color: e.active ? c.primary : Colors.transparent,
                      borderRadius: BorderRadius.circular(AppRadius.pill),
                    ),
                  ),
                Icon(e.icon, size: 18, color: e.active ? c.primary : fg),
                if (wide) ...[
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      e.label,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: fg,
                        fontSize: 14,
                        fontWeight: e.active
                            ? FontWeight.w500
                            : FontWeight.w400,
                      ),
                    ),
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
    return Padding(
      padding: const EdgeInsets.only(bottom: 2),
      child: wide ? item : Tooltip(message: e.label, child: item),
    );
  }
}
