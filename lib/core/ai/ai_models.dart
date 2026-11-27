import 'package:aplicacion_sup/core/tools/tool_models.dart';

enum ChatRole { user, model }

enum ReplySource { localAction, toolAction, remoteLlm, offlineFallback }

class ChatMessage {
  final ChatRole role;
  final String text;
  final DateTime timestamp;
  final ReplySource? source;
  final String? toolName;

  const ChatMessage({
    required this.role,
    required this.text,
    required this.timestamp,
    this.source,
    this.toolName,
  });
}

class LlmTurnOutput {
  final String? text;
  final List<ToolCallRequest> toolCalls;
  final List<Map<String, dynamic>> rawModelParts;

  const LlmTurnOutput({
    this.text,
    this.toolCalls = const [],
    this.rawModelParts = const [],
  });

  bool get hasToolCalls => toolCalls.isNotEmpty;
}

class PendingToolConfirmation {
  final ToolCallRequest request;
  final String confirmationPrompt;

  const PendingToolConfirmation({
    required this.request,
    required this.confirmationPrompt,
  });
}

class BrainReply {
  final String text;
  final ReplySource source;
  final String? toolName;
  final String? errorNote;
  final PendingToolConfirmation? pendingConfirmation;

  const BrainReply({
    required this.text,
    required this.source,
    this.toolName,
    this.errorNote,
    this.pendingConfirmation,
  });

  bool get usedRemoteLlm =>
      source == ReplySource.remoteLlm || source == ReplySource.toolAction;
}
