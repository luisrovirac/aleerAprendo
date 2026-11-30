import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../data/repository.dart';
import '../state/app_state.dart';

String _modeName(DataMode m) => m == DataMode.online
    ? 'el servidor (PostgreSQL)'
    : 'este dispositivo (SQLite)';

/// Botones para elegir el modo (en línea / sin conexión) y sincronizar.
class DataModeBar extends StatefulWidget {
  /// Se llama cuando pueden haber cambiado los datos.
  final VoidCallback onChanged;
  const DataModeBar({super.key, required this.onChanged});

  @override
  State<DataModeBar> createState() => _DataModeBarState();
}

class _DataModeBarState extends State<DataModeBar> {
  bool _busy = false;

  Future<void> _run(Future<String> Function() action) async {
    if (_busy) return;
    setState(() => _busy = true);
    final messenger = ScaffoldMessenger.of(context);
    String msg;
    try {
      msg = await action();
      widget.onChanged();
    } on DataException catch (e) {
      msg = '$e';
    } catch (e) {
      debugPrint('Modo/sincronización: $e');
      msg = 'No se pudo conectar con el servidor. No se cambió nada.';
    } finally {
      if (mounted) setState(() => _busy = false);
    }
    messenger
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(msg)));
  }

  Future<void> _sync() async {
    final app = context.read<AppState>();
    final req = await showDialog<_SyncRequest>(
      context: context,
      builder: (_) => _SyncDialog(mode: app.mode),
    );
    if (req == null) return;
    await _run(() async {
      final r = await app.sync(
        from: req.from,
        content: req.content,
        adminUser: req.user,
        adminPassword: req.password,
      );
      final to = req.from == DataMode.online
          ? DataMode.offline
          : DataMode.online;
      return 'Guardado en ${_modeName(to)}: ${r.users} perfiles, '
          '${r.progress} avances y ${r.content} contenidos actualizados.';
    });
  }

  @override
  Widget build(BuildContext context) {
    final app = context.watch<AppState>();
    return Wrap(
      alignment: WrapAlignment.center,
      crossAxisAlignment: WrapCrossAlignment.center,
      spacing: 8,
      runSpacing: 4,
      children: [
        SegmentedButton<DataMode>(
          showSelectedIcon: false,
          segments: const [
            ButtonSegment(
              value: DataMode.online,
              icon: Icon(Icons.cloud_done),
              label: Text('En línea'),
            ),
            ButtonSegment(
              value: DataMode.offline,
              icon: Icon(Icons.phone_android),
              label: Text('Sin conexión'),
            ),
          ],
          selected: {app.mode},
          onSelectionChanged: _busy
              ? null
              : (s) => _run(() async {
                  await app.setMode(s.first);
                  return 'Ahora usas ${_modeName(s.first)}.';
                }),
        ),
        FilledButton.tonalIcon(
          onPressed: _busy ? null : _sync,
          icon: _busy
              ? const SizedBox.square(
                  dimension: 18,
                  child: CircularProgressIndicator(strokeWidth: 2),
                )
              : const Icon(Icons.sync),
          label: const Text('Sincronizar'),
        ),
      ],
    );
  }
}

typedef _SyncRequest = ({
  DataMode from,
  bool content,
  String user,
  String password,
});

class _SyncDialog extends StatefulWidget {
  final DataMode mode;
  const _SyncDialog({required this.mode});

  @override
  State<_SyncDialog> createState() => _SyncDialogState();
}

class _SyncDialogState extends State<_SyncDialog> {
  late DataMode _from = widget.mode;
  late bool _content = _from == DataMode.online;
  final _user = TextEditingController(text: 'admin');
  final _pass = TextEditingController();

  @override
  void dispose() {
    _user.dispose();
    _pass.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final upload = _from == DataMode.offline;
    return AlertDialog(
      title: const Text('Sincronizar'),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            RadioGroup<DataMode>(
              groupValue: _from,
              onChanged: (v) => setState(() {
                _from = v!;
                _content = _from == DataMode.online;
              }),
              child: Column(
                children: [
                  for (final m in [
                    widget.mode,
                    ...DataMode.values.where((m) => m != widget.mode),
                  ])
                    RadioListTile<DataMode>(
                      value: m,
                      title: Text(
                        m == DataMode.online
                            ? 'PostgreSQL → SQLite'
                            : 'SQLite → PostgreSQL',
                      ),
                      subtitle: Text(
                        m == DataMode.online
                            ? 'Guardar en este dispositivo lo del servidor'
                            : 'Guardar en el servidor lo de este dispositivo',
                      ),
                    ),
                ],
              ),
            ),
            CheckboxListTile(
              value: _content,
              onChanged: (v) => setState(() => _content = v!),
              title: const Text('Incluir temas, palabras y lecciones'),
              subtitle: upload
                  ? const Text('Pide la contraseña de administrador')
                  : null,
            ),
            if (upload && _content) ...[
              TextField(
                controller: _user,
                decoration: const InputDecoration(labelText: 'Administrador'),
              ),
              TextField(
                controller: _pass,
                obscureText: true,
                decoration: const InputDecoration(labelText: 'Contraseña'),
              ),
            ],
            const SizedBox(height: 12),
            const Text(
              'No se borra nada. El progreso se combina; si un perfil está en '
              'los dos sitios con distinta configuración, queda la del origen.',
              style: TextStyle(fontSize: 13),
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Cancelar'),
        ),
        FilledButton(
          onPressed: () => Navigator.pop<_SyncRequest>(context, (
            from: _from,
            content: _content,
            user: _user.text,
            password: _pass.text,
          )),
          child: const Text('Sincronizar'),
        ),
      ],
    );
  }
}
