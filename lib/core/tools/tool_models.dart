class ToolExecutionResult {
  final bool success;
  final String message;
  final Map<String, dynamic> data;

  const ToolExecutionResult({
    required this.success,
    required this.message,
    this.data = const {},
  });

  Map<String, dynamic> toResponsePayload() => {
        'success': success,
        'message': message,
        if (data.isNotEmpty) 'data': data,
      };
}

class ToolCallRequest {
  final String name;
  final Map<String, dynamic> arguments;

  const ToolCallRequest({
    required this.name,
    required this.arguments,
  });
}

typedef ToolValidator = String? Function(Map<String, dynamic> args);
typedef ToolExecutorFn = Future<ToolExecutionResult> Function(Map<String, dynamic> args);
typedef ToolConfirmationPromptBuilder = String Function(Map<String, dynamic> args);

class ToolDefinition {
  final String name;
  final String description;
  final Map<String, dynamic> parametersSchema;
  final bool requiresConfirmation;
  final ToolValidator? validate;
  final ToolConfirmationPromptBuilder? confirmationPromptBuilder;
  final ToolExecutorFn execute;

  const ToolDefinition({
    required this.name,
    required this.description,
    required this.parametersSchema,
    required this.execute,
    this.requiresConfirmation = false,
    this.validate,
    this.confirmationPromptBuilder,
  });

  String buildConfirmationPrompt(Map<String, dynamic> args) {
    if (confirmationPromptBuilder != null) {
      return confirmationPromptBuilder!(args);
    }
    return '¿Confirmas que ejecute la acción $name?';
  }
}

class ToolResponseEntry {
  final String toolName;
  final ToolExecutionResult result;

  const ToolResponseEntry({
    required this.toolName,
    required this.result,
  });
}

/// Representa un paso intermedio del bucle de herramientas para reenviar al LLM
/// preservando las partes crudas del modelo (incluyendo thoughtSignature).
class ToolInteractionTurn {
  final List<Map<String, dynamic>> rawModelParts;
  final List<ToolResponseEntry> responses;

  const ToolInteractionTurn({
    required this.rawModelParts,
    required this.responses,
  });
}
