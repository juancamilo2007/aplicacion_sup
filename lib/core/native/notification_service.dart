import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

class NotificationService {
  // Canal compartido con Kotlin para consultar notificaciones bajo demanda (Pull)
  static const MethodChannel _methodChannel = MethodChannel('com.aplicacion.sup/system');

  static Future<void> requestPermission() async {
    try {
      await _methodChannel.invokeMethod('requestNotificationAccess');
    } catch (e) {
      debugPrint("Error abriendo ajustes de notificaciones: $e");
    }
  }

  // Pide a Kotlin que revise las notificaciones activas de WhatsApp en este instante
  static Future<String> obtenerResumenMensajes() async {
    try {
      final data = await _methodChannel.invokeMethod('getUnreadWhatsAppCount');

      if (data != null && data is Map) {
        final count = data['count'] as int? ?? 0;
        final lastSender = data['lastSender'] as String? ?? '';

        if (count == 0) {
          return "No tienes ningún mensaje nuevo de WhatsApp en tu barra de notificaciones.";
        } else if (count == 1) {
          return "Tienes un mensaje de $lastSender.";
        } else {
          return "Tienes $count mensajes sin revisar. El más reciente es de $lastSender.";
        }
      }
    } catch (e) {
      debugPrint("Error obteniendo conteo: $e");
      return "No pude leer las notificaciones. Asegúrate de darme el permiso de Acceso Especial.";
    }
    return "Ocurrió un error al verificar tus mensajes.";
  }
}
