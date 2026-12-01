import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../core/syllables.dart';
import '../models/models.dart';
import '../state/app_state.dart';
import 'widgets.dart';

/// Pasos de una lección: la app enseña, el niño dice, y luego lee palabras.
enum _Phase { show, ask, words, finished }

enum _Status { speaking, listening, waiting }

class LearnGameScreen extends StatefulWidget {
  final LearnGroup group;
  final bool hasNext;
  const LearnGameScreen({
    super.key,
    required this.group,
    required this.hasNext,
  });

  @override
  State<LearnGameScreen> createState() => _LearnGameScreenState();
}

class _LearnGameScreenState extends State<LearnGameScreen> {
  late final AppState _app = context.read<AppState>();
  late final AppUser _user = _app.user!;
  final _burst = GlobalKey<EmojiBurstState>();

  List<LearnItem> _items = [];
  List<LearnItem> _words = [];

  /// Elementos ya dichos bien (ahora o en otra sesión).
  Set<String> _completed = {};
  bool _loading = true;
  Object? _error;
  _Phase _phase = _Phase.show;
  _Status _status = _Status.speaking;
  int _idx = 0;
  int _errors = 0;
  bool _ok = false;
  bool _wrong = false;
  String _heard = '';

  /// Cambia con cada paso nuevo; invalida los que estén en curso.
  int _token = 0;

  ThemeDef get _theme => _app.theme;
  List<LearnItem> get _list => _phase == _Phase.words ? _words : _items;
  LearnItem get _item => _list[_idx];
  bool get _allDone =>
      [..._items, ..._words].every((i) => _completed.contains(i.key));
  bool _stale(int t) => !mounted || t != _token;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _token++;
    _app.speech.stop();
    super.dispose();
  }

  Future<void> _load() async {
    try {
      final all = await _app.db.learnItems(widget.group.key);
      final done = await _app.db.learnCompleted(_user.id!);
      await _app.speech.ensureStt();
      if (!mounted) return;
      setState(() {
        _items = all.where((i) => !i.isWord).toList();
        _words = all.where((i) => i.isWord).toList();
        _completed = done;
        _loading = false;
        _error = null;
      });
    } catch (e) {
      if (mounted) setState(() => _error = e);
      return;
    }
    // Si ya dijo todas las sílabas y solo faltan palabras, sigue por ahí.
    final sylDone = _items.every((i) => _completed.contains(i.key));
    sylDone && !_allDone ? _start(_Phase.words) : _present();
  }

  Future<void> _say(String text) async {
    if (mounted) setState(() => _status = _Status.speaking);
    await _app.speech.speak(text);
  }

  /// La app muestra y dice todos los elementos, uno a uno.
  Future<void> _present() async {
    final t = ++_token;
    setState(() {
      _phase = _Phase.show;
      _idx = 0;
      _heard = '';
      _ok = _wrong = false;
    });
    await _say('Mira y escucha');
    for (var i = 0; i < _items.length; i++) {
      if (_stale(t)) return;
      setState(() => _idx = i);
      await _say(_items[i].speech);
      if (_stale(t)) return;
      await Future.delayed(const Duration(milliseconds: 900));
    }
    if (_stale(t)) return;
    await _say('¡Ahora tú!');
    if (_stale(t)) return;
    _start(_Phase.ask);
  }

  void _start(_Phase phase) {
    setState(() {
      _phase = phase;
      // Empieza por lo que falta; si está todo, repasa desde el principio.
      final first = _list.indexWhere((i) => !_completed.contains(i.key));
      _idx = first < 0 ? 0 : first;
    });
    _ask(intro: phase == _Phase.words ? 'Ahora vamos a leer palabras' : null);
  }

  Future<void> _ask({String? intro}) async {
    final t = ++_token;
    setState(() {
      _errors = 0;
      _heard = '';
      _ok = _wrong = false;
    });
    if (intro != null) {
      await _say(intro);
      if (_stale(t)) return;
    }
    if (_idx == 0 || intro != null) {
      await _say(_app.phrase(_theme.phraseAsk));
      if (_stale(t)) return;
    }
    _listen(t);
  }

  Future<void> _listen(int t) async {
    if (_stale(t)) return;
    if (!_app.speech.sttAvailable) {
      setState(() => _status = _Status.waiting);
      return;
    }
    setState(() => _status = _Status.listening);
    final heard = await _app.speech.listen();
    if (_stale(t)) return;
    if (heard == null) {
      setState(() {
        _status = _Status.waiting;
        _heard = '';
      });
      return;
    }
    setState(() => _heard = heard.first);
    matchLearn(_item, widget.group.section, heard, flexible: _user.flexible)
        ? _correct(t)
        : _incorrect(t);
  }

  Future<void> _correct(int t) async {
    final item = _item;
    setState(() {
      _ok = true;
      _status = _Status.speaking;
    });
    _burst.currentState?.fire(count: item.isWord ? 26 : 8);
    try {
      await _app.db.recordLearn(_user.id!, item.key, _errors);
      _completed.add(item.key);
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('No se pudo guardar el avance: revisa la conexión.'),
          ),
        );
      }
    }
    if (_stale(t)) return;
    await _say(item.isWord ? '¡Muy bien!' : '¡Bien!');
    if (_stale(t)) return;
    await Future.delayed(Duration(milliseconds: item.isWord ? 1500 : 300));
    if (_stale(t)) return;
    _next();
  }

  Future<void> _incorrect(int t) async {
    _errors++;
    setState(() => _wrong = true);
    await _say(
      _user.errorMode == ErrorMode.saySyllable
          ? _item.speech
          : _app.phrase(_theme.phraseRetry),
    );
    if (_stale(t)) return;
    setState(() => _wrong = false);
    _listen(t);
  }

  void _next() {
    if (_idx + 1 < _list.length) {
      setState(() => _idx++);
      _ask();
    } else if (_phase == _Phase.ask &&
        _words.isNotEmpty &&
        _items.every((i) => _completed.contains(i.key))) {
      _start(_Phase.words);
    } else if (_phase == _Phase.ask && _words.isNotEmpty) {
      // Saltó alguna: las palabras esperan a que logre todas las sílabas.
      _start(_Phase.ask);
    } else {
      final t = ++_token;
      setState(() => _phase = _Phase.finished);
      if (_allDone) _burst.currentState?.fire(count: 40);
      if (_allDone && widget.hasNext && _app.user?.autoAdvance == true) {
        final navigator = Navigator.of(context);
        Future.delayed(const Duration(milliseconds: 1200), () {
          if (_stale(t)) return;
          navigator.pop(true);
        });
      }
    }
  }

  /// Botones: invalidan lo que esté en curso.
  void _manual(void Function(int t) action) {
    final t = ++_token;
    _app.speech.cancelListen();
    action(t);
  }

  Future<void> _hint(int t) async {
    await _say(_item.speech);
    _listen(t);
  }

  void _move(int delta) {
    _app.speech.stop();
    _token++;
    if (delta > 0) return _next();
    setState(() => _idx--);
    _ask();
  }

  Widget _tile(String text, Color bg, Color fg, {double size = 84}) =>
      AnimatedContainer(
        duration: const Duration(milliseconds: 250),
        margin: const EdgeInsets.all(5),
        padding: EdgeInsets.symmetric(horizontal: size / 5, vertical: 6),
        decoration: BoxDecoration(
          color: bg,
          borderRadius: BorderRadius.circular(22),
        ),
        child: Text(
          text,
          style: TextStyle(
            fontSize: size,
            fontWeight: FontWeight.w900,
            color: fg,
          ),
        ),
      );

  Widget _big(Color accent) {
    final bg = _ok
        ? Colors.green.shade400
        : (_wrong ? Colors.red.shade400 : accent);
    final parts = _item.parts;
    return FittedBox(
      fit: BoxFit.scaleDown,
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          for (var i = 0; i < parts.length; i++)
            _tile(
              applyCase(parts[i], _user.letterCase, first: i == 0),
              bg,
              Colors.white,
              size: _item.isWord ? 72 : 110,
            ),
        ],
      ),
    );
  }

  /// Fila con todos los elementos de la lección; el actual va resaltado.
  Widget _row(Color accent) => Wrap(
    alignment: WrapAlignment.center,
    children: [
      for (var i = 0; i < _items.length; i++)
        _tile(
          applyCase(_items[i].text, _user.letterCase),
          _phase != _Phase.words && i == _idx
              ? accent
              : (_phase != _Phase.show && _completed.contains(_items[i].key)
                    ? Colors.green.shade400
                    : Colors.white),
          _phase != _Phase.words && i == _idx ||
                  _phase != _Phase.show && _completed.contains(_items[i].key)
              ? Colors.white
              : Colors.black54,
          size: 34,
        ),
    ],
  );

  Widget _controls(Color accent) {
    if (_phase == _Phase.show) {
      return FilledButton.tonalIcon(
        onPressed: () {
          _app.speech.stop();
          _start(_Phase.ask);
        },
        icon: const Icon(Icons.skip_next),
        label: const Text('¡Ya me las sé!'),
      );
    }
    final listening = _status == _Status.listening;
    final stt = _app.speech.sttAvailable;
    // Hay sílabas que el reconocedor de voz no entiende: tras 3 fallos, un
    // adulto puede validar.
    final manual = _user.helperButtons || !stt || _errors >= 3;
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            IconButton.filledTonal(
              tooltip: 'Anterior',
              iconSize: 28,
              onPressed: _idx > 0 && !_ok ? () => _move(-1) : null,
              icon: const Icon(Icons.navigate_before),
            ),
            const SizedBox(width: 12),
            IconButton.filledTonal(
              tooltip: 'Escuchar ayuda',
              iconSize: 32,
              onPressed: _ok ? null : () => _manual(_hint),
              icon: const Icon(Icons.volume_up),
            ),
            const SizedBox(width: 12),
            if (stt)
              FloatingActionButton.large(
                heroTag: 'mic',
                tooltip: 'Hablar',
                backgroundColor: listening ? Colors.red : accent,
                foregroundColor: Colors.white,
                onPressed: listening || _ok ? null : () => _manual(_listen),
                child: Icon(listening ? Icons.hearing : Icons.mic, size: 48),
              ),
            const SizedBox(width: 12),
            IconButton.filledTonal(
              tooltip: 'Siguiente',
              iconSize: 28,
              onPressed: _ok ? null : () => _move(1),
              icon: const Icon(Icons.navigate_next),
            ),
          ],
        ),
        const SizedBox(height: 8),
        ValueListenableBuilder<bool>(
          valueListenable: _app.speech.ready,
          builder: (_, ready, _) => Text(switch (_status) {
            _Status.speaking => '',
            _Status.listening =>
              ready ? '¡Habla ahora!' : 'Preparando el micrófono…',
            _Status.waiting =>
              stt
                  ? 'Toca el micrófono y dilo'
                  : 'Micrófono no disponible: usa los botones',
          }, style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w600)),
        ),
        if (_heard.isNotEmpty)
          Text('Oí: "$_heard"', style: const TextStyle(color: Colors.black54)),
        if (manual && !_ok) ...[
          const SizedBox(height: 8),
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              FilledButton.icon(
                style: FilledButton.styleFrom(backgroundColor: Colors.green),
                onPressed: () => _manual(_correct),
                icon: const Icon(Icons.check),
                label: const Text('Bien'),
              ),
              const SizedBox(width: 16),
              FilledButton.icon(
                style: FilledButton.styleFrom(backgroundColor: Colors.red),
                onPressed: () => _manual(_incorrect),
                icon: const Icon(Icons.close),
                label: const Text('Mal'),
              ),
            ],
          ),
        ],
      ],
    );
  }

  Widget _finished() => Center(
    child: Panel(
      padding: const EdgeInsets.all(28),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Mascot(emoji: _theme.emoji, size: 90),
          Text(
            _allDone ? '¡Lección completada!' : '¡Casi! Aún te faltan algunas',
            textAlign: TextAlign.center,
            style: const TextStyle(fontSize: 26, fontWeight: FontWeight.w900),
          ),
          const SizedBox(height: 16),
          if (_allDone && widget.hasNext)
            _app.user?.autoAdvance == true
                ? const Padding(
                    padding: EdgeInsets.only(bottom: 8),
                    child: Text(
                      'Pasando a la siguiente lección…',
                      textAlign: TextAlign.center,
                    ),
                  )
                : FilledButton.icon(
                    onPressed: () => Navigator.pop(context, true),
                    icon: const Icon(Icons.arrow_forward),
                    label: const Text('Siguiente lección'),
                  ),
          TextButton.icon(
            onPressed: _allDone || _words.isEmpty
                ? _present
                : () => _start(_Phase.words),
            icon: const Icon(Icons.replay),
            label: Text(_allDone ? 'Otra vez' : 'Seguir'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Volver'),
          ),
        ],
      ),
    ),
  );

  Widget _play(Color accent) => Column(
    children: [
      Padding(
        padding: const EdgeInsets.fromLTRB(48, 12, 12, 4),
        child: Text(
          switch (_phase) {
            _Phase.show => 'Mira y escucha',
            _Phase.ask => _app.phrase(_theme.phraseAsk),
            _ => 'Lee la palabra (${_idx + 1} de ${_words.length})',
          },
          textAlign: TextAlign.center,
          style: const TextStyle(fontSize: 24, fontWeight: FontWeight.w900),
        ),
      ),
      Expanded(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(16),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                _big(accent),
                if (_item.isWord &&
                    _item.emoji.isNotEmpty &&
                    (_ok && _user.imageMode != ImageMode.none ||
                        _user.imageMode == ImageMode.beforeWithWord))
                  Text(_item.emoji, style: const TextStyle(fontSize: 90)),
                const SizedBox(height: 16),
                _row(accent),
              ],
            ),
          ),
        ),
      ),
      Padding(
        padding: const EdgeInsets.only(bottom: 20),
        child: _controls(accent),
      ),
    ],
  );

  @override
  Widget build(BuildContext context) {
    final accent = Color(_theme.accent);
    return Scaffold(
      body: ThemedBackground(
        theme: _theme,
        child: SafeArea(
          child: Stack(
            fit: StackFit.expand,
            children: [
              if (_error != null)
                Center(
                  child: FilledButton.icon(
                    onPressed: _load,
                    icon: const Icon(Icons.refresh),
                    label: const Text('No se pudo cargar. Reintentar'),
                  ),
                )
              else if (_loading)
                const Center(child: CircularProgressIndicator())
              else if (_phase == _Phase.finished)
                _finished()
              else
                _play(accent),
              Positioned(
                left: 4,
                top: 4,
                child: IconButton(
                  tooltip: 'Volver',
                  icon: const Icon(Icons.arrow_back),
                  onPressed: () => Navigator.pop(context),
                ),
              ),
              Positioned.fill(
                child: EmojiBurst(key: _burst, emojis: _theme.decorList),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
