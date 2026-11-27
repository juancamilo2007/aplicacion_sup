import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:aplicacion_sup/core/ai/ai_models.dart';
import 'package:aplicacion_sup/core/ai/brain_provider.dart';
import 'package:aplicacion_sup/core/providers/user_provider.dart';
import 'package:aplicacion_sup/features/onboarding/onboarding_screen.dart';
import 'package:aplicacion_sup/features/voice/voice_service.dart';

class AssistantScreen extends ConsumerStatefulWidget {
  const AssistantScreen({super.key});

  @override
  ConsumerState<AssistantScreen> createState() => _AssistantScreenState();
}

class _AssistantScreenState extends ConsumerState<AssistantScreen> {
  final VoiceService _voiceService = VoiceService();
  final TextEditingController _textController = TextEditingController();
  final ScrollController _scrollController = ScrollController();

  String _textoEscuchadoParcial = '';
  bool _isListening = false;

  @override
  void initState() {
    super.initState();
    _voiceService.init();
  }

  @override
  void dispose() {
    _textController.dispose();
    _scrollController.dispose();
    super.dispose();
  }

  Future<void> _toggleEscucha() async {
    if (_isListening) {
      await _voiceService.stopListening();
      if (!mounted) return;
      final captured = _textoEscuchadoParcial.trim();
      setState(() {
        _isListening = false;
        _textoEscuchadoParcial = '';
      });
      if (captured.isNotEmpty) {
        await _enviarMensaje(captured);
      }
    } else {
      setState(() {
        _isListening = true;
        _textoEscuchadoParcial = '';
      });

      await _voiceService.listen(
        onResult: (textoResultante) {
          if (!mounted) return;
          setState(() {
            _textoEscuchadoParcial = textoResultante;
          });
        },
        onListeningStopped: () {
          if (!mounted || !_isListening) return;
          final captured = _textoEscuchadoParcial.trim();
          setState(() {
            _isListening = false;
            _textoEscuchadoParcial = '';
          });
          if (captured.isNotEmpty) {
            _enviarMensaje(captured);
          }
        },
      );
    }
  }

  Future<void> _enviarDesdeTexto() async {
    final text = _textController.text.trim();
    if (text.isEmpty) return;
    _textController.clear();
    await _enviarMensaje(text);
  }

  Future<void> _enviarMensaje(String mensaje) async {
    _scrollToBottom();
    final reply = await ref.read(brainProvider.notifier).sendMessage(mensaje);
    if (!mounted) return;
    _scrollToBottom();
    await _voiceService.speak(reply.text);
  }

  Future<void> _confirmarAccion(bool approved) async {
    final notifier = ref.read(brainProvider.notifier);
    final reply = approved
        ? await notifier.confirmPendingTool()
        : await notifier.cancelPendingTool();
    if (!mounted) return;
    _scrollToBottom();
    await _voiceService.speak(reply.text);
  }

  void _scrollToBottom() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!_scrollController.hasClients) return;
      _scrollController.animateTo(
        _scrollController.position.maxScrollExtent,
        duration: const Duration(milliseconds: 250),
        curve: Curves.easeOut,
      );
    });
  }

  @override
  Widget build(BuildContext context) {
    final userProfile = ref.watch(userProvider);
    final brainState = ref.watch(brainProvider);
    final nombre = userProfile?.nombre ?? 'Invitado';
    final pending = brainState.pendingConfirmation;

    return Scaffold(
      body: Container(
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
              // Barra superior
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                child: Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            '¡Hola, $nombre!',
                            style: const TextStyle(
                              fontSize: 22,
                              fontWeight: FontWeight.bold,
                              color: Colors.white,
                            ),
                          ),
                          Text(
                            brainState.isThinking
                                ? 'Lis está pensando...'
                                : (pending != null
                                    ? 'Esperando confirmación'
                                    : 'Lis en línea'),
                            style: TextStyle(
                              color: (brainState.isThinking || pending != null)
                                  ? Colors.amberAccent
                                  : Colors.tealAccent,
                              fontSize: 13,
                            ),
                          ),
                        ],
                      ),
                    ),
                    IconButton(
                      tooltip: 'Limpiar conversación',
                      icon: const Icon(Icons.delete_sweep_outlined, color: Colors.white70),
                      onPressed: () {
                        ref.read(brainProvider.notifier).clearConversation();
                      },
                    ),
                    IconButton(
                      tooltip: 'Editar perfil',
                      icon: const Icon(Icons.person_outline, color: Colors.white70),
                      onPressed: () {
                        Navigator.of(context).push(
                          MaterialPageRoute(
                            builder: (context) => const OnboardingScreen(isEditing: true),
                          ),
                        );
                      },
                    ),
                  ],
                ),
              ),

              // Área de conversación multi-turno
              Expanded(
                child: brainState.messages.isEmpty && !_isListening
                    ? Center(
                        child: Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 28),
                          child: Container(
                            padding: const EdgeInsets.all(24),
                            decoration: BoxDecoration(
                              color: Colors.white.withValues(alpha: 0.05),
                              borderRadius: BorderRadius.circular(24),
                              border: Border.all(
                                color: Colors.white.withValues(alpha: 0.1),
                              ),
                            ),
                            child: const Text(
                              'Toca el micrófono o escribe abajo para conversar con Lis o pedirle acciones del teléfono.',
                              textAlign: TextAlign.center,
                              style: TextStyle(
                                fontSize: 17,
                                color: Colors.white70,
                              ),
                            ),
                          ),
                        ),
                      )
                    : ListView.builder(
                        controller: _scrollController,
                        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                        itemCount: brainState.messages.length + (_isListening ? 1 : 0),
                        itemBuilder: (context, index) {
                          if (_isListening && index == brainState.messages.length) {
                            return _MessageBubble(
                              text: _textoEscuchadoParcial.isEmpty
                                  ? 'Escuchando...'
                                  : _textoEscuchadoParcial,
                              isUser: true,
                              isPartial: true,
                            );
                          }
                          final msg = brainState.messages[index];
                          return _MessageBubble(
                            text: msg.text,
                            isUser: msg.role == ChatRole.user,
                            source: msg.source,
                            toolName: msg.toolName,
                          );
                        },
                      ),
              ),

              // Tarjeta de confirmación para acciones sensibles
              if (pending != null && !brainState.isThinking)
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 4, 16, 4),
                  child: Container(
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                      color: Colors.amberAccent.withValues(alpha: 0.12),
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(
                        color: Colors.amberAccent.withValues(alpha: 0.45),
                      ),
                    ),
                    child: Row(
                      children: [
                        const Icon(Icons.shield_outlined, color: Colors.amberAccent),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Text(
                            'Acción: ${pending.request.name}',
                            style: const TextStyle(
                              color: Colors.white,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                        TextButton(
                          onPressed: () => _confirmarAccion(false),
                          child: const Text(
                            'Cancelar',
                            style: TextStyle(color: Colors.white70),
                          ),
                        ),
                        const SizedBox(width: 4),
                        ElevatedButton(
                          onPressed: () => _confirmarAccion(true),
                          style: ElevatedButton.styleFrom(
                            backgroundColor: Colors.tealAccent,
                            foregroundColor: Colors.black87,
                          ),
                          child: const Text('Confirmar'),
                        ),
                      ],
                    ),
                  ),
                ),

              // Entrada inferior: campo de texto + botón de micrófono
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
                child: Row(
                  children: [
                    Expanded(
                      child: TextField(
                        controller: _textController,
                        enabled: !brainState.isThinking,
                        style: const TextStyle(color: Colors.white),
                        textInputAction: TextInputAction.send,
                        onSubmitted: (_) => _enviarDesdeTexto(),
                        decoration: InputDecoration(
                          hintText: pending != null
                              ? 'Di "sí" para confirmar o "no"...'
                              : 'Escribe a Lis...',
                          hintStyle: const TextStyle(color: Colors.white54),
                          filled: true,
                          fillColor: Colors.white.withValues(alpha: 0.08),
                          contentPadding: const EdgeInsets.symmetric(
                            horizontal: 16,
                            vertical: 12,
                          ),
                          border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(24),
                            borderSide: BorderSide.none,
                          ),
                          suffixIcon: IconButton(
                            icon: const Icon(Icons.send, color: Colors.tealAccent),
                            onPressed: brainState.isThinking ? null : _enviarDesdeTexto,
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 12),
                    GestureDetector(
                      onTap: brainState.isThinking ? null : _toggleEscucha,
                      child: AnimatedContainer(
                        duration: const Duration(milliseconds: 250),
                        width: _isListening ? 62 : 56,
                        height: _isListening ? 62 : 56,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: _isListening ? Colors.redAccent : Colors.tealAccent,
                          boxShadow: [
                            BoxShadow(
                              color: _isListening
                                  ? Colors.redAccent.withValues(alpha: 0.5)
                                  : Colors.tealAccent.withValues(alpha: 0.5),
                              blurRadius: 14,
                              spreadRadius: 2,
                            ),
                          ],
                        ),
                        child: Icon(
                          _isListening ? Icons.stop : Icons.mic,
                          color: Colors.black87,
                          size: 28,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _MessageBubble extends StatelessWidget {
  final String text;
  final bool isUser;
  final ReplySource? source;
  final String? toolName;
  final bool isPartial;

  const _MessageBubble({
    required this.text,
    required this.isUser,
    this.source,
    this.toolName,
    this.isPartial = false,
  });

  String? _badgeLabel() {
    switch (source) {
      case ReplySource.remoteLlm:
        return 'IA';
      case ReplySource.toolAction:
        return toolName != null ? 'Herramienta · $toolName' : 'Herramienta';
      case ReplySource.localAction:
        return 'Comando';
      case ReplySource.offlineFallback:
        return 'Offline';
      case null:
        return null;
    }
  }

  @override
  Widget build(BuildContext context) {
    final badge = isUser ? null : _badgeLabel();
    return Align(
      alignment: isUser ? Alignment.centerRight : Alignment.centerLeft,
      child: Container(
        margin: const EdgeInsets.symmetric(vertical: 6),
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
        constraints: BoxConstraints(
          maxWidth: MediaQuery.of(context).size.width * 0.78,
        ),
        decoration: BoxDecoration(
          color: isUser
              ? Colors.tealAccent.withValues(alpha: isPartial ? 0.12 : 0.2)
              : Colors.white.withValues(alpha: 0.08),
          borderRadius: BorderRadius.circular(18),
          border: Border.all(
            color: isUser
                ? Colors.tealAccent.withValues(alpha: 0.4)
                : Colors.white.withValues(alpha: 0.12),
          ),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (badge != null)
              Padding(
                padding: const EdgeInsets.only(bottom: 4),
                child: Text(
                  badge,
                  style: const TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.bold,
                    color: Colors.tealAccent,
                  ),
                ),
              ),
            Text(
              text,
              style: TextStyle(
                fontSize: 16,
                color: Colors.white,
                fontStyle: isPartial ? FontStyle.italic : FontStyle.normal,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
