// Datos iniciales. Dart puro (sin Flutter): lo usan la app y el servidor.
import 'models.dart';

const defaultAdminUser = 'admin';
const defaultAdminPassword = 'admin123';

/// Palabras iniciales con su emoji ilustrativo.
const seedWords = <String, String>{
  'papá': '👨',
  'mamá': '👩',
  'casa': '🏠',
  'pelota': '⚽',
  'mesa': '',
  'cole': '🏫',
  'media': '🧦',
  'gato': '🐱',
  'sal': '🧂',
  'comida': '🍲',
  'el': '',
  'la': '',
  'tu': '',
  'viento': '🌬️',
  'luna': '🌙',
  'sol': '☀️',
  'cama': '🛏️',
  'agua': '💧',
  'dormir': '😴',
  'pan': '🍞',
  'coche': '🚗',
  'vaca': '🐄',
};

List<ThemeDef> seedThemes() => [
  ThemeDef(
    name: 'Princesas',
    emoji: '👑',
    decor: '👑 🏰 ✨ 🦄 💎 🌸',
    color1: 0xFFF8BBD9,
    color2: 0xFFCE93D8,
    accent: 0xFFD81B60,
    title: 'Alteza',
    phraseOk: '¡Bien! ¡Qué elegancia!',
    phraseGreat: '¡Muy bien! ¡Digno de la realeza!',
    phraseRetry: 'Vuelve a intentarlo, {trato}, todo el reino confía en ti',
    phraseAsk: '{trato}, ¿qué dice?',
  ),
  ThemeDef(
    name: 'Cachorros al rescate',
    emoji: '🐶',
    decor: '🐶 🐾 🦴 🚒 🚁 ⭐',
    color1: 0xFF81D4FA,
    color2: 0xFFFFF59D,
    accent: 0xFF1565C0,
    title: 'Equipo',
    phraseOk: '¡Bien! ¡Guau, guau!',
    phraseGreat: '¡Muy bien! ¡Misión cumplida!',
    phraseRetry:
        'Vuelve a intentarlo, {trato}, ¡ningún reto es demasiado grande!',
    phraseAsk: '{trato}, ¿qué dice?',
  ),
  ThemeDef(
    name: 'Superhéroes',
    emoji: '🦸',
    decor: '🦸 ⚡ 🛡️ 💥 🌟 🚀',
    color1: 0xFFEF9A9A,
    color2: 0xFF90CAF9,
    accent: 0xFFC62828,
    title: 'Agente',
    phraseOk: '¡Bien! ¡Qué poder!',
    phraseGreat: '¡Muy bien! ¡Superpoder de lectura activado!',
    phraseRetry: 'Vuelve a intentarlo, {trato}, ¡usa tu superpoder!',
    phraseAsk: '{trato}, ¿qué dice?',
  ),
  ThemeDef(
    name: 'Espacio',
    emoji: '🚀',
    decor: '🚀 🌟 🪐 👽 🌙 ☄️',
    color1: 0xFF9FA8DA,
    color2: 0xFF80DEEA,
    accent: 0xFF4527A0,
    title: 'Astronauta',
    phraseOk: '¡Bien! ¡Despegando!',
    phraseGreat: '¡Muy bien! ¡Llegaste a las estrellas!',
    phraseRetry: 'Vuelve a intentarlo, {trato}',
    phraseAsk: '{trato}, ¿qué dice?',
  ),
];

/// Actualiza los temas iniciales creados antes de existir `{trato}`: solo
/// cambia una frase si sigue igual que el texto original (no pisa ediciones).
/// Cada entrada: (nombre del tema, trato, columna, frase antigua, frase nueva).
const seedThemeUpgrades = <(String, String, String, String, String)>[
  (
    'Princesas',
    'Alteza',
    'phrase_ask',
    'Alteza, ¿qué dice?',
    '{trato}, ¿qué dice?',
  ),
  (
    'Princesas',
    'Alteza',
    'phrase_retry',
    'Vuelve a intentarlo, todo el reino confía en ti',
    'Vuelve a intentarlo, {trato}, todo el reino confía en ti',
  ),
  (
    'Cachorros al rescate',
    'Equipo',
    'phrase_ask',
    'Equipo, ¿qué dice?',
    '{trato}, ¿qué dice?',
  ),
  (
    'Cachorros al rescate',
    'Equipo',
    'phrase_retry',
    'Vuelve a intentarlo, ¡ningún reto es demasiado grande!',
    'Vuelve a intentarlo, {trato}, ¡ningún reto es demasiado grande!',
  ),
  (
    'Superhéroes',
    'Agente',
    'phrase_ask',
    'Atención, ¿qué dice?',
    '{trato}, ¿qué dice?',
  ),
  (
    'Superhéroes',
    'Agente',
    'phrase_retry',
    'Vuelve a intentarlo, ¡usa tu superpoder!',
    'Vuelve a intentarlo, {trato}, ¡usa tu superpoder!',
  ),
  (
    'Espacio',
    'Astronauta',
    'phrase_ask',
    'Base a nave, ¿qué dice?',
    '{trato}, ¿qué dice?',
  ),
  (
    'Espacio',
    'Astronauta',
    'phrase_retry',
    'Vuelve a intentarlo, astronauta',
    'Vuelve a intentarlo, {trato}',
  ),
];
