import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_tts/flutter_tts.dart';
import 'package:speech_to_text/speech_recognition_error.dart';
import 'package:speech_to_text/speech_recognition_result.dart';
import 'package:speech_to_text/speech_to_text.dart';

/// Voz de la app (TTS) y reconocimiento de lo que dice el niño (STT).
class SpeechService {
  final FlutterTts _tts = FlutterTts();
  final SpeechToText _stt = SpeechToText();

  bool sttAvailable = false;
  bool _ttsReady = false;
  bool _sttTried = false;
  String? _localeId;
  Completer<List<String>?>? _pending;

  Future<void> _initTts() async {
    if (_ttsReady) return;
    _ttsReady = true;
    try {
      await _tts.awaitSpeakCompletion(true);
      await _tts.setLanguage('es-ES');
      await _tts.setSpeechRate(kIsWeb ? 0.85 : 0.45);
      await _tts.setPitch(1.1);
    } catch (e) {
      debugPrint('TTS no disponible: $e');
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
