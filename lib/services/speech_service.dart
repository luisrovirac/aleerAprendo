import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_tts/flutter_tts.dart';
import 'package:speech_to_text/speech_recognition_error.dart';
import 'package:speech_to_text/speech_recognition_result.dart';
import 'package:speech_to_text/speech_to_text.dart';

/// Voz disponible en el dispositivo o el navegador.
///
/// Android y web no informan del género de la voz; se deduce del nombre cuando
/// es posible y, si no, se muestra solo el nombre para que se pueda probar.
class TtsVoice {
  final String name;
  final String locale;
  final String? gender;

  const TtsVoice({required this.name, required this.locale, this.gender});

  static const _femaleNames = [
    'female',
    'femenina',
    'mujer',
    'woman',
    'girl',
    'aria',
    'zira',
    'hazel',
    'jenny',
    'samantha',
    'karen',
    'moira',
    'tessa',
    'victoria',
    'elvira',
    'helena',
    'lucia',
    'lucía',
    'sonia',
    'paulina',
    'monica',
    'mónica',
    'sara',
    'sofia',
    'sofía',
    'vega',
  ];
  static const _maleNames = [
    'male',
    'masculina',
    'hombre',
    'man',
    'boy',
    'alvaro',
    'álvaro',
    'david',
    'mark',
    'daniel',
    'jorge',
    'carlos',
    'diego',
    'pablo',
    'juan',
    'gabriel',
    'ruben',
    'rubén',
    'paul',
    'ryan',
    'george',
  ];

  /// Solo se ofrecen voces de español de España en la configuración.
  bool get isSpanishSpain =>
      locale.toLowerCase().replaceAll('_', '-') == 'es-es';

  /// 'femenina' / 'masculina' o null si el sistema no lo dice y el nombre
  /// no da pistas.
  String? get genderLabel {
    final g = gender?.toLowerCase().trim();
    if (g == 'male' || g == 'masculino' || g == 'masculina') return 'masculina';
    if (g == 'female' || g == 'femenino' || g == 'femenina') return 'femenina';
    final n = name.toLowerCase();
    if (_femaleNames.any(n.contains)) return 'femenina';
    if (_maleNames.any(n.contains)) return 'masculina';
    return null;
  }

  String get label {
    final g = genderLabel;
    return g == null ? '$name ($locale)' : '$name ($locale) · $g';
  }

  Map<String, String> get platformMap => {'name': name, 'locale': locale};

  static TtsVoice? fromMap(Object? value) {
    if (value is! Map) return null;
    final name = value['name']?.toString();
    if (name == null || name.isEmpty) return null;
    final locale =
        value['locale']?.toString() ?? value['lang']?.toString() ?? '';
    final gender = value['gender']?.toString();
    return TtsVoice(
      name: name,
      locale: locale,
      gender: (gender == null || gender.isEmpty) ? null : gender,
    );
  }
}

/// Voz de la app (TTS) y reconocimiento de lo que dice el niño (STT).
class SpeechService {
  final FlutterTts _tts = FlutterTts();
  final SpeechToText _stt = SpeechToText();

  bool sttAvailable = false;
  bool _ttsReady = false;
  bool _sttTried = false;
  String? _localeId;
  Completer<List<String>?>? _pending;

  /// Voz elegida en el perfil actual (vacía = predeterminada en español).
  String _voiceName = '';
  String _voiceLocale = '';

  void setVoicePreference(String name, String locale) {
    final n = name.trim();
    final l = locale.trim();
    if (_voiceName == n && _voiceLocale == l) return;
    _voiceName = n;
    _voiceLocale = l;
    _ttsReady = false; // se reaplica la próxima vez que se hable
  }

  /// Voces es-ES que ofrece el motor (se descartan las demás).
  Future<List<TtsVoice>> availableVoices() async {
    try {
      final voices = await _tts.getVoices as List?;
      if (voices == null) return const [];
      final out = <TtsVoice>[];
      for (final v in voices) {
        final voice = TtsVoice.fromMap(v);
        if (voice != null && voice.isSpanishSpain) out.add(voice);
      }
      out.sort((a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase()));
      return out;
    } catch (e) {
      debugPrint('No se pudieron leer las voces: $e');
      return const [];
    }
  }

  /// Prueba una voz sin dejarla puesta si después no se guarda el perfil.
  Future<void> previewVoice(TtsVoice voice, String text) async {
    try {
      await _initTts();
      await _tts.setLanguage(voice.locale.isEmpty ? 'es-ES' : voice.locale);
      await _tts.setVoice(voice.platformMap);
      await _tts.speak(text).timeout(const Duration(seconds: 12));
    } catch (e) {
      debugPrint('Error al probar la voz: $e');
    } finally {
      _ttsReady = false;
      await _initTts();
    }
  }

  Future<void> _initTts() async {
    if (_ttsReady) return;
    _ttsReady = true;
    try {
      await _tts.awaitSpeakCompletion(true);
      await _applyVoice();
      await _tts.setSpeechRate(kIsWeb ? 0.85 : 0.45);
      await _tts.setPitch(1.1);
    } catch (e) {
      debugPrint('TTS no disponible: $e');
    }
  }

  /// En web, setLanguage elige la primera voz del idioma: la voz concreta se
  /// aplica después. Así una voz en español dice "be" y no "bi" en inglés.
  Future<void> _applyVoice() async {
    final locale = _voiceName.isEmpty || _voiceLocale.isEmpty
        ? 'es-ES'
        : _voiceLocale;
    await _tts.setLanguage(locale);
    if (_voiceName.isNotEmpty) {
      await _tts.setVoice({'name': _voiceName, 'locale': locale});
    }
  }

  /// Inicializa el micrófono (pide permiso la primera vez).
  Future<bool> ensureStt() async {
    if (_sttTried) return sttAvailable;
    _sttTried = true;
    try {
      sttAvailable = await _stt.initialize(
        onError: _onError,
        onStatus: _onStatus,
      );
      if (sttAvailable) {
        final locales = await _stt.locales();
        final es = locales.where(
          (l) => l.localeId.toLowerCase().startsWith('es'),
        );
        if (es.isNotEmpty) {
          _localeId = es
              .firstWhere(
                (l) => l.localeId.replaceAll('-', '_').toLowerCase() == 'es_es',
                orElse: () => es.first,
              )
              .localeId;
        } else {
          _localeId = 'es_ES';
        }
        // En el navegador el idioma va en formato BCP-47 ("es-ES"); con
        // "es_ES" Chrome no reconoce nada.
        if (kIsWeb) _localeId = _localeId!.replaceAll('_', '-');
      }
    } catch (e) {
      debugPrint('STT no disponible: $e');
      sttAvailable = false;
    }
    return sttAvailable;
  }

  /// Último motivo por el que no se oyó nada (para mostrarlo en pantalla).
  String? lastError;

  /// Lo mejor que se ha oído en la escucha actual (incluye resultados parciales:
  /// con sílabas sueltas como "pa" el motor a veces nunca da un resultado final).
  final Set<String> _heard = <String>{};

  /// true cuando el motor ya confirmó que esta escucha empezó; antes de eso,
  /// un "done" tardío es de la escucha anterior y se ignora.
  bool _sessionStarted = false;

  /// Volumen del micrófono (0 a 1) mientras escucha; sirve para ver si llega sonido.
  final ValueNotifier<double> level = ValueNotifier(0);

  /// true cuando el motor ya está escuchando de verdad (el niño puede hablar).
  final ValueNotifier<bool> ready = ValueNotifier(false);

  void _finish(List<String>? value) {
    final p = _pending;
    if (p != null && !p.isCompleted) p.complete(value);
  }

  /// Termina la escucha con lo que se haya oído hasta ahora.
  void _finishWithHeard() => _finish(_heard.isEmpty ? null : _heard.toList());

  void _onError(SpeechRecognitionError e) {
    debugPrint('Error STT: ${e.errorMsg} (permanent: ${e.permanent})');
    if (_pending == null || _pending!.isCompleted) return;
    if (_heard.isEmpty) lastError = e.errorMsg;
    _finishWithHeard();
  }

  void _onStatus(String status) {
    debugPrint('Estado STT: $status');
    if (status == 'listening') {
      _sessionStarted = true;
      ready.value = true;
      return;
    }
    ready.value = false;
    level.value = 0;
    if (!_sessionStarted) return;
    if (status == 'done' || status == 'notListening') {
      // El resultado final puede llegar justo después del estado "done".
      final p = _pending;
      if (p == null || p.isCompleted) return;
      Future.delayed(const Duration(milliseconds: 700), () {
        if (identical(p, _pending)) _finishWithHeard();
      });
    }
  }

  void _onResult(SpeechRecognitionResult r) {
    final words = <String>[
      r.recognizedWords,
      ...r.alternates.map((a) => a.recognizedWords),
    ].where((s) => s.trim().isNotEmpty);
    _heard.addAll(words);
    debugPrint('STT oyó: $words (final: ${r.finalResult})');
    if (r.finalResult) _finishWithHeard();
  }

  /// Dice [text] en voz alta y espera a que termine.
  Future<void> speak(String text) async {
    await cancelListen();
    await _initTts();
    try {
      await _tts.speak(text).timeout(const Duration(seconds: 12));
    } catch (e) {
      debugPrint('Error TTS: $e');
    }
  }

  /// Escucha al niño. Devuelve las transcripciones posibles o null si no oyó nada.
  Future<List<String>?> listen() async {
    if (!await ensureStt()) return null;
    await cancelListen();
    _heard.clear();
    lastError = null;
    _sessionStarted = false;
    ready.value = false;
    level.value = 0;
    final completer = Completer<List<String>?>();
    _pending = completer;
    try {
      await _stt.listen(
        onResult: _onResult,
        // Android da dB aprox. entre -2 y 10; la web no informa del volumen.
        onSoundLevelChange: (db) =>
            level.value = ((db + 2) / 12).clamp(0.0, 1.0),
        listenOptions: SpeechListenOptions(
          localeId: _localeId,
          listenFor: const Duration(seconds: 8),
          pauseFor: const Duration(seconds: 3),
          partialResults: true,
          cancelOnError: true,
        ),
      );
    } catch (e) {
      debugPrint('Error STT: $e');
      lastError = '$e';
      _finish(null);
    }
    return completer.future.timeout(
      const Duration(seconds: 12),
      onTimeout: () => _heard.isEmpty ? null : _heard.toList(),
    );
  }

  Future<void> cancelListen() async {
    _finish(null);
    _pending = null;
    ready.value = false;
    level.value = 0;
    try {
      if (_stt.isListening) await _stt.cancel();
    } catch (_) {}
  }

  Future<void> stop() async {
    await cancelListen();
    try {
      await _tts.stop();
    } catch (_) {}
  }
}
