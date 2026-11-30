import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../models/models.dart';
import '../state/app_state.dart';
import 'choose_game_screen.dart';
import 'learn_map_screen.dart';
import 'read_game_screen.dart';
import 'user_editor_screen.dart';
import 'widgets.dart';

/// Menú del niño: elige modalidad de juego.
class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  Map<GameMode, int> _done = {};
  int _total = 0;
  Map<LearnSection, int> _learnDone = {};
  Map<LearnSection, int> _learnTotal = {};

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final app = context.read<AppState>();
    final user = app.user;
    if (user == null) return;
    final done = await app.db.progressCounts(user.id!);
    final total = (await app.db.words(onlyActive: true)).length;
    final groups = await app.db.learnGroups();
    final section = {for (final g in groups) g.key: g.section};
    final learnTotal = <LearnSection, int>{};
    for (final g in groups) {
      learnTotal[g.section] = (learnTotal[g.section] ?? 0) + g.itemCount;
    }
    final learnDone = <LearnSection, int>{};
    for (final k in await app.db.learnCompleted(user.id!)) {
      final s = section[LearnItem.groupOf(k)];
      if (s != null) learnDone[s] = (learnDone[s] ?? 0) + 1;
    }
    if (mounted) {
      setState(() {
        _learnDone = learnDone;
        _learnTotal = learnTotal;
        _done = done;
        _total = total;
      });
    }
  }

  Future<void> _play(GameMode mode) async {
    final Widget screen = switch (mode) {
      GameMode.syllables => const ReadGameScreen(wholeWord: false),
      GameMode.wholeWord => const ReadGameScreen(wholeWord: true),
      GameMode.listenChoose => const ChooseGameScreen(),
    };
    await Navigator.push(context, MaterialPageRoute(builder: (_) => screen));
    _load();
  }

  @override
  Widget build(BuildContext context) {
    final app = context.watch<AppState>();
    final user = app.user;
    if (user == null) return const SizedBox.shrink();
    final theme = app.theme;
    final accent = Color(theme.accent);

    Widget baseCard({
      required String emoji,
      required String title,
      required String subtitle,
      required int done,
      required int total,
      required String unit,
      required VoidCallback onTap,
    }) {
      return SizedBox(
        width: 300,
        child: Material(
          color: Colors.white.withValues(alpha: 0.92),
          elevation: 4,
          borderRadius: BorderRadius.circular(28),
          child: InkWell(
            borderRadius: BorderRadius.circular(28),
            onTap: onTap,
            child: Padding(
              padding: const EdgeInsets.all(20),
              child: Column(
                children: [
                  Text(emoji, style: const TextStyle(fontSize: 56)),
                  Text(
                    title,
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontSize: 24,
                      fontWeight: FontWeight.w900,
                      color: accent,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(subtitle, textAlign: TextAlign.center),
                  const SizedBox(height: 12),
                  ClipRRect(
                    borderRadius: BorderRadius.circular(8),
                    child: LinearProgressIndicator(
                      minHeight: 10,
                      value: total == 0
                          ? 0
                          : (done / total).clamp(0, 1).toDouble(),
                      color: accent,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text('$done de $total $unit'),
                ],
              ),
            ),
          ),
        ),
      );
    }

    Widget card(GameMode mode, String emoji, String title, String subtitle) =>
        baseCard(
          emoji: emoji,
          title: title,
          subtitle: subtitle,
          done: _done[mode] ?? 0,
          total: _total,
          unit: 'palabras',
          onTap: () => _play(mode),
        );

    Widget learnCard(LearnSection s, String emoji, String title, String sub) =>
        baseCard(
          emoji: emoji,
          title: title,
          subtitle: sub,
          done: _learnDone[s] ?? 0,
          total: _learnTotal[s] ?? 0,
          unit: 'logrados',
          onTap: () async {
            await Navigator.push(
              context,
              MaterialPageRoute(builder: (_) => LearnMapScreen(section: s)),
            );
            _load();
          },
        );

    return Scaffold(
      body: ThemedBackground(
        theme: theme,
        child: SafeArea(
          child: Column(
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(8, 8, 8, 0),
                child: Row(
                  children: [
                    IconButton(
                      tooltip: 'Cambiar de perfil',
                      icon: const Icon(Icons.arrow_back),
                      onPressed: () => Navigator.pop(context),
                    ),
                    const Spacer(),
                    IconButton(
                      tooltip: 'Configuración',
                      icon: const Icon(Icons.settings),
                      onPressed: () async {
                        await Navigator.push(
                          context,
                          MaterialPageRoute(
                            builder: (_) => UserEditorScreen(user: user),
                          ),
                        );
                        _load();
                      },
                    ),
                  ],
                ),
              ),
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Avatar(
                    photo: user.photo,
                    name: user.name,
                    size: 84,
                    color: accent,
                  ),
                  const SizedBox(width: 12),
                  Flexible(
                    child: Text(
                      '¡Hola, ${user.name}!',
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 32,
                        fontWeight: FontWeight.w900,
                      ),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Mascot(emoji: theme.emoji, size: 60),
                ],
              ),
              const SizedBox(height: 8),
              Expanded(
                child: SingleChildScrollView(
                  padding: const EdgeInsets.all(16),
                  child: Wrap(
                    alignment: WrapAlignment.center,
                    spacing: 16,
                    runSpacing: 16,
                    children: [
                      learnCard(
                        LearnSection.vowels,
                        '🅰️',
                        'Las vocales',
                        'a, e, i, o, u',
                      ),
                      learnCard(
                        LearnSection.letters,
                        '🔤',
                        'Las letras',
                        'Todo el abecedario',
                      ),
                      learnCard(
                        LearnSection.syllables,
                        '🧩',
                        'Las sílabas',
                        'De las fáciles a las difíciles, con palabras',
                      ),
                      card(
                        GameMode.syllables,
                        '🗣️',
                        'Sílaba a sílaba',
                        'Lee cada sílaba y luego la palabra',
                      ),
                      card(
                        GameMode.wholeWord,
                        '📖',
                        'Palabra completa',
                        'Lee la palabra entera de una vez',
                      ),
                      card(
                        GameMode.listenChoose,
                        '👂',
                        'Escucha y elige',
                        'Escucha y toca la palabra correcta',
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
