import 'package:flutter/material.dart';

import '../theme/app_colors.dart';
import '../theme/app_theme.dart';

/// Tarjeta del sistema de diseño: superficie con borde fino, sin sombra.
///
/// Si es clicable ([onTap]), al pasar el ratón sube 2 px y el borde se
/// ilumina con el acento (estilo Framer).
class AppCard extends StatefulWidget {
  const AppCard({
    super.key,
    required this.child,
    this.onTap,
    this.padding = const EdgeInsets.all(20),
    this.color,
  });

  final Widget child;
  final VoidCallback? onTap;
  final EdgeInsetsGeometry padding;

  /// Fondo (por defecto `surface`).
  final Color? color;

  @override
  State<AppCard> createState() => _AppCardState();
}

class _AppCardState extends State<AppCard> {
  bool _hover = false;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final interactive = widget.onTap != null;
    final lifted = interactive && _hover;
    final card = AnimatedContainer(
      duration: AppMotion.fast,
      curve: AppMotion.curve,
      transform: Matrix4.translationValues(0, lifted ? -2 : 0, 0),
      decoration: BoxDecoration(
        color: widget.color ?? c.surface,
        borderRadius: BorderRadius.circular(AppRadius.card),
        border: Border.all(
          color: lifted ? c.primary.withValues(alpha: 0.6) : c.border,
        ),
        boxShadow: lifted
            ? [
                BoxShadow(
                  color: c.primary.withValues(alpha: 0.12),
                  blurRadius: 24,
                  offset: const Offset(0, 8),
                ),
              ]
            : null,
      ),
      // Los ListTile y chips pintan en el Material más cercano.
      child: Material(
        type: MaterialType.transparency,
        child: Padding(padding: widget.padding, child: widget.child),
      ),
    );
    if (!interactive) return card;
    return MouseRegion(
      cursor: SystemMouseCursors.click,
      onEnter: (_) => setState(() => _hover = true),
      onExit: (_) => setState(() => _hover = false),
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: widget.onTap,
        child: Semantics(button: true, child: card),
      ),
    );
  }
}

/// Icono dentro de un cuadrado teñido con el acento (cabecera de tarjeta).
class TintedIcon extends StatelessWidget {
  const TintedIcon(this.icon, {super.key, this.color, this.size = 40});

  final IconData icon;
  final Color? color;
  final double size;

  @override
  Widget build(BuildContext context) {
    final tint = color ?? context.colors.primary;
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: tint.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(AppRadius.control),
      ),
      child: Icon(icon, color: tint, size: size * 0.5),
    );
  }
}
