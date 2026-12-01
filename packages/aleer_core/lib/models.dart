import 'dart:typed_data';

/// Cómo se muestran las letras de la palabra.
enum LetterCase { upper, lower, capitalized }

/// Qué hace la app cuando el niño se equivoca.
enum ErrorMode { saySyllable, retry }

/// Cuándo se muestra la imagen asociada a la palabra.
enum ImageMode { afterSuccess, beforeWithWord, wordThenImage, none }

/// Cómo se dirige la app al niño en las frases (`{trato}`).
enum AddressMode { theme, name }

/// Marca de las frases del tema que se cambia por el trato o el nombre.
const addressPlaceholder = '{trato}';

/// Cambia `{trato}` por [who]. Si [who] está vacío, quita la marca con su coma.
String fillAddress(String text, String who) {
  final w = who.trim();
  var s = w.isNotEmpty
      ? text.replaceAll(addressPlaceholder, w)
      : text
            .replaceAll(RegExp(r'\s*\{trato\}\s*,\s*'), ' ')
            .replaceAll(RegExp(r'\s*,\s*\{trato\}'), '')
            .replaceAll(addressPlaceholder, '')
            .replaceAll(RegExp(r'\s+'), ' ')
            .trim();
  // Mayúscula inicial (después de ¡ o ¿).
  final m = RegExp(r'^([¡¿"\s]*)(\S)').firstMatch(s);
  if (m != null) {
    s = m.group(1)! + m.group(2)!.toUpperCase() + s.substring(m.end);
  }
  return s;
}

/// Nombre de perfil limpio: sin espacios sobrantes.
String cleanUserName(String name) =>
    name.trim().replaceAll(RegExp(r'\s+'), ' ');

/// Clave para comparar nombres sin distinguir mayúsculas ni espacios.
String userNameKey(String name) => cleanUserName(name).toLowerCase();

const msgUserNameEmpty = 'Escribe un nombre';
String msgUserNameTaken(String name) =>
    'Ya existe un perfil llamado "${cleanUserName(name)}"';

/// Modalidades de juego.
enum GameMode { syllables, wholeWord, listenChoose }

T _enumAt<T>(List<T> values, Object? index) {
  final i = (index as int?) ?? 0;
  return values[i.clamp(0, values.length - 1)];
}

class AppUser {
  int? id;
  String name;
  Uint8List? photo;
  int themeId;
  LetterCase letterCase;
  ErrorMode errorMode;
  ImageMode imageMode;

  /// Tolerancia flexible al comparar lo que dijo el niño.
  bool flexible;

  /// Muestra botones ✔/✘ para que un adulto valide a mano.
  bool helperButtons;

  /// En las frases, llamarle con el trato del tema o por su nombre.
  AddressMode addressMode;

  /// Al terminar una lección o un juego, pasar al siguiente sin pulsar nada.
  bool autoAdvance;

  /// Voz elegida para la síntesis de voz (nombre y locale del motor).
  /// Vacío significa la voz predeterminada del sistema.
  String ttsVoiceName;
  String ttsVoiceLocale;

  AppUser({
    this.id,
    required this.name,
    this.photo,
    required this.themeId,
    this.letterCase = LetterCase.upper,
    this.errorMode = ErrorMode.saySyllable,
    this.imageMode = ImageMode.afterSuccess,
    this.flexible = true,
    this.helperButtons = false,
    this.addressMode = AddressMode.theme,
    this.autoAdvance = false,
    this.ttsVoiceName = '',
    this.ttsVoiceLocale = '',
  });

  factory AppUser.fromMap(Map<String, Object?> m) => AppUser(
    id: m['id'] as int?,
    name: m['name'] as String,
    photo: m['photo'] as Uint8List?,
    themeId: m['theme_id'] as int,
    letterCase: _enumAt(LetterCase.values, m['letter_case']),
    errorMode: _enumAt(ErrorMode.values, m['error_mode']),
    imageMode: _enumAt(ImageMode.values, m['image_mode']),
    flexible: m['flexible'] == 1,
    helperButtons: m['helper_buttons'] == 1,
    addressMode: _enumAt(AddressMode.values, m['address_mode']),
    autoAdvance: m['auto_advance'] == 1,
    ttsVoiceName: (m['tts_voice_name'] as String?) ?? '',
    ttsVoiceLocale: (m['tts_voice_locale'] as String?) ?? '',
  );

  Map<String, Object?> toMap() => {
    if (id != null) 'id': id,
    'name': name,
    'photo': photo,
    'theme_id': themeId,
    'letter_case': letterCase.index,
    'error_mode': errorMode.index,
    'image_mode': imageMode.index,
    'flexible': flexible ? 1 : 0,
    'helper_buttons': helperButtons ? 1 : 0,
    'address_mode': addressMode.index,
    'auto_advance': autoAdvance ? 1 : 0,
    'tts_voice_name': ttsVoiceName,
    'tts_voice_locale': ttsVoiceLocale,
  };
}

class Word {
  int? id;
  String text;

  /// Sílabas separadas por guiones: "pe-lo-ta".
  String syllables;
  String emoji;

  /// Nombre de un icono de Iconsax (ver lib/core/iconsax_catalog.dart), o ''.
  String icon;
  Uint8List? image;
  int position;
  bool active;

  Word({
    this.id,
    required this.text,
    required this.syllables,
    this.emoji = '',
    this.icon = '',
    this.image,
    this.position = 0,
    this.active = true,
  });

  List<String> get syllableList =>
      syllables.split('-').where((s) => s.isNotEmpty).toList();

  bool get hasPicture => image != null || icon.isNotEmpty || emoji.isNotEmpty;

  factory Word.fromMap(Map<String, Object?> m) => Word(
    id: m['id'] as int?,
    text: m['text'] as String,
    syllables: m['syllables'] as String,
    emoji: (m['emoji'] as String?) ?? '',
    icon: (m['icon'] as String?) ?? '',
    image: m['image'] as Uint8List?,
    position: (m['position'] as int?) ?? 0,
    active: m['active'] == 1,
  );

  Map<String, Object?> toMap() => {
    if (id != null) 'id': id,
    'text': text,
    'syllables': syllables,
    'emoji': emoji,
    'icon': icon,
    'image': image,
    'position': position,
    'active': active ? 1 : 0,
  };
}

class ThemeDef {
  int? id;
  String name;

  /// Mascota del tema (un emoji).
  String emoji;

  /// Emojis decorativos separados por espacios.
  String decor;
  int color1;
  int color2;
  int accent;

  /// Cómo llama el tema al niño ("Alteza", "Equipo"…); va en `{trato}`.
  String title;
  String phraseOk;
  String phraseGreat;
  String phraseRetry;
  String phraseAsk;

  ThemeDef({
    this.id,
    required this.name,
    required this.emoji,
    required this.decor,
    required this.color1,
    required this.color2,
    required this.accent,
    this.title = '',
    this.phraseOk = '¡Bien!',
    this.phraseGreat = '¡Muy bien!',
    this.phraseRetry = 'Vuelve a intentarlo',
    this.phraseAsk = '¿Qué dice?',
  });

  /// [text] (una frase del tema) dirigida a [user] según su configuración.
  String phraseFor(String text, AppUser? user) => fillAddress(
    text,
    user?.addressMode == AddressMode.name ? user!.name : title,
  );

  List<String> get decorList =>
      decor.split(RegExp(r'\s+')).where((s) => s.isNotEmpty).toList();

  factory ThemeDef.fromMap(Map<String, Object?> m) => ThemeDef(
    id: m['id'] as int?,
    name: m['name'] as String,
    emoji: m['emoji'] as String,
    decor: m['decor'] as String,
    color1: m['color1'] as int,
    color2: m['color2'] as int,
    accent: m['accent'] as int,
    title: (m['title'] as String?) ?? '',
    phraseOk: m['phrase_ok'] as String,
    phraseGreat: m['phrase_great'] as String,
    phraseRetry: m['phrase_retry'] as String,
    phraseAsk: m['phrase_ask'] as String,
  );

  Map<String, Object?> toMap() => {
    if (id != null) 'id': id,
    'name': name,
    'emoji': emoji,
    'decor': decor,
    'color1': color1,
    'color2': color2,
    'accent': accent,
    'title': title,
    'phrase_ok': phraseOk,
    'phrase_great': phraseGreat,
    'phrase_retry': phraseRetry,
    'phrase_ask': phraseAsk,
  };
}
