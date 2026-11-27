import 'package:android_intent_plus/android_intent.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

enum WhatsAppSendStatus { launched, accessibilityDisabled, error }

class IntentService {
  // Canal nativo para comunicarse con MainActivity
  static const MethodChannel _systemChannel = MethodChannel('com.aplicacion.sup/system');

  // Flag_ACTIVITY_NEW_TASK: Obliga a que se abra una nueva ventana limpia de la app
  static const int flagActivityNewTask = 268435456;

  // 1. Abrir YouTube (Mejorado con DeepLink para mayor estabilidad)
  static Future<bool> buscarEnYouTube(String busqueda) async {
    try {
      final uri = 'https://www.youtube.com/results?search_query=${Uri.encodeComponent(busqueda)}';
      final intent = AndroidIntent(
        action: 'android.intent.action.VIEW',
        data: uri,
        package: 'com.google.android.youtube',
        flags: <int>[flagActivityNewTask],
      );
      await intent.launch();
      return true;
    } catch (e) {
      debugPrint("Error abriendo YouTube: $e");
      return false;
    }
  }

  // 2. Abrir Spotify (Auto-reproducir desde búsqueda cuando la app lo permita)
  static Future<bool> buscarEnSpotify(String busqueda) async {
    try {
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
      return true;
    } catch (e) {
      debugPrint("Error abriendo Spotify: $e");
      return false;
    }
  }

  // 3. Poner una alarma
  static Future<bool> ponerAlarma(int hora, int minuto, String mensaje) async {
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
      return true;
    } catch (e) {
      debugPrint("Error poniendo alarma: $e");
      return false;
    }
  }

  // 4. Solicitar Accesibilidad (Fase 5)
  static Future<bool> solicitarAccesibilidad() async {
    try {
      final intent = AndroidIntent(
        action: 'android.settings.ACCESSIBILITY_SETTINGS',
      );
      await intent.launch();
      return true;
    } catch (e) {
      debugPrint("Error abriendo accesibilidad: $e");
      return false;
    }
  }

  // Verificar si el servicio de accesibilidad está conectado realmente en Android
  static Future<bool> isAccessibilityEnabled() async {
    try {
      final result = await _systemChannel.invokeMethod<bool>('isAccessibilityEnabled');
      return result ?? false;
    } catch (e) {
      debugPrint("Error verificando accesibilidad: $e");
      return false;
    }
  }

  // 5. Enviar múltiples mensajes por WhatsApp Directo (Fase 5 - Estabilizado)
  static Future<WhatsAppSendStatus> enviarWhatsAppDirecto(
    String numero,
    List<String> mensajes,
  ) async {
    try {
      final enabled = await isAccessibilityEnabled();
      if (!enabled) {
        return WhatsAppSendStatus.accessibilityDisabled;
      }

      // 1. Armamos el seguro automático pasándole la lista de mensajes a Kotlin
      await _systemChannel.invokeMethod('startAutoSend', {'messages': mensajes});

      // 2. Abrimos WhatsApp sin texto prellenado (solo el chat). Kotlin escribirá los mensajes uno por uno.
      final numeroLimpio = numero.replaceAll(RegExp(r'\s+'), '');
      final uri = 'whatsapp://send?phone=$numeroLimpio';
      final intent = AndroidIntent(
        action: 'android.intent.action.VIEW',
        data: uri,
        package: 'com.whatsapp',
        flags: <int>[flagActivityNewTask],
      );
      await intent.launch();
      return WhatsAppSendStatus.launched;
    } on PlatformException catch (e) {
      debugPrint("PlatformException enviando WhatsApp: ${e.code} - ${e.message}");
      if (e.code == 'ACCESSIBILITY_OFF') {
        return WhatsAppSendStatus.accessibilityDisabled;
      }
      return WhatsAppSendStatus.error;
    } catch (e) {
      debugPrint("Error abriendo WhatsApp directo: $e");
      return WhatsAppSendStatus.error;
    }
  }

  // 6. Abrir cualquier aplicación instalada por nombre visible (Etapa 3)
  static Future<({bool opened, String? resolvedName, String? reason})> openApplication(
    String appName,
  ) async {
    try {
      final response = await _systemChannel.invokeMapMethod<String, dynamic>(
        'openApplication',
        {'appName': appName},
      );
      final opened = response?['opened'] == true;
      return (
        opened: opened,
        resolvedName: response?['appName']?.toString(),
        reason: response?['reason']?.toString(),
      );
    } catch (e) {
      debugPrint("Error abriendo aplicación $appName: $e");
      return (
        opened: false,
        resolvedName: null,
        reason: 'No fue posible abrir $appName en este dispositivo.',
      );
    }
  }
}
