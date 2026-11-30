import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../core/syllables.dart';
import '../models/models.dart';
import '../state/app_state.dart';
import 'learn_game_screen.dart';
import 'widgets.dart';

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
    final next = await Navigator.push<bool>(
      context,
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
    final accent = Color(app.theme.accent);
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
                style: const TextStyle(
                  fontSize: 20,
                  fontWeight: FontWeight.w900,
                ),
              ),
            ),
          Card(
            color: Colors.white.withValues(alpha: locked ? 0.6 : 0.95),
            child: ListTile(
              enabled: !locked,
              onTap: () => _open(i),
              leading: Text(
                done ? '⭐' : (locked ? '🔒' : '▶️'),
                style: const TextStyle(fontSize: 28),
              ),
              title: Text(
                applyCase(g.title, user.letterCase),
                style: TextStyle(
                  fontSize: 24,
                  fontWeight: FontWeight.w900,
                  color: locked ? null : accent,
                ),
              ),
              subtitle: LinearProgressIndicator(
                value: (_done[g.key] ?? 0) / g.itemCount,
                color: accent,
                minHeight: 6,
                borderRadius: BorderRadius.circular(4),
              ),
            ),
          ),
        ],
      );
    }

    return Scaffold(
      body: ThemedBackground(
        theme: app.theme,
        child: SafeArea(
          child: Column(
            children: [
              Row(
                children: [
                  IconButton(
                    tooltip: 'Volver',
                    icon: const Icon(Icons.arrow_back),
                    onPressed: () => Navigator.pop(context),
                  ),
                  Text(
                    switch (widget.section) {
                      LearnSection.vowels => 'Las vocales',
                      LearnSection.letters => 'El abecedario',
                      LearnSection.syllables => 'Las sílabas',
                    },
                    style: const TextStyle(
                      fontSize: 28,
                      fontWeight: FontWeight.w900,
                    ),
                  ),
                ],
              ),
              Expanded(
                child: _error != null
                    ? Center(
                        child: FilledButton.icon(
                          onPressed: _load,
                          icon: const Icon(Icons.refresh),
                          label: const Text('No se pudo cargar. Reintentar'),
                        ),
                      )
                    : groups == null
                    ? const Center(child: CircularProgressIndicator())
                    : Center(
                        child: ConstrainedBox(
                          constraints: const BoxConstraints(maxWidth: 640),
                          child: ListView.builder(
                            padding: const EdgeInsets.all(12),
                            itemCount: groups.length,
                            itemBuilder: (_, i) => tile(i),
                          ),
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
