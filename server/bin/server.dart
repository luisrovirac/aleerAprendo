import 'dart:io';

import 'package:a_leer_aprendo_server/api.dart';
import 'package:a_leer_aprendo_server/store.dart';
import 'package:shelf/shelf.dart';
import 'package:shelf/shelf_io.dart' as io;

/// Lee variables de un archivo `.env` (si existe) sin pisar las del sistema.
Map<String, String> loadEnv([String path = '.env']) {
  final env = <String, String>{};
  final f = File(path);
  if (f.existsSync()) {
    for (final line in f.readAsLinesSync()) {
      final l = line.trim();
      if (l.isEmpty || l.startsWith('#') || !l.contains('=')) continue;
      final i = l.indexOf('=');
      var v = l.substring(i + 1).trim();
      if (v.length >= 2 &&
          (v.startsWith('"') && v.endsWith('"') ||
              v.startsWith("'") && v.endsWith("'"))) {
        v = v.substring(1, v.length - 1);
      }
      env[l.substring(0, i).trim()] = v;
    }
  }
  return {...env, ...Platform.environment};
}

Middleware _errors() =>
    (inner) => (req) async {
      try {
        return await inner(req);
      } on FormatException catch (e) {
        return Response.badRequest(body: '{"error":"${e.message}"}');
      } on TypeError catch (_) {
        return Response.badRequest(body: '{"error":"Datos inválidos"}');
      } catch (e, st) {
        stderr.writeln('ERROR ${req.method} ${req.url}: $e\n$st');
        return Response.internalServerError(body: '{"error":"Error interno"}');
      }
    };

Future<void> main() async {
  final env = loadEnv();
  final url = env['DATABASE_URL'];
  if (url == null || url.isEmpty) {
    stderr.writeln('Falta DATABASE_URL (ver server/.env.example)');
    exit(1);
  }
  var secret = env['ADMIN_TOKEN_SECRET'] ?? '';
  if (secret.isEmpty) {
    secret = AdminTokens.randomSecret();
    stderr.writeln(
      'Aviso: ADMIN_TOKEN_SECRET vacío; las sesiones de admin se cierran al reiniciar.',
    );
  }

  final Store store;
  try {
    final pass = env['ADMIN_PASSWORD'] ?? '';
    store = pass.isEmpty
        ? await Store.open(url)
        : await Store.open(url, adminPassword: pass);
  } catch (e) {
    stderr.writeln('No se pudo conectar a PostgreSQL ($e).');
    stderr.writeln(
      'Revisa que esté encendido y el DATABASE_URL de server/.env.',
    );
    exit(1);
  }
  final handler = const Pipeline()
      .addMiddleware(logRequests())
      .addMiddleware(
        // El navegador compara el origen exacto: sin barra final.
        cors((env['CORS_ORIGIN'] ?? '*').replaceFirst(RegExp(r'/+$'), '')),
      )
      .addMiddleware(_errors())
      .addHandler(buildApi(store, AdminTokens(secret)));

  final port = int.parse(env['PORT'] ?? '8085');
  final server = await io.serve(
    handler,
    env['HOST'] ?? InternetAddress.anyIPv4,
    port,
  );
  stdout.writeln(
    'API "A leer aprendo" en http://${server.address.host}:${server.port}',
  );

  ProcessSignal.sigint.watch().listen((_) async {
    await server.close();
    await store.close();
    exit(0);
  });
}
