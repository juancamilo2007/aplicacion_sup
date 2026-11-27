import 'package:flutter/foundation.dart';

import 'package:aplicacion_sup/core/ai/ai_models.dart';
import 'package:aplicacion_sup/core/ai/llm_provider.dart';
import 'package:aplicacion_sup/core/providers/user_provider.dart';
import 'package:aplicacion_sup/core/tools/tool_models.dart';
import 'package:aplicacion_sup/core/tools/tool_registry.dart';
import 'package:aplicacion_sup/features/voice/command_router.dart';

class HybridBrain {
  static const int _maxHistoryMessages = 12;
  static const int _maxToolRounds = 4;

  final LlmProvider _llmProvider;
  final ToolRegistry _toolRegistry;

  const HybridBrain(this._llmProvider, this._toolRegistry);

  /// Procesa una entrada del usuario combinando Fast-Path local y LLM con herramientas controladas.
  Future<BrainReply> processTurn({
    required String userMessage,
    required UserProfile? profile,
    required List<ChatMessage> history,
  }) async {
    final cleanInput = userMessage.trim();
    if (cleanInput.isEmpty) {
      return const BrainReply(
        text: 'No alcancé a escuchar ningún mensaje.',
        source: ReplySource.offlineFallback,
      );
    }

    // 1. Fast-Path local: comandos directos sin gastar tokens ni depender de red.
    final localActionReply = await CommandRouter.tryHandleAction(cleanInput);
    if (localActionReply != null) {
      return BrainReply(
        text: localActionReply,
        source: ReplySource.localAction,
      );
    }

    // 2. Cerebro LLM con Tool Calling controlado.
    final recentHistory = history.length > _maxHistoryMessages
        ? history.sublist(history.length - _maxHistoryMessages)
        : history;
    final systemPrompt = _buildSystemPrompt(profile);
    final availableTools = _toolRegistry.definitions;
    final toolTurns = <ToolInteractionTurn>[];
    String? lastExecutedTool;

    try {
      for (var round = 0; round < _maxToolRounds; round++) {
        final turnOutput = await _llmProvider.generateWithTools(
          systemPrompt: systemPrompt,
          history: recentHistory,
          userMessage: cleanInput,
          tools: availableTools,
          toolTurns: toolTurns,
        );

        if (!turnOutput.hasToolCalls) {
          final replyText = (turnOutput.text ?? '').trim();
          return BrainReply(
            text: replyText.isNotEmpty
                ? replyText
                : 'Listo, he procesado tu solicitud.',
            source: lastExecutedTool != null
                ? ReplySource.toolAction
                : ReplySource.remoteLlm,
            toolName: lastExecutedTool,
          );
        }

        // Evaluamos si alguna herramienta solicitada requiere confirmación del usuario.
        final responses = <ToolResponseEntry>[];
        for (final call in turnOutput.toolCalls) {
          final tool = _toolRegistry.find(call.name);
          if (tool != null && tool.requiresConfirmation) {
            final validationError = tool.validate?.call(call.arguments);
            if (validationError == null) {
              final prompt = tool.buildConfirmationPrompt(call.arguments);
              return BrainReply(
                text: prompt,
                source: ReplySource.toolAction,
                toolName: call.name,
                pendingConfirmation: PendingToolConfirmation(
                  request: call,
                  confirmationPrompt: prompt,
                ),
              );
            }
            // Si faltan datos válidos, devolvemos el error al LLM para que pregunte.
            responses.add(
              ToolResponseEntry(
                toolName: call.name,
                result: ToolExecutionResult(success: false, message: validationError),
              ),
            );
            continue;
          }

          final result = await _toolRegistry.execute(call.name, call.arguments);
          lastExecutedTool = call.name;
          responses.add(ToolResponseEntry(toolName: call.name, result: result));
        }

        toolTurns.add(
          ToolInteractionTurn(
            rawModelParts: turnOutput.rawModelParts,
            responses: responses,
          ),
        );
      }

      return BrainReply(
        text: 'Completé los pasos iniciales, pero la tarea tomó demasiados ciclos.',
        source: ReplySource.toolAction,
        toolName: lastExecutedTool,
      );
    } on LlmException catch (e) {
      debugPrint('HybridBrain fallback (${e.type}): ${e.message}');
      final localChat =
          CommandRouter.tryHandleConversationalFallback(cleanInput, profile);
      if (localChat != null) {
        return BrainReply(
          text: localChat,
          source: ReplySource.offlineFallback,
          errorNote: e.message,
        );
      }

      return BrainReply(
        text: _buildOfflineMessage(e),
        source: ReplySource.offlineFallback,
        errorNote: e.message,
      );
    }
  }

  Future<BrainReply> resolvePendingConfirmation({
    required PendingToolConfirmation pending,
    required bool approved,
  }) async {
    if (!approved) {
      return BrainReply(
        text: 'De acuerdo, cancelé la acción.',
        source: ReplySource.toolAction,
        toolName: pending.request.name,
      );
    }

    final result = await _toolRegistry.execute(
      pending.request.name,
      pending.request.arguments,
    );
    return BrainReply(
      text: result.message,
      source: ReplySource.toolAction,
      toolName: pending.request.name,
    );
  }

  String _buildSystemPrompt(UserProfile? profile) {
    final nombre = profile?.nombre ?? 'usuario';
    final edad = profile?.edad;
    final preferencias = profile?.preferencias.trim() ?? '';

    final buffer = StringBuffer()
      ..writeln('Eres LIS, un asistente personal inteligente para Android.')
      ..writeln('Identidad y estilo:')
      ..writeln('- Hablas en español de forma natural, cercana y clara.')
      ..writeln('- Tus respuestas serán leídas en voz alta (TTS): sé concisa (idealmente 1 a 3 frases), evita Markdown complejo, listas largas o símbolos innecesarios.')
      ..writeln('- Mantén coherencia con el historial reciente de la conversación.')
      ..writeln('- Si la petición es ambigua o falta un dato (como la hora exacta de una alarma, el contacto o el mensaje), haz una pregunta breve antes de actuar.')
      ..writeln('- Dispones de herramientas controladas para abrir apps, buscar en YouTube/Spotify, configurar alarmas, leer notificaciones de WhatsApp, ajustar brillo, activar silencio, buscar contactos y enviar WhatsApp.')
      ..writeln('- Nunca afirmes que ejecutaste una acción del teléfono si no llamaste primero a la herramienta correspondiente y recibiste su resultado.')
      ..writeln()
      ..writeln('Perfil del usuario:')
      ..writeln('- Nombre: $nombre');

    if (edad != null) {
      buffer.writeln('- Edad: $edad');
    }
    if (preferencias.isNotEmpty) {
      buffer.writeln('- Preferencias declaradas: $preferencias');
    }

    return buffer.toString().trim();
  }

  String _buildOfflineMessage(LlmException error) {
    switch (error.type) {
      case LlmErrorType.missingApiKey:
        return 'Aún falta configurar GEMINI_API_KEY en el archivo .env para usar mi cerebro de IA. Mientras tanto, puedo ejecutar comandos locales como YouTube, Spotify, brillo o WhatsApp.';
      case LlmErrorType.unauthorized:
        return 'La clave de Gemini no es válida o no tiene acceso. Revisa GEMINI_API_KEY en el archivo .env.';
      case LlmErrorType.rateLimited:
        return 'Alcancé el límite temporal de consultas de Gemini. Intenta de nuevo en unos segundos o usa un comando directo.';
      case LlmErrorType.networkError:
        return 'No tengo conexión a internet en este momento, así que estoy en modo local. Puedo ayudarte con comandos directos como YouTube, Spotify, alarma, brillo o WhatsApp.';
      case LlmErrorType.apiError:
        return 'Tuve un problema consultando el modelo de lenguaje. Puedo seguir ejecutando comandos locales mientras se resuelve.';
    }
  }
}
