import 'package:aplicacion_sup/core/providers/user_provider.dart';
import 'package:aplicacion_sup/core/native/intent_service.dart';

class CommandRouter {
  
  // Función auxiliar (NLP Básico) para limpiar la frase de palabras de relleno
  static String _limpiarConsulta(String fraseCompleta) {
    // 1. Lista de palabras "basura" que solemos decir al dar órdenes
    final palabrasAQuitar = [
      'abre', 'busca', 'ponme', 'pon', 'reproduce', 'en', 'la cancion', 'cancion',
      'el video', 'video', 'de', 'por favor', 'quiero escuchar', 'spotify', 'youtube'
    ];

    String fraseLimpia = fraseCompleta;

    // 2. Borramos esas palabras usando expresiones regulares (b = límite de palabra)
    for (String palabra in palabrasAQuitar) {
      fraseLimpia = fraseLimpia.replaceAll(RegExp(r'\b' + palabra + r'\b'), ' ');
    }

    // 3. Quitamos espacios dobles o bordes vacíos que hayan quedado
    return fraseLimpia.replaceAll(RegExp(r'\s+'), ' ').trim();
  }

  static String procesarComando(String comando, UserProfile? perfil) {
    final text = comando.toLowerCase();
    final nombre = perfil?.nombre ?? "usuario";

    // Intent: Buscar en YouTube
    if (text.contains('youtube')) {
      final query = _limpiarConsulta(text);
      final finalQuery = query.isEmpty ? "música" : query;
      
      IntentService.buscarEnYouTube(finalQuery);
      return "Abriendo YouTube para buscar $finalQuery";
    }

    // Intent: Buscar en Spotify
    if (text.contains('spotify')) {
      final query = _limpiarConsulta(text);
      final finalQuery = query.isEmpty ? "música" : query;
      
      IntentService.buscarEnSpotify(finalQuery);
      return "Enseguida, abriendo Spotify para buscar $finalQuery";
    }

    // Intent: Poner una alarma
    if (text.contains('alarma') || text.contains('despiértame')) {
      IntentService.ponerAlarma(7, 0, "Alarma del Asistente");
      return "He configurado tu alarma para las 7 de la mañana.";
    }

    // Intents Conversacionales
    if (RegExp(r'\b(hola|buenos días|buenas tardes|buenas)\b').hasMatch(text)) {
      return "¡Hola $nombre! ¿En qué te puedo ayudar hoy?";
    }

    if (RegExp(r'\b(cómo estás|qué tal|como te sientes)\b').hasMatch(text)) {
      return "Estoy funcionando perfectamente, $nombre. Gracias por preguntar.";
    }

    if (RegExp(r'\b(quién eres|cómo te llamas|tu nombre)\b').hasMatch(text)) {
      return "Soy tu asistente personal, programado con Flutter para ayudarte a automatizar tareas.";
    }

    if (RegExp(r'\b(adiós|chao|hasta luego|nos vemos)\b').hasMatch(text)) {
      return "Hasta luego. Estaré aquí si me necesitas.";
    }

    return "Lo siento, aún no estoy programado para entender eso.";
  }
}
