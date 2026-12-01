import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../state/app_state.dart';
import '../app_card.dart';

class AdminLoginScreen extends StatefulWidget {
  /// Al entrar, con el nombre del administrador. Sin él, vuelve a la pantalla
  /// anterior con `true`.
  final ValueChanged<String>? onSuccess;
  const AdminLoginScreen({super.key, this.onSuccess});

  @override
  State<AdminLoginScreen> createState() => _AdminLoginScreenState();
}

class _AdminLoginScreenState extends State<AdminLoginScreen> {
  final _user = TextEditingController(text: 'admin');
  final _pass = TextEditingController();
  String? _error;

  @override
  void dispose() {
    _user.dispose();
    _pass.dispose();
    super.dispose();
  }

  Future<void> _login() async {
    final app = context.read<AppState>();
    final bool ok;
    try {
      ok = await app.loginAdmin(_user.text, _pass.text);
    } catch (e) {
      debugPrint('Login de administración: $e');
      if (mounted) {
        setState(() => _error = 'No se pudo conectar con el servidor');
      }
      return;
    }
    if (!mounted) {
      // Se fue a otra sección mientras respondía: no dejar la sesión abierta.
      if (ok) app.logoutAdmin();
      return;
    }
    if (!ok) {
      setState(() => _error = 'Usuario o contraseña incorrectos');
      return;
    }
    final onSuccess = widget.onSuccess;
    onSuccess == null
        ? Navigator.pop(context, true)
        : onSuccess(_user.text.trim());
  }

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return Scaffold(
      appBar: widget.onSuccess == null
          ? AppBar(title: const Text('Administración'))
          : null,
      body: Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(24),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 400),
            child: AppCard(
              padding: const EdgeInsets.all(28),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const Align(
                    alignment: Alignment.centerLeft,
                    child: TintedIcon(Icons.admin_panel_settings_outlined),
                  ),
                  const SizedBox(height: 16),
                  Text('Administración', style: text.headlineSmall),
                  const SizedBox(height: 4),
                  Text(
                    'Gestiona palabras, usuarios y temas.',
                    style: text.bodySmall,
                  ),
                  const SizedBox(height: 24),
                  TextField(
                    controller: _user,
                    decoration: const InputDecoration(labelText: 'Usuario'),
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    controller: _pass,
                    obscureText: true,
                    onSubmitted: (_) => _login(),
                    decoration: InputDecoration(
                      labelText: 'Contraseña',
                      errorText: _error,
                    ),
                  ),
                  const SizedBox(height: 20),
                  FilledButton(onPressed: _login, child: const Text('Entrar')),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
