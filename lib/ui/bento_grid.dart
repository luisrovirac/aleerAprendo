import 'package:flutter/material.dart';

/// Una celda del [BentoGrid]: ocupa [span] columnas (se recorta a las que
/// haya) y tiene una altura fija.
class BentoItem {
  const BentoItem({required this.child, this.span = 1, this.height = 160});

  final Widget child;
  final int span;
  final double height;
}

/// Cuadrícula asimétrica de tarjetas (bento): 4 columnas en escritorio, 2 en
/// tablet y 1 en móvil. Las celdas se colocan en filas según su [BentoItem.span].
class BentoGrid extends StatelessWidget {
  const BentoGrid({super.key, required this.items, this.gap = 16});

  final List<BentoItem> items;
  final double gap;

  static int columnsFor(double width) => width >= 1000
      ? 4
      : width >= 560
      ? 2
      : 1;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final cols = columnsFor(constraints.maxWidth);
        final unit = (constraints.maxWidth - gap * (cols - 1)) / cols;
        return Wrap(
          spacing: gap,
          runSpacing: gap,
          children: [
            for (final item in items)
              SizedBox(
                width: () {
                  final span = item.span.clamp(1, cols);
                  return unit * span + gap * (span - 1);
                }(),
                height: item.height,
                child: item.child,
              ),
          ],
        );
      },
    );
  }
}
