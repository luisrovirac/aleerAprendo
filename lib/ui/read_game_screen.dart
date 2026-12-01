import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../core/syllables.dart';
import '../models/models.dart';
import '../state/app_state.dart';
import 'admin/admin_login_screen.dart';
import 'user_editor_screen.dart';
import 'widgets.dart';

enum _Status { speaking, listening, waiting }

/// Acuse de recibo al leer bien una sílaba.
const _phraseSyllable = '¡Bien!';

/// Acuse de recibo al leer bien la palabra completa.
const _phraseWord = '¡Muy bien!';

/// Juego de lectura en voz alta: sílaba a sílaba o palabra completa.
class ReadGameScreen extends StatefulWidget {
  final bool wholeWord;
  const ReadGameScreen({super.key, required this.wholeWord});

  @override
  State<ReadGameScreen> createState() => _ReadGameScreenState();
}

class _ReadGameScreenState extends State<ReadGameScreen> {
  late final AppState _app = context.read<AppState>();
  final _burst = GlobalKey<EmojiBurstState>();

  List<Word> _words = [];
  bool _loading = true;
  bool _finishedAll = false;
  int _idx = 0;
  int _syl = 0;
  bool _wholePhase = false;
  bool _success = false;
  bool _showImage = false;
  bool _wrong = false;
  int _errors = 0;
  String _heard = '';
  String _notHeard = '';
  _Status _status = _Status.speaking;

  /// Cambia cada vez que se inicia un paso nuevo; invalida los pasos en curso.
  int _token = 0;

  AppUser get _user => _app.user!;
  ThemeDef get _theme => _app.theme;
  GameMode get _mode =>
      widget.wholeWord ? GameMode.wholeWord : GameMode.syllables;
  Word get _word => _words[_idx];
  String get _target => _wholePhase ? _word.text : _word.syllableList[_syl];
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
    final words = await _app.db.words(onlyActive: true);
    final done = await _app.db.completedWordIds(_user.id!, _mode);
    await _app.speech.ensureStt();
    if (!mounted) return;
    final first = words.indexWhere((w) => !done.contains(w.id));
    setState(() {
      _words = words;
      _idx = first < 0 ? 0 : first;
      _loading = false;
    });
    if (words.isNotEmpty) _startWord();
  }

  Future<void> _startWord() async {
    final t = ++_token;
    setState(() {
      _syl = 0;
      _errors = 0;
      _heard = '';
      _success = false;
      _wrong = false;
      _finishedAll = false;
      _wholePhase = widget.wholeWord;
      _showImage = _user.imageMode == ImageMode.beforeWithWord;
      _status = _Status.speaking;
    });
    if (_user.imageMode == ImageMode.wordThenImage) {
      await Future.delayed(const Duration(milliseconds: 1400));
      if (_stale(t)) return;
      setState(() => _showImage = true);
    }
    if (_wholePhase) {
      await _say(_app.phrase(_theme.phraseAsk));
      if (_stale(t)) return;
    }
    _listen(t);
  }

  Future<void> _say(String text) async {
    if (mounted) setState(() => _status = _Status.speaking);
    await _app.speech.speak(text);
  }

  Future<void> _listen(int t) async {
    if (_stale(t)) return;
    if (!_app.speech.sttAvailable) {
      setState(() => _status = _Status.waiting);
      return;
    }
    setState(() {
      _status = _Status.listening;
      _notHeard = '';
    });
    final heard = await _app.speech.listen();
    if (_stale(t)) return;
    if (heard == null) {
      final err = _app.speech.lastError;
      setState(() {
        _status = _Status.waiting;
        _heard = '';
        _notHeard = err == null ? 'No te oí' : 'No te oí ($err)';
      });
      return;
    }
    _notHeard = '';
    setState(() => _heard = heard.first);
    // Si en vez de la sílaba dice la palabra entera, también vale.
    if (!_wholePhase &&
        _word.syllableList.length > 1 &&
        matchWord(_word.text, heard, flexible: _user.flexible)) {
      return _wordDone(t);
    }
    final ok = _wholePhase
        ? matchWord(_target, heard, flexible: _user.flexible)
        : matchSyllable(_target, heard, flexible: _user.flexible);
    ok ? _correct(t) : _incorrect(t);
  }

  Future<void> _correct(int t) async {
    final syllables = _word.syllableList;
    if (!_wholePhase) {
      final isLast = _syl >= syllables.length - 1;
      if (!isLast || syllables.length > 1) {
        _burst.currentState?.fire(count: 8);
        await _say(_phraseSyllable);
        if (_stale(t)) return;
        if (!isLast) {
          setState(() => _syl++);
        } else {
          setState(() => _wholePhase = true);
          await _say(_app.phrase(_theme.phraseAsk));
          if (_stale(t)) return;
        }
        return _listen(t);
      }
    }
    return _wordDone(t);
  }

  /// Palabra terminada: celebra, guarda el progreso y pasa a la siguiente.
  Future<void> _wordDone(int t) async {
    final showsImage = _user.imageMode != ImageMode.none && _word.hasPicture;
    setState(() {
      _success = true;
      _showImage = showsImage;
    });
    _burst.currentState?.fire();
    await _app.db.recordResult(_user.id!, _word.id!, _mode, _errors);
    await _say(_phraseWord);
    if (_stale(t)) return;
    await Future.delayed(Duration(milliseconds: showsImage ? 2500 : 900));
    if (_stale(t)) return;
    _next();
  }

  Future<void> _incorrect(int t) async {
    _errors++;
    setState(() => _wrong = true);
    await _say(
      _user.errorMode == ErrorMode.saySyllable
          ? _target.toLowerCase()
          : _app.phrase(_theme.phraseRetry),
    );
    if (_stale(t)) return;
    setState(() => _wrong = false);
    _listen(t);
  }

  void _next() {
    if (_idx + 1 >= _words.length) {
      final t = ++_token;
      setState(() => _finishedAll = true);
      _burst.currentState?.fire(count: 40);
      if (_app.user?.autoAdvance == true) {
        final navigator = Navigator.of(context);
        Future.delayed(const Duration(milliseconds: 1200), () {
          if (_stale(t)) return;
          navigator.pop(true);
        });
      }
    } else {
      _idx++;
      _startWord();
    }
  }

  /// Acciones manuales (ayudante adulto o botones): invalidan lo que esté en curso.
  void _manual(void Function(int t) action) {
    final t = ++_token;
    _app.speech.cancelListen();
    action(t);
  }

  /// Salta directamente a la palabra [i] (botones Inicio/Anterior/Siguiente/Final).
  void _goTo(int i) {
    if (_words.isEmpty) return;
    _app.speech.stop();
    _manual((_) {
      _idx = i.clamp(0, _words.length - 1);
      _startWord();
    });
  }

  /// Abre configuración o administración pausando el juego; al volver
  /// recarga las palabras (pueden haber cambiado) y retoma la palabra actual.
  Future<void> _openScreen(Widget screen) async {
    _token++;
    _app.speech.cancelListen();
    _app.speech.stop();
    await Navigator.push(context, MaterialPageRoute(builder: (_) => screen));
    if (!mounted || _app.user == null) return;
    final currentId = _words.isEmpty ? null : _words[_idx].id;
    final words = await _app.db.words(onlyActive: true);
    if (!mounted) return;
    final keep = words.indexWhere((w) => w.id == currentId);
    setState(() {
      _words = words;
      _idx = keep >= 0
          ? keep
          : _idx.clamp(0, words.isEmpty ? 0 : words.length - 1);
    });
    if (words.isNotEmpty && !_finishedAll) _startWord();
  }

  Future<void> _hint(int t) async {
    await _say(_target.toLowerCase());
    if (_stale(t)) return;
    _listen(t);
  }

  Widget _wordView(Color accent) {
    final syllables = _word.syllableList;
    final showWhole = widget.wholeWord;
    final parts = showWhole ? [_word.text] : syllables;
    return FittedBox(
      fit: BoxFit.scaleDown,
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          for (var i = 0; i < parts.length; i++)
            Builder(
              builder: (context) {
                final current =
                    !_success && (_wholePhase || (!showWhole && i == _syl));
                final done =
                    _success || (!showWhole && !_wholePhase && i < _syl);
                final bg = current
                    ? (_wrong ? Colors.red.shade400 : accent)
                    : done
                    ? Colors.green.shade400
                    : Colors.white;
                final pointed =
                    !showWhole && !_wholePhase && !_success && i == _syl;
                return Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    AnimatedScale(
                      scale: current && !_wholePhase ? 1.12 : 1,
                      duration: const Duration(milliseconds: 250),
                      curve: Curves.easeOutBack,
                      child: AnimatedContainer(
                        duration: const Duration(milliseconds: 250),
                        margin: EdgeInsets.symmetric(
                          horizontal: showWhole ? 0 : 5,
                        ),
                        padding: const EdgeInsets.symmetric(
                          horizontal: 18,
                          vertical: 10,
                        ),
                        decoration: BoxDecoration(
                          color: bg,
                          borderRadius: BorderRadius.circular(22),
                          boxShadow: [
                            if (current)
                              BoxShadow(
                                blurRadius: 18,
                                color: bg.withValues(alpha: 0.7),
                              ),
                          ],
                        ),
                        child: Text(
                          applyCase(parts[i], _user.letterCase, first: i == 0),
                          style: TextStyle(
                            fontSize: 84,
                            fontWeight: FontWeight.w900,
                            letterSpacing: 2,
                            color: current || done
                                ? Colors.white
                                : Colors.black54,
                          ),
                        ),
                      ),
                    ),
                    if (!showWhole)
                      AnimatedOpacity(
                        opacity: pointed ? 1 : 0,
                        duration: const Duration(milliseconds: 250),
                        child: const _PointingHand(),
                      ),
                  ],
                );
              },
            ),
        ],
      ),
    );
  }

  Widget _controls(Color accent) {
    final manual = _user.helperButtons || !_app.speech.sttAvailable;
    final listening = _status == _Status.listening;
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            IconButton.filledTonal(
              tooltip: 'Escuchar ayuda',
              iconSize: 32,
              onPressed: () => _manual(_hint),
              icon: const Icon(Icons.volume_up),
            ),
            const SizedBox(width: 20),
            if (_app.speech.sttAvailable)
              AnimatedScale(
                scale: listening ? 1.15 : 1,
                duration: const Duration(milliseconds: 300),
                child: FloatingActionButton.large(
                  heroTag: 'mic',
                  backgroundColor: listening ? Colors.red : accent,
                  foregroundColor: Colors.white,
                  onPressed: listening ? null : () => _manual(_listen),
                  child: Icon(listening ? Icons.hearing : Icons.mic, size: 48),
                ),
              ),
          ],
        ),
        const SizedBox(height: 12),
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            IconButton.filledTonal(
              tooltip: 'Inicio',
              iconSize: 28,
              onPressed: _idx > 0 ? () => _goTo(0) : null,
              icon: const Icon(Icons.first_page),
            ),
            const SizedBox(width: 8),
            IconButton.filledTonal(
              tooltip: 'Anterior',
              iconSize: 28,
              onPressed: _idx > 0 ? () => _goTo(_idx - 1) : null,
              icon: const Icon(Icons.navigate_before),
            ),
            const SizedBox(width: 8),
            IconButton.filledTonal(
              tooltip: 'Siguiente',
              iconSize: 28,
              onPressed: _idx < _words.length - 1
                  ? () => _goTo(_idx + 1)
                  : null,
              icon: const Icon(Icons.navigate_next),
            ),
            const SizedBox(width: 8),
            IconButton.filledTonal(
              tooltip: 'Final',
              iconSize: 28,
              onPressed: _idx < _words.length - 1
                  ? () => _goTo(_words.length - 1)
                  : null,
              icon: const Icon(Icons.last_page),
            ),
          ],
        ),
        const SizedBox(height: 8),
        if (listening)
          ValueListenableBuilder<bool>(
            valueListenable: _app.speech.ready,
            builder: (_, ready, _) => Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  ready ? '¡Habla ahora!' : 'Preparando el micrófono…',
                  style: const TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                if (ready && !kIsWeb)
                  Padding(
                    padding: const EdgeInsets.only(top: 6),
                    child: SizedBox(
                      width: 160,
                      child: ValueListenableBuilder<double>(
                        valueListenable: _app.speech.level,
                        builder: (_, v, _) => LinearProgressIndicator(
                          value: v,
                          minHeight: 8,
                          borderRadius: BorderRadius.circular(4),
                          color: Colors.red,
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          )
        else
          Text(switch (_status) {
            _Status.listening => '',
            _Status.speaking => '',
            _Status.waiting =>
              _app.speech.sttAvailable
                  ? 'Toca el micrófono y lee'
                  : 'Micrófono no disponible: usa los botones',
          }, style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w600)),
        if (_heard.isNotEmpty)
          Text('Oí: "$_heard"', style: const TextStyle(color: Colors.black54))
        else if (_notHeard.isNotEmpty && _status == _Status.waiting)
          Text(
            '$_notHeard. Toca el micrófono y habla más fuerte.',
            textAlign: TextAlign.center,
            style: const TextStyle(color: Colors.black54),
          ),
        if (manual) ...[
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
          const Text(
            '¡Terminaste todas las palabras!',
            textAlign: TextAlign.center,
            style: TextStyle(fontSize: 26, fontWeight: FontWeight.w900),
          ),
          const SizedBox(height: 16),
          FilledButton.icon(
            onPressed: () {
              _idx = 0;
              _startWord();
            },
            icon: const Icon(Icons.replay),
            label: const Text('Otra vez'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Volver'),
          ),
        ],
      ),
    ),
  );

  @override
  Widget build(BuildContext context) {
    final accent = Color(_theme.accent);
    Widget body;
    if (_loading) {
      body = const Center(child: CircularProgressIndicator());
    } else if (_words.isEmpty) {
      body = const Center(child: Text('No hay palabras activas.'));
    } else if (_finishedAll) {
      body = _finished();
    } else {
      body = Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(56, 12, 112, 12),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(8),
              child: LinearProgressIndicator(
                minHeight: 12,
                value: _idx / _words.length,
                color: accent,
              ),
            ),
          ),
          Expanded(
            child: Align(
              alignment: Alignment.topCenter,
              child: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const SizedBox(height: 8),
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 16),
                      child: _wordView(accent),
                    ),
                    const SizedBox(height: 12),
                    AnimatedSwitcher(
                      duration: const Duration(milliseconds: 400),
                      transitionBuilder: (c, a) =>
                          ScaleTransition(scale: a, child: c),
                      child: _showImage && _word.hasPicture
                          ? WordPicture(
                              key: ValueKey(_word.id),
                              word: _word,
                              size: 150,
                            )
                          : (_success
                                ? Mascot(emoji: _theme.emoji, size: 90)
                                : const SizedBox.shrink()),
                    ),
                    const SizedBox(height: 8),
                    if (_wholePhase && !_success && !widget.wholeWord)
                      Text(
                        _app.phrase(_theme.phraseAsk),
                        style: const TextStyle(
                          fontSize: 24,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    if (_success)
                      Text(
                        _phraseWord,
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          fontSize: 28,
                          fontWeight: FontWeight.w900,
                          color: accent,
                        ),
                      ),
                  ],
                ),
              ),
            ),
          ),
          if (!_success)
            Padding(
              padding: const EdgeInsets.only(bottom: 20),
              child: _controls(accent),
            ),
        ],
      );
    }
    return Scaffold(
      body: ThemedBackground(
        theme: _theme,
        child: SafeArea(
          child: Stack(
            children: [
              body,
              Positioned(
                left: 4,
                top: 4,
                child: IconButton(
                  icon: const Icon(Icons.arrow_back),
                  onPressed: () => Navigator.pop(context),
                ),
              ),
              Positioned(
                right: 4,
                top: 4,
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    IconButton(
                      tooltip: 'Administración',
                      icon: const Icon(Icons.lock_outline),
                      onPressed: () => _openScreen(const AdminLoginScreen()),
                    ),
                    IconButton(
                      tooltip: 'Configuración',
                      icon: const Icon(Icons.settings),
                      onPressed: () =>
                          _openScreen(UserEditorScreen(user: _user)),
                    ),
                  ],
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

/// Mano con el índice hacia arriba que da saltitos bajo la sílaba actual.
class _PointingHand extends StatefulWidget {
  const _PointingHand();

  @override
  State<_PointingHand> createState() => _PointingHandState();
}

class _PointingHandState extends State<_PointingHand>
    with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 600),
  )..repeat(reverse: true);

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
    animation: _c,
    builder: (_, child) => Transform.translate(
      offset: Offset(0, 4 + 8 * Curves.easeInOut.transform(_c.value)),
      child: child,
    ),
    child: const Text('👆', style: TextStyle(fontSize: 64)),
  );
}
