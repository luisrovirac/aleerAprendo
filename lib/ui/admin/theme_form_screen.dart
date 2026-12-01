import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../models/models.dart';
import '../../state/app_state.dart';
import '../../theme/app_colors.dart';
import '../widgets.dart';

const _palette = <int>[
  0xFFF8BBD9, 0xFFCE93D8, 0xFF9FA8DA, 0xFF90CAF9, 0xFF81D4FA, 0xFF80DEEA, //
  0xFFA5D6A7, 0xFFE6EE9C, 0xFFFFF59D, 0xFFFFCC80, 0xFFFFAB91, 0xFFEF9A9A,
  0xFFD81B60, 0xFF8E24AA, 0xFF4527A0, 0xFF1565C0, 0xFF00838F, 0xFF2E7D32,
  0xFFF9A825, 0xFFEF6C00, 0xFFC62828, 0xFF4E342E, 0xFF37474F, 0xFF000000,
];

class ThemeFormScreen extends StatefulWidget {
  final ThemeDef? theme;
  const ThemeFormScreen({super.key, this.theme});

  @override
  State<ThemeFormScreen> createState() => _ThemeFormScreenState();
}

class _ThemeFormScreenState extends State<ThemeFormScreen> {
  late final ThemeDef _t = ThemeDef.fromMap(
    (widget.theme ??
            ThemeDef(
              name: '',
              emoji: '⭐',
              decor: '⭐ 🎈 🎉',
              color1: _palette[4],
              color2: _palette[8],
              accent: _palette[15],
            ))
        .toMap(),
  );
  late final _name = TextEditingController(text: _t.name);
  late final _emoji = TextEditingController(text: _t.emoji);
  late final _decor = TextEditingController(text: _t.decor);
  late final _title = TextEditingController(text: _t.title);
  late final _ok = TextEditingController(text: _t.phraseOk);
  late final _great = TextEditingController(text: _t.phraseGreat);
  late final _retry = TextEditingController(text: _t.phraseRetry);
  late final _ask = TextEditingController(text: _t.phraseAsk);

  @override
  void dispose() {
    for (final c in [
      _name,
      _emoji,
      _decor,
      _title,
      _ok,
      _great,
      _retry,
      _ask,
    ]) {
      c.dispose();
    }
    super.dispose();
  }

  void _sync() {
    _t
      ..name = _name.text.trim()
      ..emoji = _emoji.text.trim()
      ..decor = _decor.text.trim()
      ..title = _title.text.trim()
      ..phraseOk = _ok.text.trim()
      ..phraseGreat = _great.text.trim()
      ..phraseRetry = _retry.text.trim()
      ..phraseAsk = _ask.text.trim();
  }

  Future<void> _save() async {
    _sync();
    if ([
      _t.name,
      _t.emoji,
      _t.phraseOk,
      _t.phraseGreat,
      _t.phraseRetry,
      _t.phraseAsk,
    ].any((s) => s.isEmpty)) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Completa el nombre, la mascota y las cuatro frases.'),
        ),
      );
      return;
    }
    final app = context.read<AppState>();
    await app.db.saveTheme(_t);
    await app.load();
    if (mounted) Navigator.pop(context);
  }

  Widget _field(TextEditingController c, String label, {String? helper}) =>
      Padding(
        padding: const EdgeInsets.only(top: 12),
        child: TextField(
          controller: c,
          decoration: InputDecoration(
            labelText: label,
            helperText: helper,
            helperMaxLines: 3,
            border: const OutlineInputBorder(),
          ),
          onChanged: (_) => setState(_sync),
        ),
      );

  Widget _colors(String label, int value, ValueChanged<int> onPick) => Padding(
    padding: const EdgeInsets.only(top: 12),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(label, style: const TextStyle(fontWeight: FontWeight.bold)),
        const SizedBox(height: 6),
        Wrap(
          spacing: 6,
          runSpacing: 6,
          children: [
            for (final c in _palette)
              GestureDetector(
                onTap: () => setState(() => onPick(c)),
                child: Container(
                  width: 34,
                  height: 34,
                  decoration: BoxDecoration(
                    color: Color(c),
                    shape: BoxShape.circle,
                    border: Border.all(
                      color: c == value
                          ? context.colors.text
                          : context.colors.border,
                      width: c == value ? 3 : 1,
                    ),
                  ),
                ),
              ),
          ],
        ),
      ],
    ),
  );

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(widget.theme == null ? 'Nuevo tema' : 'Editar tema'),
        actions: [
          TextButton.icon(
            onPressed: _save,
            icon: const Icon(Icons.check),
            label: const Text('Guardar'),
          ),
        ],
      ),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 560),
          child: ListView(
            padding: const EdgeInsets.all(16),
            children: [
              SizedBox(
                height: 140,
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(20),
                  child: ThemedBackground(
                    theme: _t,
                    child: Center(
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(_t.emoji, style: const TextStyle(fontSize: 48)),
                          Text(
                            _t.phraseFor(_t.phraseAsk, null),
                            style: TextStyle(
                              fontSize: 20,
                              fontWeight: FontWeight.w900,
                              color: Color(_t.accent),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
              _field(_name, 'Nombre del tema'),
              _field(_emoji, 'Mascota (un emoji)'),
              _field(_decor, 'Emojis decorativos separados por espacios'),
              _colors('Color de fondo 1', _t.color1, (c) => _t.color1 = c),
              _colors('Color de fondo 2', _t.color2, (c) => _t.color2 = c),
              _colors('Color de resaltado', _t.accent, (c) => _t.accent = c),
              _field(
                _title,
                'Trato (cómo llama al niño: Alteza, Equipo…)',
                helper:
                    'Escribe {trato} en las frases donde va. Cada perfil elige '
                    'si ahí se dice este trato o su nombre.',
              ),
              _field(_ok, 'Frase al acertar una sílaba'),
              _field(_great, 'Frase al acertar la palabra'),
              _field(
                _retry,
                'Frase al fallar',
                helper: 'Ej.: Vuelve a intentarlo, {trato}',
              ),
              _field(
                _ask,
                'Pregunta "¿Qué dice?"',
                helper: 'Ej.: {trato}, ¿qué dice?',
              ),
            ],
          ),
        ),
      ),
    );
  }
}
