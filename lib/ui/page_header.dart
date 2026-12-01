import 'package:flutter/material.dart';

import '../theme/app_colors.dart';

/// Cabecera de página: ruta, título, subtítulo y acciones a la derecha.
class PageHeader extends StatelessWidget {
  const PageHeader({
    super.key,
    required this.title,
    this.subtitle,
    this.crumbs = const [],
    this.actions = const [],
  });

  final String title;
  final String? subtitle;

  /// Dónde está la página (`Aprende › Las vocales`).
  final List<String> crumbs;
  final List<Widget> actions;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final text = Theme.of(context).textTheme;
    final heading = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        if (crumbs.isNotEmpty) ...[
          Wrap(
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              for (final (i, crumb) in crumbs.indexed) ...[
                if (i > 0)
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 6),
                    child: Icon(
                      Icons.chevron_right,
                      size: 14,
                      color: c.textMuted,
                    ),
                  ),
                Text(
                  crumb,
                  style: text.bodySmall?.copyWith(
                    color: i == crumbs.length - 1 ? c.text : c.textSecondary,
                  ),
                ),
              ],
            ],
          ),
          const SizedBox(height: 8),
        ],
        Text(title, style: text.headlineSmall),
        if (subtitle != null) ...[
          const SizedBox(height: 4),
          Text(
            subtitle!,
            style: text.bodyMedium?.copyWith(color: c.textSecondary),
          ),
        ],
      ],
    );
    return SizedBox(
      width: double.infinity,
      child: Wrap(
        alignment: WrapAlignment.spaceBetween,
        crossAxisAlignment: WrapCrossAlignment.end,
        spacing: 16,
        runSpacing: 12,
        children: [
          heading,
          if (actions.isNotEmpty)
            Wrap(spacing: 8, runSpacing: 8, children: actions),
        ],
      ),
    );
  }
}

/// Margen de las páginas: 16 px en móvil, 32 px a partir de 600 px.
EdgeInsets pagePadding(BuildContext context) {
  final side = MediaQuery.sizeOf(context).width < 600 ? 16.0 : 32.0;
  return EdgeInsets.fromLTRB(side, side, side, 40);
}
