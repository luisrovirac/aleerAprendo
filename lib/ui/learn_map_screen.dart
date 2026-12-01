import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../core/syllables.dart';
import '../models/models.dart';
import '../state/app_state.dart';
import '../theme/app_colors.dart';
import 'app_card.dart';
import 'learn_game_screen.dart';
import 'page_header.dart';

/// Lecciones de una sección, de la más simple a la más compleja. Cada una se
/// abre al completar la anterior.
class LearnMapScreen extends StatefulWidget {
  final LearnSection section;
  const LearnMapScreen({super.key, required this.section});

  @override
  State<LearnMapScreen> createState() => _LearnMapScreenState();
}

class _LearnMapScreenState extends State<LearnMapScreen> {
  List<LearnGroup>? _groups;
  Map<String, int> _done = {};
  Object? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final app = context.read<AppState>();
    try {
      final all = _groups ?? await app.db.learnGroups();
      final done = <String, int>{};
      for (final k in await app.db.learnCompleted(app.user!.id!)) {
        final g = LearnItem.groupOf(k);
        done[g] = (done[g] ?? 0) + 1;
      }
      if (!mounted) return;
      setState(() {
        _groups = all.where((g) => g.section == widget.section).toList();
        _done = done;
        _error = null;
      });
    } catch (e) {
      if (mounted) setState(() => _error = e);
    }
  }

  bool _complete(LearnGroup g) => (_done[g.key] ?? 0) >= g.itemCount;

  Future<void> _open(int i) async {
    final groups = _groups!;
    final next = await Navigator.of(context, rootNavigator: true).push<bool>(
      MaterialPageRoute(
        builder: (_) =>
            LearnGameScreen(group: groups[i], hasNext: i + 1 < groups.length),
      ),
    );
    if (!mounted) return;
    await _load();
    if (!mounted || next != true || i + 1 >= groups.length) return;
    // Con "Siguiente lección" se sigue solo si esta quedó completa.
    if (_complete(groups[i])) return _open(i + 1);
  }

  @override
  Widget build(BuildContext context) {
    final app = context.watch<AppState>();
    final user = app.user;
    if (user == null) return const SizedBox.shrink();
    final c = context.colors;
    final groups = _groups;
    // Primera lección sin completar: es la última abierta.
    final current = groups?.indexWhere((g) => !_complete(g)) ?? 0;

    Widget tile(int i) {
      final g = groups![i];
      final done = _complete(g);
      final locked = current >= 0 && i > current && !done;
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (i == 0 || groups[i - 1].level != g.level)
            Padding(
              padding: const EdgeInsets.fromLTRB(4, 16, 4, 8),
              child: Text(
                g.level,
                style: Theme.of(context).textTheme.titleMedium,
              ),
            ),
          Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: Opacity(
              opacity: locked ? 0.55 : 1,
              child: AppCard(
                onTap: locked ? null : () => _open(i),
                child: Row(
                  children: [
                    TintedIcon(
                      done
                          ? Icons.star_rounded
                          : locked
                          ? Icons.lock_outline
                          : Icons.play_arrow_rounded,
                      color: done
                          ? c.warning
                          : locked
                          ? c.textMuted
                          : null,
                    ),
                    const SizedBox(width: 16),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            applyCase(g.title, user.letterCase),
                            style: const TextStyle(
                              fontSize: 22,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                          const SizedBox(height: 8),
                          LinearProgressIndicator(
                            value: (_done[g.key] ?? 0) / g.itemCount,
                            minHeight: 6,
                            borderRadius: BorderRadius.circular(4),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
      );
    }

    final title = switch (widget.section) {
      LearnSection.vowels => 'Las vocales',
      LearnSection.letters => 'Las letras',
      LearnSection.syllables => 'Las sílabas',
    };
    return Scaffold(
      body: ListView.builder(
        padding: pagePadding(context),
        itemCount: 1 + (_error != null ? 1 : groups?.length ?? 1),
        itemBuilder: (_, i) {
          if (i == 0) {
            return Padding(
              padding: const EdgeInsets.only(bottom: 16),
              child: PageHeader(
                title: title,
                subtitle: 'Completa una lección para abrir la siguiente.',
                crumbs: ['Aprende', title],
              ),
            );
          }
          if (_error != null) {
            return Center(
              child: FilledButton.icon(
                onPressed: _load,
                icon: const Icon(Icons.refresh),
                label: const Text('No se pudo cargar. Reintentar'),
              ),
            );
          }
          if (groups == null) {
            return const Center(child: CircularProgressIndicator());
          }
          return tile(i - 1);
        },
      ),
    );
  }
}
