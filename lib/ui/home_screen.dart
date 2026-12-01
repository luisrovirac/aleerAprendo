import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../models/models.dart';
import '../state/app_state.dart';
import '../theme/app_colors.dart';
import '../theme/app_theme.dart';
import 'app_card.dart';
import 'choose_game_screen.dart';
import 'page_header.dart';
import 'read_game_screen.dart';
import 'widgets.dart';

/// Abre un juego de palabras a pantalla completa. Con avance automático,
/// encadena las modalidades en orden hasta la última.
Future<void> playWords(BuildContext context, GameMode mode) async {
  final app = context.read<AppState>();
  final navigator = Navigator.of(context, rootNavigator: true);
  for (final m in GameMode.values.skip(mode.index)) {
    final next = await navigator.push<bool>(
      MaterialPageRoute(
        builder: (_) => switch (m) {
          GameMode.syllables => const ReadGameScreen(wholeWord: false),
          GameMode.wholeWord => const ReadGameScreen(wholeWord: true),
          GameMode.listenChoose => const ChooseGameScreen(),
        },
      ),
    );
    if (next != true || app.user?.autoAdvance != true) return;
  }
}

/// Inicio del niño: su progreso y todas las actividades.
class HomeScreen extends StatefulWidget {
  const HomeScreen({
    super.key,
    required this.onSection,
    required this.onSettings,
  });

  final ValueChanged<LearnSection> onSection;
  final VoidCallback onSettings;

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  Map<GameMode, int> _done = {};
  int _total = 0;
  Map<LearnSection, int> _learnDone = {};
  Map<LearnSection, int> _learnTotal = {};
  bool _failed = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final app = context.read<AppState>();
    final user = app.user;
    if (user == null) return;
    try {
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
      if (!mounted) return;
      setState(() {
        _learnDone = learnDone;
        _learnTotal = learnTotal;
        _done = done;
        _total = total;
        _failed = false;
      });
    } catch (e) {
      debugPrint('No se pudo cargar el progreso: $e');
      if (mounted) setState(() => _failed = true);
    }
  }

  Future<void> _play(GameMode mode) async {
    await playWords(context, mode);
    if (mounted) _load();
  }

  Widget _hero(AppUser user, ThemeDef theme) {
    final done =
        _learnDone.values.fold(0, (a, b) => a + b) +
        _done.values.fold(0, (a, b) => a + b);
    return ClipRRect(
      borderRadius: BorderRadius.circular(AppRadius.card),
      child: SizedBox(
        height: 132,
        child: ThemedBackground(
          theme: theme,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 24),
            child: Row(
              children: [
                Avatar(
                  photo: user.photo,
                  name: user.name,
                  size: 76,
                  color: Color(theme.accent),
                ),
                const SizedBox(width: 16),
                Expanded(
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        '¡Vamos a leer!',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 24,
                          fontWeight: FontWeight.w700,
                          color: Color(theme.accent),
                        ),
                      ),
                      Text(
                        done == 1 ? '⭐ 1 logro' : '⭐ $done logros',
                        style: const TextStyle(fontSize: 16),
                      ),
                    ],
                  ),
                ),
                Mascot(emoji: theme.emoji, size: 48),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _card(
    String emoji,
    String title,
    String subtitle,
    int done,
    int total,
    String unit,
    VoidCallback onTap,
  ) {
    final c = context.colors;
    final text = Theme.of(context).textTheme;
    return AppCard(
      onTap: onTap,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 52,
                height: 52,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: c.primarySoft,
                  borderRadius: BorderRadius.circular(AppRadius.control),
                ),
                child: Text(emoji, style: const TextStyle(fontSize: 28)),
              ),
              const Spacer(),
              Icon(Icons.arrow_forward, size: 16, color: c.textMuted),
            ],
          ),
          const Spacer(),
          Text(title, style: text.titleLarge),
          Text(
            subtitle,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: text.bodySmall,
          ),
          const SizedBox(height: 12),
          LinearProgressIndicator(
            minHeight: 6,
            borderRadius: BorderRadius.circular(AppRadius.pill),
            value: total == 0 ? 0 : (done / total).clamp(0, 1).toDouble(),
          ),
          const SizedBox(height: 6),
          Text('$done de $total $unit', style: text.bodySmall),
        ],
      ),
    );
  }

  Widget _word(GameMode m, String emoji, String title, String subtitle) =>
      _card(
        emoji,
        title,
        subtitle,
        _done[m] ?? 0,
        _total,
        'palabras',
        () => _play(m),
      );

  Widget _learn(LearnSection s, String emoji, String title, String subtitle) =>
      _card(
        emoji,
        title,
        subtitle,
        _learnDone[s] ?? 0,
        _learnTotal[s] ?? 0,
        'logrados',
        () => widget.onSection(s),
      );

  /// Tres tarjetas por fila en escritorio; una en móvil.
  Widget _grid(String title, List<Widget> cards) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Padding(
        padding: const EdgeInsets.only(top: 28, bottom: 12),
        child: Text(title, style: Theme.of(context).textTheme.titleMedium),
      ),
      LayoutBuilder(
        builder: (context, box) {
          const gap = 16.0;
          final cols = box.maxWidth >= 640 ? 3 : 1;
          final w = (box.maxWidth - gap * (cols - 1)) / cols;
          return Wrap(
            spacing: gap,
            runSpacing: gap,
            children: [
              for (final c in cards) SizedBox(width: w, height: 212, child: c),
            ],
          );
        },
      ),
    ],
  );

  @override
  Widget build(BuildContext context) {
    final app = context.watch<AppState>();
    final user = app.user;
    if (user == null) return const SizedBox.shrink();
    return Scaffold(
      body: ListView(
        padding: pagePadding(context),
        children: [
          PageHeader(
            title: 'Hola, ${user.name}',
            subtitle: 'Elige una actividad para seguir aprendiendo.',
            crumbs: const ['Aprende', 'Inicio'],
            actions: [
              OutlinedButton.icon(
                onPressed: widget.onSettings,
                icon: const Icon(Icons.settings_outlined, size: 18),
                label: const Text('Configuración'),
              ),
            ],
          ),
          const SizedBox(height: 28),
          _hero(user, app.theme),
          if (_failed)
            Padding(
              padding: const EdgeInsets.only(top: 16),
              child: OutlinedButton.icon(
                onPressed: _load,
                icon: const Icon(Icons.refresh, size: 18),
                label: const Text('No se pudo cargar el progreso. Reintentar'),
              ),
            ),
          _grid('Aprende', [
            _learn(LearnSection.vowels, '🅰️', 'Las vocales', 'a, e, i, o, u'),
            _learn(
              LearnSection.letters,
              '🔤',
              'Las letras',
              'Todo el abecedario',
            ),
            _learn(
              LearnSection.syllables,
              '🧩',
              'Las sílabas',
              'De las fáciles a las difíciles, con palabras',
            ),
          ]),
          _grid('Lee palabras', [
            _word(
              GameMode.syllables,
              '🗣️',
              'Sílaba a sílaba',
              'Lee cada sílaba y luego la palabra',
            ),
            _word(
              GameMode.wholeWord,
              '📖',
              'Palabra completa',
              'Lee la palabra entera de una vez',
            ),
            _word(
              GameMode.listenChoose,
              '👂',
              'Escucha y elige',
              'Escucha y toca la palabra correcta',
            ),
          ]),
        ],
      ),
    );
  }
}
