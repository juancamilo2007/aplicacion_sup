import 'package:aplicacion_sup/core/ai/ai_models.dart';
import 'package:aplicacion_sup/core/tools/tool_models.dart';

enum LlmErrorType {
  missingApiKey,
  networkError,
  unauthorized,
  rateLimited,
  apiError,
}

class LlmException implements Exception {
  final LlmErrorType type;
  final String message;

  const LlmException(this.type, this.message);

  @override
  String toString() => 'LlmException($type): $message';
}

/// Contrato abstracto para cualquier proveedor de modelo de lenguaje.
/// Permite cambiar entre Gemini, OpenAI o un modelo local sin reescribir LIS.
abstract class LlmProvider {
  Future<String> generateReply({
    required String systemPrompt,
    required List<ChatMessage> history,
    required String userMessage,
  });

  Future<LlmTurnOutput> generateWithTools({
    required String systemPrompt,
    required List<ChatMessage> history,
    required String userMessage,
    List<ToolDefinition> tools = const [],
    List<ToolInteractionTurn> toolTurns = const [],
  });
}
