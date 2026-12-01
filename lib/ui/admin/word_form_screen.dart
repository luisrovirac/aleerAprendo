import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/word_icons.dart';
import '../../core/syllables.dart';
import '../../models/models.dart';
import '../../state/app_state.dart';
import '../../theme/app_colors.dart';
import '../widgets.dart';

class WordFormScreen extends StatefulWidget {
  final Word? word;
  const WordFormScreen({super.key, this.word});

  @override
  State<WordFormScreen> createState() => _WordFormScreenState();
}

class _WordFormScreenState extends State<WordFormScreen> {
  late final _text = TextEditingController(text: widget.word?.text ?? '');
  late final _syllables = TextEditingController(
    text: widget.word?.syllables ?? '',
  );
  late final _emoji = TextEditingController(text: widget.word?.emoji ?? '');
  late Uint8List? _image = widget.word?.image;
  late String _icon = widget.word?.icon ?? '';
  late bool _active = widget.word?.active ?? true;
  late bool _autoSyllables = widget.word == null;
  String? _error;

  @override
  void dispose() {
    _text.dispose();
    _syllables.dispose();
    _emoji.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    final text = _text.text.trim().toLowerCase();
    final syl = _syllables.text.trim().toLowerCase().replaceAll(' ', '');
    if (text.isEmpty) {
      setState(() => _error = 'Escribe la palabra');
      return;
    }
    if (syl.replaceAll('-', '') != text) {
      setState(() => _error = 'Las sílabas unidas deben formar la palabra');
      return;
    }
    final w = Word(
      id: widget.word?.id,
      text: text,
      syllables: syl,
      emoji: _emoji.text.trim(),
      icon: _icon,
      image: _image,
      position: widget.word?.position ?? 0,
      active: _active,
    );
    await context.read<AppState>().db.saveWord(w);
    if (mounted) Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) {
    final preview = Word(
      text: _text.text,
      syllables: '',
      emoji: _emoji.text.trim(),
      icon: _icon,
      image: _image,
    );
    return Scaffold(
      appBar: AppBar(
        title: Text(widget.word == null ? 'Nueva palabra' : 'Editar palabra'),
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
              TextField(
                controller: _text,
                decoration: InputDecoration(
                  labelText: 'Palabra',
                  border: const OutlineInputBorder(),
                  errorText: _error,
                ),
                onChanged: (v) => setState(() {
                  _error = null;
                  if (_autoSyllables) {
                    _syllables.text = syllabify(
                      v.trim().toLowerCase(),
                    ).join('-');
                  }
                }),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: _syllables,
                decoration: InputDecoration(
                  labelText: 'Sílabas separadas por guiones (pe-lo-ta)',
                  border: const OutlineInputBorder(),
                  suffixIcon: IconButton(
                    tooltip: 'Separar automáticamente',
                    icon: const Icon(Icons.auto_fix_high),
                    onPressed: () => setState(() {
                      _autoSyllables = true;
                      _syllables.text = syllabify(
                        _text.text.trim().toLowerCase(),
                      ).join('-');
                    }),
                  ),
                ),
                onChanged: (_) => _autoSyllables = false,
              ),
              const SizedBox(height: 12),
              TextField(
                controller: _emoji,
                decoration: const InputDecoration(
                  labelText: 'Emoji ilustrativo (opcional)',
                  border: OutlineInputBorder(),
                ),
                onChanged: (_) => setState(() {}),
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  Container(
                    width: 120,
                    height: 120,
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      border: Border.all(color: context.colors.border),
                      borderRadius: BorderRadius.circular(16),
                    ),
                    child: preview.hasPicture
                        ? WordPicture(word: preview, size: 100)
                        : const Text('Sin imagen'),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text(
                          'Prioridad: imagen subida, luego icono, luego emoji.',
                        ),
                        const SizedBox(height: 8),
                        Wrap(
                          spacing: 8,
                          children: [
                            OutlinedButton.icon(
                              icon: const Icon(Icons.image),
                              label: const Text('Subir imagen'),
                              onPressed: () async {
                                final bytes = await pickImage(context);
                                if (bytes != null) {
                                  setState(() => _image = bytes);
                                }
                              },
                            ),
                            if (_image != null)
                              TextButton(
                                onPressed: () => setState(() => _image = null),
                                child: const Text('Quitar imagen'),
                              ),
                            OutlinedButton.icon(
                              icon: const Icon(Icons.interests),
                              label: Text(
                                _icon.isEmpty
                                    ? 'Elegir icono'
                                    : 'Icono: ${wordIconName(_icon)}',
                              ),
                              onPressed: () async {
                                final name = await showDialog<String>(
                                  context: context,
                                  builder: (_) => const IconPicker(),
                                );
                                if (name != null) setState(() => _icon = name);
                              },
                            ),
                            if (_icon.isNotEmpty)
                              TextButton(
                                onPressed: () => setState(() => _icon = ''),
                                child: const Text('Quitar icono'),
                              ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: const Text('Activa (se muestra a los niños)'),
                value: _active,
                onChanged: (v) => setState(() => _active = v),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Diálogo para buscar y elegir un icono (Iconsax o Material). Devuelve su clave.
class IconPicker extends StatefulWidget {
  const IconPicker({super.key});

  @override
  State<IconPicker> createState() => _IconPickerState();
}

class _IconPickerState extends State<IconPicker> {
  String _query = '';
  String? _library;

  @override
  Widget build(BuildContext context) {
    final results = searchWordIcons(_query, library: _library);
    return AlertDialog(
      title: const Text('Elegir icono'),
      content: SizedBox(
        width: 560,
        height: 520,
        child: Column(
          children: [
            TextField(
              autofocus: true,
              decoration: const InputDecoration(
                prefixIcon: Icon(Icons.search),
                hintText: 'Buscar (mesa, casa, sol, car, book…)',
                border: OutlineInputBorder(),
              ),
              onChanged: (v) => setState(() => _query = v),
            ),
            const SizedBox(height: 8),
            Row(
              children: [
                SegmentedButton<String?>(
                  segments: const [
                    ButtonSegment(value: null, label: Text('Todos')),
                    ButtonSegment(value: 'iconsax', label: Text('Iconsax')),
                    ButtonSegment(value: 'material', label: Text('Material')),
                  ],
                  selected: {_library},
                  onSelectionChanged: (v) => setState(() => _library = v.first),
                ),
                const Spacer(),
                Text(
                  '${results.length} iconos',
                  style: TextStyle(color: context.colors.textSecondary),
                ),
              ],
            ),
            const SizedBox(height: 8),
            Expanded(
              child: GridView.builder(
                gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(
                  maxCrossAxisExtent: 92,
                  childAspectRatio: 0.85,
                ),
                itemCount: results.length,
                itemBuilder: (_, i) {
                  final key = results[i];
                  final material = key.startsWith(materialPrefix);
                  return Tooltip(
                    message:
                        '${wordIconName(key)} '
                        '(${material ? 'Material' : 'Iconsax'})',
                    child: InkWell(
                      borderRadius: BorderRadius.circular(12),
                      onTap: () => Navigator.pop(context, key),
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Icon(wordIcon(key), size: 36),
                          const SizedBox(height: 4),
                          Text(
                            wordIconName(key),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(fontSize: 11),
                          ),
                          Text(
                            material ? 'Material' : 'Iconsax',
                            style: TextStyle(
                              fontSize: 9,
                              color: material ? Colors.blue : Colors.purple,
                            ),
                          ),
                        ],
                      ),
                    ),
                  );
                },
              ),
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Cancelar'),
        ),
      ],
    );
  }
}
