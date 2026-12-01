import '../core/word_icons.dart';
import 'dart:math';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';

import '../models/models.dart';
import '../theme/app_theme.dart';

/// Fondo degradado del tema con sus emojis flotando.
class ThemedBackground extends StatefulWidget {
  final ThemeDef theme;
  final Widget child;
  const ThemedBackground({super.key, required this.theme, required this.child});

  @override
  State<ThemedBackground> createState() => _ThemedBackgroundState();
}

class _ThemedBackgroundState extends State<ThemedBackground>
    with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(
    vsync: this,
    duration: const Duration(seconds: 24),
  )..repeat();

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final t = widget.theme;
    final decor = t.decorList;
    final rnd = Random(7);
    final items = List.generate(decor.isEmpty ? 0 : 14, (i) {
      return (
        emoji: decor[i % decor.length],
        x: rnd.nextDouble(),
        phase: rnd.nextDouble(),
        size: 26.0 + rnd.nextDouble() * 30,
        speed: 1 + rnd.nextInt(2),
      );
    });
    return DecoratedBox(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Color(t.color1), Color(t.color2)],
        ),
      ),
      child: Stack(
        fit: StackFit.expand,
        children: [
          IgnorePointer(
            child: LayoutBuilder(
              builder: (context, box) => AnimatedBuilder(
                animation: _c,
                builder: (context, _) => Stack(
                  children: [
                    for (final it in items)
                      Positioned(
                        left:
                            it.x * box.maxWidth +
                            sin((_c.value + it.phase) * 2 * pi * 2) * 18,
                        top:
                            (1 - ((_c.value * it.speed + it.phase) % 1)) *
                                (box.maxHeight + 80) -
                            60,
                        child: Opacity(
                          opacity: 0.28,
                          child: Text(
                            it.emoji,
                            style: TextStyle(fontSize: it.size),
                          ),
                        ),
                      ),
                  ],
                ),
              ),
            ),
          ),
          // Letras oscuras sobre el fondo pastel, también en modo oscuro.
          Theme(
            data: AppTheme.game(t.accent),
            child: Material(
              type: MaterialType.transparency,
              child: widget.child,
            ),
          ),
        ],
      ),
    );
  }
}

/// Explosión de emojis del tema para celebrar un acierto.
class EmojiBurst extends StatefulWidget {
  final List<String> emojis;
  const EmojiBurst({super.key, required this.emojis});

  @override
  State<EmojiBurst> createState() => EmojiBurstState();
}

class EmojiBurstState extends State<EmojiBurst>
    with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1600),
  );
  List<({String e, double angle, double dist, double size})> _parts = [];

  void fire({int count = 26}) {
    final emojis = widget.emojis.isEmpty ? ['⭐'] : widget.emojis;
    final r = Random();
    _parts = List.generate(
      count,
      (i) => (
        e: emojis[r.nextInt(emojis.length)],
        angle: r.nextDouble() * 2 * pi,
        dist: 0.25 + r.nextDouble() * 0.75,
        size: 22.0 + r.nextDouble() * 26,
      ),
    );
    _c.forward(from: 0);
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return IgnorePointer(
      child: LayoutBuilder(
        builder: (context, box) => AnimatedBuilder(
          animation: _c,
          builder: (context, _) {
            if (!_c.isAnimating || _parts.isEmpty) {
              return const SizedBox.expand();
            }
            final v = Curves.easeOut.transform(_c.value);
            final radius = min(box.maxWidth, box.maxHeight) * 0.6;
            return Stack(
              children: [
                for (final p in _parts)
                  Positioned(
                    left:
                        box.maxWidth / 2 +
                        cos(p.angle) * radius * p.dist * v -
                        16,
                    top:
                        box.maxHeight / 2 +
                        sin(p.angle) * radius * p.dist * v +
                        _c.value * _c.value * 140 -
                        16,
                    child: Opacity(
                      opacity: (1 - _c.value).clamp(0, 1),
                      child: Text(p.e, style: TextStyle(fontSize: p.size)),
                    ),
                  ),
              ],
            );
          },
        ),
      ),
    );
  }
}

/// Mascota del tema que da saltitos.
class Mascot extends StatefulWidget {
  final String emoji;
  final double size;
  const Mascot({super.key, required this.emoji, this.size = 64});

  @override
  State<Mascot> createState() => _MascotState();
}

class _MascotState extends State<Mascot> with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 900),
  )..repeat(reverse: true);

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
    animation: _c,
    builder: (context, child) => Transform.translate(
      offset: Offset(0, -10 * Curves.easeInOut.transform(_c.value)),
      child: child,
    ),
    child: Text(widget.emoji, style: TextStyle(fontSize: widget.size)),
  );
}

class Avatar extends StatelessWidget {
  final Uint8List? photo;
  final String name;
  final double size;
  final Color color;
  const Avatar({
    super.key,
    required this.photo,
    required this.name,
    this.size = 96,
    this.color = Colors.white,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: Colors.white,
        border: Border.all(color: color, width: size * 0.05),
        boxShadow: const [BoxShadow(blurRadius: 8, color: Colors.black26)],
        image: photo == null
            ? null
            : DecorationImage(image: MemoryImage(photo!), fit: BoxFit.cover),
      ),
      alignment: Alignment.center,
      child: photo != null
          ? null
          : Text(
              name.isEmpty ? '🙂' : name[0].toUpperCase(),
              style: TextStyle(
                fontSize: size * 0.45,
                fontWeight: FontWeight.bold,
                color: color,
              ),
            ),
    );
  }
}

/// Imagen de una palabra: la foto subida por el admin o su emoji.
class WordPicture extends StatelessWidget {
  final Word word;
  final double size;
  const WordPicture({super.key, required this.word, this.size = 140});

  @override
  Widget build(BuildContext context) {
    if (word.image != null) {
      return ClipRRect(
        borderRadius: BorderRadius.circular(size * 0.15),
        child: Image.memory(
          word.image!,
          width: size,
          height: size,
          fit: BoxFit.cover,
        ),
      );
    }
    final icon = wordIcon(word.icon);
    if (icon != null) {
      return Icon(
        icon,
        size: size,
        color: Theme.of(context).colorScheme.primary,
      );
    }
    if (word.emoji.isEmpty) return SizedBox(height: size);
    return SizedBox(
      height: size,
      child: FittedBox(
        child: Text(word.emoji, style: const TextStyle(fontSize: 100)),
      ),
    );
  }
}

/// Tarjeta blanca translúcida para agrupar contenido sobre el fondo.
class Panel extends StatelessWidget {
  final Widget child;
  final EdgeInsets padding;
  const Panel({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(16),
  });

  @override
  Widget build(BuildContext context) => Container(
    padding: padding,
    decoration: BoxDecoration(
      color: Colors.white.withValues(alpha: 0.88),
      borderRadius: BorderRadius.circular(24),
      boxShadow: const [BoxShadow(blurRadius: 10, color: Colors.black12)],
    ),
    // Los ListTile pintan su fondo y su ripple en el Material más cercano:
    // sin este Material transparente, el color del panel los ocultaría.
    child: Material(type: MaterialType.transparency, child: child),
  );
}

/// Abre cámara o galería y devuelve la imagen reducida en bytes.
Future<Uint8List?> pickImage(
  BuildContext context, {
  bool allowCamera = true,
}) async {
  var source = ImageSource.gallery;
  if (allowCamera && !kIsWeb) {
    final chosen = await showModalBottomSheet<ImageSource>(
      context: context,
      builder: (c) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              leading: const Icon(Icons.photo_camera),
              title: const Text('Tomar foto'),
              onTap: () => Navigator.pop(c, ImageSource.camera),
            ),
            ListTile(
              leading: const Icon(Icons.photo_library),
              title: const Text('Elegir de la galería'),
              onTap: () => Navigator.pop(c, ImageSource.gallery),
            ),
          ],
        ),
      ),
    );
    if (chosen == null) return null;
    source = chosen;
  }
  try {
    final file = await ImagePicker().pickImage(
      source: source,
      maxWidth: 600,
      maxHeight: 600,
      imageQuality: 80,
    );
    return await file?.readAsBytes();
  } catch (e) {
    if (context.mounted) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text('No se pudo abrir la imagen: $e')));
    }
    return null;
  }
}

Future<bool> confirm(BuildContext context, String message) async =>
    await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        content: Text(message),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(c, false),
            child: const Text('Cancelar'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(c, true),
            child: const Text('Sí'),
          ),
        ],
      ),
    ) ??
    false;
