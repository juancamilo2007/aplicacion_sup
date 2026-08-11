import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:aplicacion_sup/core/providers/user_provider.dart';
import 'package:aplicacion_sup/features/voice/voice_service.dart';
import 'package:aplicacion_sup/features/voice/command_router.dart';

class AssistantScreen extends ConsumerStatefulWidget {
  const AssistantScreen({super.key});

  @override
  ConsumerState<AssistantScreen> createState() => _AssistantScreenState();
}

class _AssistantScreenState extends ConsumerState<AssistantScreen> {
  // Instanciamos nuestro servicio de voz
  final VoiceService _voiceService = VoiceService();
  
  // Variables de estado (lo que cambia en la pantalla)
  String _textoEscuchado = "Toca el micrófono y háblame";
  String _textoRespuesta = "";
  bool _isListening = false;

  @override
  void initState() {
    super.initState();
    // Preparamos la voz (idioma, velocidad, etc.) apenas cargue la pantalla
    _voiceService.init();
  }

  // Lógica del botón de micrófono
  void _toggleEscucha() {
    if (_isListening) {
      // 1. El usuario detiene la escucha
      _voiceService.stopListening();
      setState(() => _isListening = false);
      
      // 2. Si realmente dijo algo, procesamos el comando
      if (_textoEscuchado != "Escuchando..." && _textoEscuchado.isNotEmpty) {
        _procesarTexto(_textoEscuchado);
      }
    } else {
      // 1. Empieza a escuchar
      setState(() {
        _isListening = true;
        _textoEscuchado = "Escuchando...";
        _textoRespuesta = "";
      });

      _voiceService.listen(
        onResult: (textoResultante) {
          // Va actualizando el texto en la pantalla a medida que hablas
          setState(() {
            _textoEscuchado = textoResultante;
          });
        },
      );
    }
  }

  // Envía el texto al cerebro y ejecuta la voz
  void _procesarTexto(String comando) async {
    // Leemos tu perfil de Riverpod
    final perfil = ref.read(userProvider);

    // El CommandRouter analiza la frase
    final respuesta = CommandRouter.procesarComando(comando, perfil);

    setState(() {
      _textoRespuesta = respuesta;
    });

    // El asistente dice su respuesta en voz alta
    await _voiceService.speak(respuesta);
  }

  @override
  Widget build(BuildContext context) {
    // Leemos el nombre del usuario (se actualiza automáticamente)
    final userProfile = ref.watch(userProvider);
    final nombre = userProfile?.nombre ?? "Invitado";

    return Scaffold(
      body: Container(
        // Fondo visual estético
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            colors: [Color(0xFF141E30), Color(0xFF243B55)],
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
          ),
        ),
        child: SafeArea(
          child: Column(
            children: [
              const SizedBox(height: 40),
              // Saludo dinámico
              Text(
                "¡Hola, $nombre!",
                style: const TextStyle(
                  fontSize: 28,
                  fontWeight: FontWeight.bold,
                  color: Colors.white,
                ),
              ),
              const SizedBox(height: 10),
              const Text(
                "Asistente en línea",
                style: TextStyle(color: Colors.tealAccent, fontSize: 16),
              ),
              const Spacer(),
              
              // Caja de Conversación
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 24.0),
                child: Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(24),
                  decoration: BoxDecoration(
                    color: Colors.white.withOpacity(0.05),
                    borderRadius: BorderRadius.circular(24),
                    border: Border.all(color: Colors.white.withOpacity(0.1)),
                  ),
                  child: Column(
                    children: [
                      // Lo que dices tú
                      Text(
                        _textoEscuchado,
                        textAlign: TextAlign.center,
                        style: const TextStyle(
                          fontSize: 18,
                          color: Colors.white70,
                          fontStyle: FontStyle.italic,
                        ),
                      ),
                      const SizedBox(height: 24),
                      // Lo que responde el bot
                      Text(
                        _textoRespuesta,
                        textAlign: TextAlign.center,
                        style: const TextStyle(
                          fontSize: 22,
                          color: Colors.tealAccent,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              const Spacer(),
              
              // Botón de Micrófono Animado
              GestureDetector(
                onTap: _toggleEscucha,
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 300),
                  width: _isListening ? 90 : 80,
                  height: _isListening ? 90 : 80,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: _isListening ? Colors.redAccent : Colors.tealAccent,
                    boxShadow: [
                      BoxShadow(
                        color: _isListening 
                            ? Colors.redAccent.withOpacity(0.6) 
                            : Colors.tealAccent.withOpacity(0.6),
                        blurRadius: 20,
                        spreadRadius: 5,
                      )
                    ],
                  ),
                  child: Icon(
                    _isListening ? Icons.stop : Icons.mic,
                    color: Colors.black87,
                    size: 40,
                  ),
                ),
              ),
              const SizedBox(height: 60),
            ],
          ),
        ),
      ),
    );
  }
}
