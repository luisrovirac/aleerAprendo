import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../core/syllables.dart';
import '../models/models.dart';
import '../state/app_state.dart';
import 'widgets.dart';

/// Juego "Escucha y elige": la app dice una palabra y el niño toca la correcta.
class ChooseGameScreen extends StatefulWidget {
  const ChooseGameScreen({super.key});

  @override
  State<ChooseGameScreen> createState() => _ChooseGameScreenState();
}

class _ChooseGameScreenState extends State<ChooseGameScreen> {
  late final AppState _app = context.read<AppState>();
  final _burst = GlobalKey<EmojiBurstState>();

  List<Word> _words = [];
  List<Word> _options = [];
  final Set<int> _wrongIds = {};
  bool _loading = true;
  bool _finishedAll = false;
  bool _success = false;
  int _idx = 0;
  int _errors = 0;
  int _token = 0;

  AppUser get _user => _app.user!;
  ThemeDef get _theme => _app.theme;
  Word get _word => _words[_idx];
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
    final done = await _app.db.completedWordIds(
      _user.id!,
      GameMode.listenChoose,
    );
    if (!mounted) return;
    final first = words.indexWhere((w) => !done.contains(w.id));
    setState(() {
      _words = words;
      _idx = first < 0 ? 0 : first;
      _loading = false;
    });
    if (words.length >= 2) _startWord();
  }

  void _startWord() {
    ++_token;
    final others = _words.where((w) => w.id != _word.id).toList()..shuffle();
    setState(() {
      _options = [_word, ...others.take(2)]..shuffle();
      _wrongIds.clear();
      _errors = 0;
      _success = false;
      _finishedAll = false;
    });
    _app.speech.speak(_word.text.toLowerCase());
  }

  Future<void> _tap(Word w) async {
    if (_success) return;
    final navigator = Navigator.of(context);
    final t = ++_token;
    if (w.id != _word.id) {
      _errors++;
      setState(() => _wrongIds.add(w.id!));
      await _app.speech.speak(
        _user.errorMode == ErrorMode.saySyllable
            ? _word.text.toLowerCase()
            : _app.phrase(_theme.phraseRetry),
      );
      return;
    }
    setState(() => _success = true);
    _burst.currentState?.fire();
    await _app.db.recordResult(
      _user.id!,
      _word.id!,
      GameMode.listenChoose,
      _errors,
    );
    await _app.speech.speak('¡Muy bien!');
    if (_stale(t)) return;
    await Future.delayed(const Duration(milliseconds: 1800));
    if (_stale(t)) return;
    if (_idx + 1 >= _words.length) {
      setState(() => _finishedAll = true);
      _burst.currentState?.fire(count: 40);
      if (_app.user?.autoAdvance == true) {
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

  @override
  Widget build(BuildContext context) {
    final accent = Color(_theme.accent);
    final showImage = _success && _user.imageMode != ImageMode.none;
    Widget body;
    if (_loading) {
      body = const Center(child: CircularProgressIndicator());
    } else if (_words.length < 2) {
      body = const Center(
        child: Text('Se necesitan al menos 2 palabras activas.'),
      );
    } else if (_finishedAll) {
      body = Center(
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
    } else {
      body = Column(
        children: [
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 56, vertical: 12),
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
            child: Center(
              child: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    AnimatedSwitcher(
                      duration: const Duration(milliseconds: 400),
                      transitionBuilder: (c, a) =>
                          ScaleTransition(scale: a, child: c),
                      child: showImage && _word.hasPicture
                          ? WordPicture(
                              key: ValueKey(_word.id),
                              word: _word,
                              size: 130,
                            )
                          : Mascot(emoji: _theme.emoji, size: 80),
                    ),
                    const SizedBox(height: 8),
                    FloatingActionButton.large(
                      heroTag: 'speak',
                      backgroundColor: accent,
                      foregroundColor: Colors.white,
                      onPressed: () =>
                          _app.speech.speak(_word.text.toLowerCase()),
                      child: const Icon(Icons.volume_up, size: 48),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      _success ? '¡Muy bien!' : 'Escucha y toca la palabra',
                      textAlign: TextAlign.center,
                      style: const TextStyle(
                        fontSize: 22,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    const SizedBox(height: 16),
                    Wrap(
                      alignment: WrapAlignment.center,
                      spacing: 16,
                      runSpacing: 16,
                      children: [
                        for (final w in _options)
                          AnimatedOpacity(
                            duration: const Duration(milliseconds: 300),
                            opacity: _wrongIds.contains(w.id) ? 0.35 : 1,
                            child: Material(
                              elevation: 4,
                              borderRadius: BorderRadius.circular(24),
                              color: _success && w.id == _word.id
                                  ? Colors.green.shade400
                                  : Colors.white,
                              child: InkWell(
                                borderRadius: BorderRadius.circular(24),
                                onTap: _wrongIds.contains(w.id)
                                    ? null
                                    : () => _tap(w),
                                child: Padding(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 28,
                                    vertical: 16,
                                  ),
                                  child: Text(
                                    applyCase(w.text, _user.letterCase),
                                    style: TextStyle(
                                      fontSize: 52,
                                      fontWeight: FontWeight.w900,
                                      color: _success && w.id == _word.id
                                          ? Colors.white
                                          : Colors.black87,
                                    ),
                                  ),
                                ),
                              ),
                            ),
                          ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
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
