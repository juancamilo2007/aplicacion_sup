import 'package:aplicacion_sup/core/providers/user_provider.dart';
import 'package:aplicacion_sup/core/native/intent_service.dart';
import 'package:aplicacion_sup/core/native/system_control_service.dart';
import 'package:aplicacion_sup/core/native/notification_service.dart';
import 'package:aplicacion_sup/core/native/contact_service.dart';

class CommandRouter {
  // Función auxiliar (NLP Básico) para limpiar la frase de palabras de relleno
  static String _limpiarConsulta(String fraseCompleta) {
    final palabrasAQuitar = [
      'abre',
      'busca',
      'ponme',
      'pon',
      'reproduce',
      'en',
      'la cancion',
      'cancion',
      'el video',
      'video',
      'de',
      'por favor',
      'quiero escuchar',
      'spotify',
      'youtube',
    ];

    String fraseLimpia = fraseCompleta;

    for (String palabra in palabrasAQuitar) {
      fraseLimpia = fraseLimpia.replaceAll(RegExp(r'\b' + palabra + r'\b'), ' ');
    }

    return fraseLimpia.replaceAll(RegExp(r'\s+'), ' ').trim();
  }

  /// Vía rápida local (Fast-Path): ejecuta únicamente comandos directos de acciones.
  /// Devuelve `null` si la frase no coincide con una acción directa para que el LLM la interprete.
  static Future<String?> tryHandleAction(String comando) async {
    final text = comando.toLowerCase().trim();

    // Intent: Buscar en YouTube
    if (text.contains('youtube')) {
      final query = _limpiarConsulta(text);
      final finalQuery = query.isEmpty ? "música" : query;

      final ok = await IntentService.buscarEnYouTube(finalQuery);
      return ok
          ? "Abriendo YouTube para buscar $finalQuery"
          : "No pude abrir YouTube en este dispositivo.";
    }

    // Intent: Buscar en Spotify
    if (text.contains('spotify')) {
      final query = _limpiarConsulta(text);
      final finalQuery = query.isEmpty ? "música" : query;

      final ok = await IntentService.buscarEnSpotify(finalQuery);
      return ok
          ? "Enseguida, abriendo Spotify para buscar $finalQuery"
          : "No pude abrir Spotify en este dispositivo.";
    }

    // Intent: Poner una alarma rápida (solo si no especifica hora concreta; si dice hora la extrae el LLM)
    if ((text.contains('alarma') || text.contains('despiértame')) &&
        !RegExp(r'\d').hasMatch(text)) {
      final ok = await IntentService.ponerAlarma(7, 0, "Alarma del Asistente");
      return ok
          ? "He configurado tu alarma para las 7 de la mañana."
          : "No pude abrir la aplicación de reloj para crear la alarma.";
    }

    // Intent: Pedir permisos de lectura de WhatsApp
    if (text.contains('activa mis mensajes') || text.contains('permiso notificacion')) {
      await NotificationService.requestPermission();
      return "Abriendo los ajustes de sistema. Por favor, asegúrate de activar mi acceso a las notificaciones para poder leerte tus mensajes.";
    }

    // Intent: Preguntar cuántos mensajes tengo
    if (text.contains('cuántos mensajes') ||
        text.contains('tengo mensajes') ||
        text.contains('revisa mi whatsapp')) {
      return await NotificationService.obtenerResumenMensajes();
    }

    // -- INTENTS DE ACCESIBILIDAD Y AUTOMATIZACIÓN (FASE 5) --

    // Intent: Pedir permiso de Accesibilidad
    if (text.contains('actívate') ||
        text.contains('activate') ||
        text.contains('despierta') ||
        text.contains('permiso de accesibilidad')) {
      await IntentService.solicitarAccesibilidad();
      return "Abriendo ajustes de accesibilidad. Por favor, busca 'Lis Asistente Automático' en la lista, y enciéndelo.";
    }

    // Intent: Enviar mensaje automáticamente a un CONTACTO
    final regexEnviarNombre = RegExp(
      r'(envía|envia|mándale|mandale|manda) un (mensaje|whatsapp) a (.+?) que diga (.+)',
      caseSensitive: false,
    );
    final matchEnviarNombre = regexEnviarNombre.firstMatch(text);

    if (matchEnviarNombre != null) {
      final nombreContacto = matchEnviarNombre.group(3)!.trim();
      final restoTexto = matchEnviarNombre.group(4)!.trim();

      final regexSeparador = RegExp(r'[,.]?\s*y otro que diga\s+', caseSensitive: false);
      final mensajesList = restoTexto
          .split(regexSeparador)
          .map((m) => m.trim())
          .where((m) => m.isNotEmpty)
          .toList();

      if (mensajesList.isEmpty) {
        return "No entendí qué mensaje quieres que envíe a $nombreContacto.";
      }

      final numeroEncontrado = await ContactService.buscarNumero(nombreContacto);
      if (numeroEncontrado == null) {
        return "No pude encontrar a $nombreContacto en tus contactos, o necesito que me des permiso para leerlos.";
      }

      final status = await IntentService.enviarWhatsAppDirecto(numeroEncontrado, mensajesList);
      switch (status) {
        case WhatsAppSendStatus.launched:
          return "Entendido. Enviando ${mensajesList.length} mensaje(s) a $nombreContacto.";
        case WhatsAppSendStatus.accessibilityDisabled:
          return "El servicio de accesibilidad de Lis está desconectado. Di 'Despierta' para activarlo en Ajustes.";
        case WhatsAppSendStatus.error:
          return "Hubo un error al intentar abrir WhatsApp para enviar el mensaje.";
      }
    }

    // -- INTENTS NATIVOS DEL SISTEMA (FASE 4) --
    if (text.contains('brillo al máximo') ||
        text.contains('luz al máximo') ||
        text.contains('sube el brillo al máximo')) {
      final status = await SystemControlService.maxBrightness();
      return switch (status) {
        SystemActionStatus.success => "Subiendo el brillo al máximo nivel.",
        SystemActionStatus.permissionRequested =>
          "Necesito permiso para modificar ajustes del sistema. Actívalo en la pantalla que acabo de abrir.",
        SystemActionStatus.error => "No pude cambiar el brillo de la pantalla.",
      };
    }

    if (text.contains('silencia') ||
        text.contains('modo silencio') ||
        text.contains('cállate')) {
      final status = await SystemControlService.silentMode();
      return switch (status) {
        SystemActionStatus.success => "Activando el modo silencio del teléfono.",
        SystemActionStatus.permissionRequested =>
          "Necesito permiso de acceso a No Molestar. Actívalo para Lis en la pantalla que acabo de abrir.",
        SystemActionStatus.error => "No pude activar el modo silencio.",
      };
    }

    return null;
  }

  /// Respuestas conversacionales locales cuando el modelo remoto no está disponible (offline / sin clave).
  static String? tryHandleConversationalFallback(String comando, UserProfile? perfil) {
    final text = comando.toLowerCase();
    final nombre = perfil?.nombre ?? "usuario";

    if (RegExp(r'\b(hola|buenos días|buenas tardes|buenas)\b').hasMatch(text)) {
      return "¡Hola $nombre! Estoy en modo local. ¿En qué te puedo ayudar?";
    }

    if (RegExp(r'\b(cómo estás|qué tal|como te sientes)\b').hasMatch(text)) {
      return "Estoy funcionando en modo local, $nombre. Gracias por preguntar.";
    }

    if (RegExp(r'\b(quién eres|cómo te llamas|tu nombre)\b').hasMatch(text)) {
      return "Soy Lis, tu asistente personal para Android.";
    }

    if (RegExp(r'\b(adiós|chao|hasta luego|nos vemos)\b').hasMatch(text)) {
      return "Hasta luego, $nombre. Estaré aquí si me necesitas.";
    }

    return null;
  }

  /// Método unificado legado para compatibilidad directa sin LLM.
  static Future<String> procesarComando(String comando, UserProfile? perfil) async {
    return await tryHandleAction(comando) ??
        tryHandleConversationalFallback(comando, perfil) ??
        "Lo siento, aún no estoy programado para entender eso.";
  }
}
