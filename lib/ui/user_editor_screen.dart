import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../data/api_database.dart';
import '../data/repository.dart';
import '../models/models.dart';
import '../services/speech_service.dart';
import '../state/app_state.dart';
import 'app_card.dart';
import 'themes_screen.dart';
import 'widgets.dart';

/// Crea o edita un perfil: nombre, foto, tema y configuración de lectura.
class UserEditorScreen extends StatefulWidget {
  final AppUser? user;

  /// Al guardar. Sin él, vuelve a la pantalla anterior con `true`.
  final VoidCallback? onSaved;
  const UserEditorScreen({super.key, this.user, this.onSaved});

  @override
  State<UserEditorScreen> createState() => _UserEditorScreenState();
}

class _UserEditorScreenState extends State<UserEditorScreen> {
  late final TextEditingController _name = TextEditingController(
    text: widget.user?.name ?? '',
  );
  Uint8List? _photo;
  late int _themeId;
  late LetterCase _case;
  late ErrorMode _error;
  late ImageMode _image;
  late bool _flexible;
  late bool _helper;
  late AddressMode _address;
  late bool _autoAdvance;
  late String _voiceName;
  late String _voiceLocale;

  List<TtsVoice> _voices = [];
  bool _loadingVoices = true;
  bool _previewing = false;

  /// Error bajo el campo nombre (vacío o repetido).
  String? _nameError;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    final app = context.read<AppState>();
    final u = widget.user ?? AppUser(name: '', themeId: app.themes.first.id!);
    _photo = u.photo;
    _themeId = app.themeById(u.themeId).id!;
    _case = u.letterCase;
    _error = u.errorMode;
    _image = u.imageMode;
    _flexible = u.flexible;
    _helper = u.helperButtons;
    _address = u.addressMode;
    _autoAdvance = u.autoAdvance;
    _voiceName = u.ttsVoiceName;
    _voiceLocale = u.ttsVoiceLocale;
    _loadVoices();
  }

  Future<void> _loadVoices() async {
    final speech = context.read<AppState>().speech;
    var voices = await speech.availableVoices();
    // En Chrome las voces pueden llegar tarde (evento voiceschanged).
    for (var i = 0; i < 3 && voices.isEmpty && mounted; i++) {
      await Future.delayed(const Duration(milliseconds: 400));
      voices = await speech.availableVoices();
    }
    if (!mounted) return;
    setState(() {
      _voices = voices;
      _loadingVoices = false;
    });
  }

  Future<void> _previewVoice() async {
    setState(() => _previewing = true);
    try {
      await context.read<AppState>().speech.previewVoice(
        TtsVoice(name: _voiceName, locale: _voiceLocale),
        'be. Hola, esta es mi voz.',
      );
    } finally {
      if (mounted) setState(() => _previewing = false);
    }
  }

  Future<void> _manageThemes() async {
    await openThemesManager(context);
    if (!mounted) return;
    // Si se borró el tema elegido, pasa al que quede.
    final app = context.read<AppState>();
    setState(() => _themeId = app.themeById(_themeId).id!);
  }

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (_saving) return;
    final app = context.read<AppState>();
    final messenger = ScaffoldMessenger.of(context);
    final name = cleanUserName(_name.text);
    if (name.isEmpty) {
      setState(() => _nameError = msgUserNameEmpty);
      return;
    }
    setState(() => _saving = true);
    try {
      final others = await app.db.users();
      final taken = others.any(
        (o) =>
            o.id != widget.user?.id && userNameKey(o.name) == userNameKey(name),
      );
      if (taken) {
        setState(() => _nameError = msgUserNameTaken(name));
        return;
      }
      await app.saveUser(_build(name));
      if (!mounted) return;
      final onSaved = widget.onSaved;
      onSaved == null ? Navigator.pop(context, true) : onSaved();
    } on DataException catch (e) {
      // El servidor también valida (p. ej. otro dispositivo usó el nombre).
      if (e is! ApiException || e.status == 409) {
        if (mounted) setState(() => _nameError = e.message);
      } else {
        messenger.showSnackBar(
          SnackBar(content: Text('No se pudo guardar el perfil. $e')),
        );
      }
    } catch (e) {
      messenger.showSnackBar(
        SnackBar(
          content: Text(
            'No se pudo guardar el perfil. Revisa la conexión con el servidor. ($e)',
          ),
        ),
      );
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  AppUser _build(String name) {
    final u = AppUser(
      id: widget.user?.id,
      name: name,
      photo: _photo,
      themeId: _themeId,
      letterCase: _case,
      errorMode: _error,
      imageMode: _image,
      flexible: _flexible,
      helperButtons: _helper,
      addressMode: _address,
      autoAdvance: _autoAdvance,
      ttsVoiceName: _voiceName,
      ttsVoiceLocale: _voiceLocale,
    );
    return u;
  }

  Widget _choices<T>(
    String title,
    Map<T, String> options,
    T value,
    ValueChanged<T> onChanged,
  ) {
    return Padding(
      padding: const EdgeInsets.only(top: 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            title,
            style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
          ),
          const SizedBox(height: 6),
          Wrap(
            spacing: 8,
            runSpacing: 4,
            children: [
              for (final e in options.entries)
                ChoiceChip(
                  label: Text(e.value),
                  selected: e.key == value,
                  onSelected: (_) => setState(() => onChanged(e.key)),
                ),
            ],
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final app = context.watch<AppState>();
    final theme = app.themeById(_themeId);
    return Scaffold(
      appBar: AppBar(
        title: Text(
          widget.user == null ? 'Nuevo perfil' : 'Perfil y configuración',
        ),
        actions: [
          TextButton.icon(
            onPressed: _saving ? null : _save,
            icon: _saving
                ? const SizedBox(
                    width: 18,
                    height: 18,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : const Icon(Icons.check),
            label: const Text('Guardar'),
          ),
        ],
      ),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 640),
          child: ListView(
            padding: const EdgeInsets.all(16),
            children: [
              AppCard(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Center(
                      child: GestureDetector(
                        onTap: () async {
                          final bytes = await pickImage(context);
                          if (bytes != null) setState(() => _photo = bytes);
                        },
                        child: Stack(
                          children: [
                            Avatar(
                              photo: _photo,
                              name: _name.text,
                              size: 120,
                              color: Color(theme.accent),
                            ),
                            const Positioned(
                              right: 0,
                              bottom: 0,
                              child: CircleAvatar(
                                radius: 18,
                                child: Icon(Icons.photo_camera, size: 18),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(height: 12),
                    TextField(
                      controller: _name,
                      textCapitalization: TextCapitalization.words,
                      decoration: InputDecoration(
                        labelText: 'Nombre',
                        border: const OutlineInputBorder(),
                        errorText: _nameError,
                      ),
                      onChanged: (_) => setState(() => _nameError = null),
                      onSubmitted: (_) => _save(),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 12),
              AppCard(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'Tema',
                      style: TextStyle(
                        fontWeight: FontWeight.bold,
                        fontSize: 16,
                      ),
                    ),
                    const SizedBox(height: 6),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        for (final t in app.themes)
                          ChoiceChip(
                            avatar: Text(t.emoji),
                            label: Text(t.name),
                            selected: t.id == _themeId,
                            onSelected: (_) => setState(() => _themeId = t.id!),
                          ),
                        TextButton.icon(
                          onPressed: _manageThemes,
                          icon: const Icon(Icons.edit, size: 18),
                          label: const Text('Gestionar temas'),
                        ),
                      ],
                    ),
                    _choices(
                      '¿Cómo le llamamos?',
                      {
                        AddressMode.theme: theme.title.isEmpty
                            ? 'Como el tema (sin trato)'
                            : 'Como el tema: "${theme.title}"',
                        AddressMode.name: _name.text.trim().isEmpty
                            ? 'Por su nombre'
                            : 'Por su nombre: "${_name.text.trim()}"',
                      },
                      _address,
                      (v) => _address = v,
                    ),
                    Padding(
                      padding: const EdgeInsets.only(top: 6),
                      child: Text(
                        'Ejemplo: "${theme.phraseFor(theme.phraseAsk, AppUser(name: _name.text.trim(), themeId: _themeId, addressMode: _address))}"',
                        style: const TextStyle(fontStyle: FontStyle.italic),
                      ),
                    ),
                    _choices(
                      'Letras',
                      const {
                        LetterCase.upper: 'MAYÚSCULAS',
                        LetterCase.lower: 'minúsculas',
                        LetterCase.capitalized: 'Primera mayúscula',
                      },
                      _case,
                      (v) => _case = v,
                    ),
                    _choices(
                      'Si se equivoca',
                      const {
                        ErrorMode.saySyllable:
                            'Decirle la sílaba y que la repita',
                        ErrorMode.retry: '"Vuelve a intentarlo"',
                      },
                      _error,
                      (v) => _error = v,
                    ),
                    _choices(
                      'Imagen de la palabra',
                      const {
                        ImageMode.afterSuccess: 'Después de leerla bien',
                        ImageMode.beforeWithWord: 'Imagen y palabra a la vez',
                        ImageMode.wordThenImage:
                            'Primero palabra, luego imagen',
                        ImageMode.none: 'Sin imagen',
                      },
                      _image,
                      (v) => _image = v,
                    ),
                    const SizedBox(height: 8),
                    SwitchListTile(
                      contentPadding: EdgeInsets.zero,
                      title: const Text('Escucha flexible'),
                      subtitle: const Text(
                        'Acepta pronunciaciones aproximadas (recomendado para niños pequeños)',
                      ),
                      value: _flexible,
                      onChanged: (v) => setState(() => _flexible = v),
                    ),
                    SwitchListTile(
                      contentPadding: EdgeInsets.zero,
                      title: const Text('Botones de ayudante ✔ / ✘'),
                      subtitle: const Text(
                        'Un adulto puede marcar a mano si lo dijo bien o mal',
                      ),
                      value: _helper,
                      onChanged: (v) => setState(() => _helper = v),
                    ),
                    SwitchListTile(
                      contentPadding: EdgeInsets.zero,
                      title: const Text('Avanzar automáticamente'),
                      subtitle: const Text(
                        'Al terminar una lección o un juego, pasar al siguiente sin pulsar nada',
                      ),
                      value: _autoAdvance,
                      onChanged: (v) => setState(() => _autoAdvance = v),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 12),
              AppCard(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'Voz',
                      style: TextStyle(
                        fontWeight: FontWeight.bold,
                        fontSize: 16,
                      ),
                    ),
                    const SizedBox(height: 6),
                    if (_loadingVoices)
                      const Padding(
                        padding: EdgeInsets.symmetric(vertical: 10),
                        child: LinearProgressIndicator(minHeight: 3),
                      )
                    else if (_voices.isEmpty)
                      const Padding(
                        padding: EdgeInsets.symmetric(vertical: 4),
                        child: Text(
                          'No se encontraron voces es-ES en este dispositivo. Se usará la del sistema.',
                          style: TextStyle(fontStyle: FontStyle.italic),
                        ),
                      ),
                    Wrap(
                      spacing: 8,
                      runSpacing: 4,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        ChoiceChip(
                          label: const Text('Predeterminada del sistema'),
                          selected: _voiceName.isEmpty,
                          onSelected: (_) => setState(() {
                            _voiceName = '';
                            _voiceLocale = '';
                          }),
                        ),
                        for (final v in _voices)
                          ChoiceChip(
                            label: Text(v.label),
                            selected:
                                _voiceName == v.name &&
                                _voiceLocale == v.locale,
                            onSelected: (_) => setState(() {
                              _voiceName = v.name;
                              _voiceLocale = v.locale;
                            }),
                          ),
                      ],
                    ),
                    Padding(
                      padding: const EdgeInsets.only(top: 8),
                      child: OutlinedButton.icon(
                        onPressed: _previewing ? null : _previewVoice,
                        icon: const Icon(Icons.volume_up),
                        label: const Text('Probar voz'),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
