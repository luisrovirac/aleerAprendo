import 'package:flutter/widgets.dart';

import 'iconsax_catalog.dart';
import 'material_catalog.dart';

/// Prefijo con que se guardan los Material Icons. Los de Iconsax van sin prefijo.
const materialPrefix = 'material:';

/// Icono guardado en una palabra ('home', 'material:table_restaurant'…), o null.
IconData? wordIcon(String key) => key.startsWith(materialPrefix)
    ? materialIcons[key.substring(materialPrefix.length)]
    : iconsaxIcons[key];

/// Nombre legible de un icono guardado, sin el prefijo.
String wordIconName(String key) =>
    key.startsWith(materialPrefix) ? key.substring(materialPrefix.length) : key;

/// Todas las claves de iconos disponibles: primero Iconsax, luego Material.
final List<String> allWordIconKeys = [
  ...iconsaxIcons.keys,
  ...materialIcons.keys.map((n) => '$materialPrefix$n'),
];

String _plain(String s) => s
    .toLowerCase()
    .trim()
    .replaceAll('á', 'a')
    .replaceAll('é', 'e')
    .replaceAll('í', 'i')
    .replaceAll('ó', 'o')
    .replaceAll('ú', 'u')
    .replaceAll('ñ', 'n')
    .replaceAll(' ', '_');

/// Busca iconos por nombre en inglés o por palabra en español ("mesa", "casa").
/// Con [library] 'iconsax' o 'material' limita la búsqueda a esa colección.
List<String> searchWordIcons(String query, {String? library}) {
  Iterable<String> keys = allWordIconKeys;
  if (library == 'iconsax') {
    keys = keys.where((k) => !k.startsWith(materialPrefix));
  } else if (library == 'material') {
    keys = keys.where((k) => k.startsWith(materialPrefix));
  }
  final q = _plain(query);
  if (q.isEmpty) return keys.toList();
  // Traducciones en orden: la primera es la más representativa.
  final spanish = <String>[
    for (final e in iconSearchSpanish.entries)
      if (e.key.startsWith(q)) ...e.value,
  ];
  final result = <String>{
    for (final term in spanish)
      ...keys.where((k) => wordIconName(k).contains(term)),
    ...keys.where((k) => wordIconName(k).contains(q)),
  };
  return result.toList();
}
