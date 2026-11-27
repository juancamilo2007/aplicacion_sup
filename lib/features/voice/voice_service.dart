import 'package:flutter/foundation.dart';
import 'package:flutter_tts/flutter_tts.dart';
import 'package:speech_to_text/speech_to_text.dart' as stt;

class VoiceService {
  final FlutterTts _tts = FlutterTts();
  final stt.SpeechToText _speech = stt.SpeechToText();
  bool _isListening = false;

  // 1. Configuración Inicial
  Future<void> init() async {
    await _tts.setLanguage("es-ES"); // Español
    await _tts.setSpeechRate(0.5);   // Velocidad (0.0 a 1.0)
    await _tts.setVolume(1.0);       // Volumen (0.0 a 1.0)
    await _tts.setPitch(1.1);        // Tono un poco más agudo (para voz de asistente)
  }

  // 2. Método para Hablar
  Future<void> speak(String text) async {
    debugPrint("Asistente dice: $text");
    await _tts.speak(text);
  }

  // 3. Método para Escuchar
  Future<void> listen({
    required Function(String) onResult,
    VoidCallback? onListeningStopped,
  }) async {
    if (!_isListening) {
      // Pide permisos de micrófono internamente e inicializa el servicio de Google
      final available = await _speech.initialize(
        onStatus: (status) {
          debugPrint('STT Status: $status');
          if (status == 'done' || status == 'notListening') {
            if (_isListening) {
              _isListening = false;
              onListeningStopped?.call();
            }
          }
        },
        onError: (errorNotification) {
          debugPrint('STT Error: $errorNotification');
          if (_isListening) {
            _isListening = false;
            onListeningStopped?.call();
          }
        },
      );

      if (available) {
        _isListening = true;
        await _speech.listen(
          onResult: (val) {
            // "val.recognizedWords" es el texto que el dispositivo reconoció
            onResult(val.recognizedWords);
          },
          listenOptions: stt.SpeechListenOptions(
            localeId: 'es_ES', // Forzamos reconocimiento en Español
          ),
        );
      } else {
        debugPrint("El reconocimiento de voz no está disponible en este dispositivo.");
      }
    }
  }

  // Detener el micrófono
  Future<void> stopListening() async {
    if (_isListening) {
      await _speech.stop();
      _isListening = false;
    }
  }
}
