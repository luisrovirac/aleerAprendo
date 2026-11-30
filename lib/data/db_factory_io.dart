import 'dart:io';

import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:sqflite/sqflite.dart' as mobile;
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

bool get _desktop => Platform.isWindows || Platform.isLinux;

DatabaseFactory platformDatabaseFactory() {
  if (_desktop) {
    sqfliteFfiInit();
    return databaseFactoryFfi;
  }
  return mobile.databaseFactory;
}

/// Ruta del archivo SQLite, en la carpeta de datos de la app (perdura al
/// cerrar y al actualizar).
Future<String> platformDatabasePath(
  DatabaseFactory factory,
  String name,
) async {
  final old = p.join(await factory.getDatabasesPath(), name);
  if (!_desktop) return old;
  final dir = await getApplicationSupportDirectory();
  await dir.create(recursive: true);
  final path = p.join(dir.path, name);
  // Antes, en escritorio, quedaba en .dart_tool (se pierde con flutter clean).
  if (!await File(path).exists() && await File(old).exists()) {
    await File(old).copy(path);
  }
  return path;
}
