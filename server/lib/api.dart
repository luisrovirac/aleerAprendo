import 'dart:convert';
import 'dart:math';

import 'package:crypto/crypto.dart';
import 'package:shelf/shelf.dart';
import 'package:shelf_router/shelf_router.dart';

import 'store.dart';

const _blobKeys = {'photo', 'image'};

/// Convierte bytes a base64 para JSON.
Object? _toJson(Object? v) => switch (v) {
  List<Map<String, Object?>> l => [for (final m in l) _toJson(m)],
  Map<String, Object?> m => {
    for (final e in m.entries)
      e.key: _blobKeys.contains(e.key) && e.value != null
          ? base64Encode(e.value as List<int>)
          : (e.value is DateTime
                ? (e.value as DateTime).toIso8601String()
                : e.value),
  },
  _ => v,
};

/// Convierte base64 a bytes al recibir JSON.
Map<String, Object?> _fromJson(Map<String, Object?> m) => {
  for (final e in m.entries)
    e.key: _blobKeys.contains(e.key) && e.value is String
        ? base64Decode(e.value as String)
        : e.value,
};

Response _json(Object? body, [int status = 200]) => Response(
  status,
  body: jsonEncode(_toJson(body)),
  headers: {'content-type': 'application/json; charset=utf-8'},
);

Future<Map<String, Object?>> _body(Request r) async =>
    _fromJson((jsonDecode(await r.readAsString()) as Map).cast());

int _id(String s) => int.parse(s);

/// Tokens de administrador firmados con HMAC: `usuario.expira.firma`.
class AdminTokens {
  final List<int> _key;
  AdminTokens(String secret) : _key = utf8.encode(secret);

  static String randomSecret() {
    final r = Random.secure();
    return base64UrlEncode(List.generate(32, (_) => r.nextInt(256)));
  }

  String _sign(String payload) =>
      Hmac(sha256, _key).convert(utf8.encode(payload)).toString();

  String issue(String username, {Duration ttl = const Duration(hours: 12)}) {
    final exp = DateTime.now().add(ttl).millisecondsSinceEpoch;
    final payload = '${base64UrlEncode(utf8.encode(username))}.$exp';
    return '$payload.${_sign(payload)}';
  }

  /// Devuelve el usuario si el token es válido y no ha caducado.
  String? verify(String? token) {
    if (token == null) return null;
    final parts = token.split('.');
    if (parts.length != 3) return null;
    final payload = '${parts[0]}.${parts[1]}';
    if (_sign(payload) != parts[2]) return null;
    final exp = int.tryParse(parts[1]);
    if (exp == null || exp < DateTime.now().millisecondsSinceEpoch) return null;
    return utf8.decode(base64Url.decode(parts[0]));
  }
}

Middleware cors(String allowOrigin) =>
    (inner) => (req) async {
      final headers = {
        'access-control-allow-origin': allowOrigin,
        'access-control-allow-methods': 'GET, POST, PUT, DELETE, OPTIONS',
        'access-control-allow-headers': 'content-type, authorization',
      };
      if (req.method == 'OPTIONS') return Response.ok(null, headers: headers);
      final res = await inner(req);
      return res.change(headers: headers);
    };

Handler buildApi(Store store, AdminTokens tokens) {
  final r = Router();

  String? admin(Request req) {
    final h = req.headers['authorization'];
    return tokens.verify(
      h != null && h.startsWith('Bearer ') ? h.substring(7) : null,
    );
  }

  /// Envuelve un handler que exige sesión de administrador.
  Function adminOnly(Function handler) => (Request req, [String? a]) async {
    if (admin(req) == null) return _json({'error': 'No autorizado'}, 401);
    return a == null ? handler(req) : handler(req, a);
  };

  r.get('/health', (Request _) => _json({'ok': true}));

  // ---------- Admin ----------
  r.post('/admin/login', (Request req) async {
    final b = await _body(req);
    final user = '${b['username'] ?? ''}'.trim().toLowerCase();
    if (!await store.checkAdmin(user, '${b['password'] ?? ''}')) {
      return _json({'error': 'Usuario o contraseña incorrectos'}, 401);
    }
    return _json({'token': tokens.issue(user)});
  });
  r.put('/admin/password', (Request req) async {
    final user = admin(req);
    if (user == null) return _json({'error': 'No autorizado'}, 401);
    final pass = '${(await _body(req))['password'] ?? ''}';
    if (pass.length < 4) return _json({'error': 'Contraseña muy corta'}, 400);
    await store.changeAdminPassword(user, pass);
    return _json({'ok': true});
  });

  // ---------- Temas ----------
  r.get('/themes', (Request _) async => _json(await store.themes()));
  r.post(
    '/themes',
    adminOnly(
      (Request req) async =>
          _json({'id': await store.createTheme(await _body(req))}),
    ),
  );
  r.put(
    '/themes/<id>',
    adminOnly((Request req, String id) async {
      await store.updateTheme(_id(id), await _body(req));
      return _json({'ok': true});
    }),
  );
  r.delete(
    '/themes/<id>',
    adminOnly(
      (Request req, String id) async =>
          _json({'ok': await store.deleteTheme(_id(id))}),
    ),
  );

  // ---------- Usuarios (los niños crean y editan su perfil sin admin) ----------
  r.get('/users', (Request _) async => _json(await store.users()));
  r.post(
    '/users',
    (Request req) async =>
        _json({'id': await store.createUser(await _body(req))}),
  );
  r.put('/users/<id>', (Request req, String id) async {
    await store.updateUser(_id(id), await _body(req));
    return _json({'ok': true});
  });
  r.delete(
    '/users/<id>',
    adminOnly((Request req, String id) async {
      await store.deleteUser(_id(id));
      return _json({'ok': true});
    }),
  );

  // ---------- Palabras ----------
  r.get(
    '/words',
    (Request req) async => _json(
      await store.words(onlyActive: req.url.queryParameters['active'] == '1'),
    ),
  );
  r.post(
    '/words',
    adminOnly(
      (Request req) async =>
          _json({'id': await store.createWord(await _body(req))}),
    ),
  );
  r.put(
    '/words/order',
    adminOnly((Request req) async {
      final ids = ((await _body(req))['ids'] as List).cast<int>();
      await store.reorderWords(ids);
      return _json({'ok': true});
    }),
  );
  r.put(
    '/words/<id>',
    adminOnly((Request req, String id) async {
      await store.updateWord(_id(id), await _body(req));
      return _json({'ok': true});
    }),
  );
  r.delete(
    '/words/<id>',
    adminOnly((Request req, String id) async {
      await store.deleteWord(_id(id));
      return _json({'ok': true});
    }),
  );

  // ---------- Progreso ----------
  r.get(
    '/users/<id>/progress',
    (Request req, String id) async => _json(
      await store.completedWordIds(
        _id(id),
        int.parse(req.url.queryParameters['mode'] ?? '0'),
      ),
    ),
  );
  r.get(
    '/users/<id>/progress/counts',
    (Request req, String id) async =>
        _json(await store.progressCounts(_id(id))),
  );
  r.post('/users/<id>/progress', (Request req, String id) async {
    final b = await _body(req);
    await store.recordResult(
      _id(id),
      b['word_id'] as int,
      b['mode'] as int,
      (b['errors'] as int?) ?? 0,
    );
    return _json({'ok': true});
  });
  r.delete(
    '/users/<id>/progress',
    adminOnly((Request req, String id) async {
      final m = req.url.queryParameters['mode'];
      await store.resetProgress(_id(id), mode: m == null ? null : int.parse(m));
      return _json({'ok': true});
    }),
  );

  // ---------- Vocales, letras y sílabas ----------
  r.get('/learn/groups', (Request _) async => _json(await store.learnGroups()));
  r.get(
    '/learn/items',
    (Request req) async =>
        _json(await store.learnItems(req.url.queryParameters['group'] ?? '')),
  );
  r.get(
    '/users/<id>/learn',
    (Request req, String id) async =>
        _json(await store.learnCompleted(_id(id))),
  );
  r.post('/users/<id>/learn', (Request req, String id) async {
    final b = await _body(req);
    await store.recordLearn(
      _id(id),
      b['item_key'] as String,
      (b['errors'] as int?) ?? 0,
    );
    return _json({'ok': true});
  });

  // ---------- Sincronización ----------
  // Va sin _json/_body: la copia ya lleva las imágenes en base64.
  r.get(
    '/sync',
    (Request _) async => Response.ok(
      jsonEncode(await store.exportSync()),
      headers: {'content-type': 'application/json; charset=utf-8'},
    ),
  );
  r.post('/sync', (Request req) async {
    final content = req.url.queryParameters['content'] == '1';
    // Como en el resto de la API, temas y palabras solo los cambia un admin.
    if (content && admin(req) == null) {
      return _json({'error': 'No autorizado'}, 401);
    }
    final data = (jsonDecode(await req.readAsString()) as Map)
        .cast<String, Object?>();
    return _json((await store.importSync(data, content: content)).toJson());
  });

  // Nombre de perfil vacío o repetido → 409 con el mensaje para mostrar.
  return (Request req) async {
    try {
      return await r.call(req);
    } on UserNameException catch (e) {
      return _json({'error': e.message}, 409);
    }
  };
}
