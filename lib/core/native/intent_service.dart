import 'package:android_intent_plus/android_intent.dart';
import 'package:flutter/foundation.dart';

class IntentService {
  // Flag_ACTIVITY_NEW_TASK: Obliga a que se abra una nueva ventana limpia de la app
  static const int flagActivityNewTask = 268435456;

  // 1. Abrir YouTube (Mejorado con DeepLink para mayor estabilidad)
  static Future<void> buscarEnYouTube(String busqueda) async {
    try {
      final uri = 'https://www.youtube.com/results?search_query=${Uri.encodeComponent(busqueda)}';
      final intent = AndroidIntent(
        action: 'android.intent.action.VIEW',
        data: uri,
        package: 'com.google.android.youtube',
        flags: <int>[flagActivityNewTask], 
      );
      await intent.launch();
    } catch (e) {
      debugPrint("Error abriendo YouTube: $e");
    }
  }

  // 2. Abrir Spotify (Mejorado: Auto-reproducir desde búsqueda)
  static Future<void> buscarEnSpotify(String busqueda) async {
    try {
      // Usamos el intent especial de Android para asistentes de voz
      final intent = AndroidIntent(
        action: 'android.media.action.MEDIA_PLAY_FROM_SEARCH',
        package: 'com.spotify.music',
        arguments: {
          'query': busqueda,
          'android.intent.extra.focus': 'vnd.android.cursor.item/audio',
        },
        flags: <int>[flagActivityNewTask],
      );
      await intent.launch();
    } catch (e) {
      debugPrint("Error abriendo Spotify: $e");
    }
  }

  // 3. Poner una alarma
  static Future<void> ponerAlarma(int hora, int minuto, String mensaje) async {
    try {
      final intent = AndroidIntent(
        action: 'android.intent.action.SET_ALARM',
        arguments: {
          'android.intent.extra.alarm.HOUR': hora,
          'android.intent.extra.alarm.MINUTES': minuto,
          'android.intent.extra.alarm.MESSAGE': mensaje,
          'android.intent.extra.alarm.SKIP_UI': true, 
        },
      );
      await intent.launch();
    } catch (e) {
      debugPrint("Error poniendo alarma: $e");
    }
  }
}
