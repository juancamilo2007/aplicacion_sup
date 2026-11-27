import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:aplicacion_sup/core/ai/ai_models.dart';
import 'package:aplicacion_sup/core/ai/gemini_llm_provider.dart';
import 'package:aplicacion_sup/core/ai/hybrid_brain.dart';
import 'package:aplicacion_sup/core/ai/llm_provider.dart';
import 'package:aplicacion_sup/core/providers/user_provider.dart';
import 'package:aplicacion_sup/core/tools/tool_registry.dart';

class BrainState {
  final List<ChatMessage> messages;
  final bool isThinking;
  final String? statusNote;
  final PendingToolConfirmation? pendingConfirmation;

  const BrainState({
    this.messages = const [],
    this.isThinking = false,
    this.statusNote,
    this.pendingConfirmation,
  });

  BrainState copyWith({
    List<ChatMessage>? messages,
    bool? isThinking,
    String? statusNote,
    bool clearStatusNote = false,
    PendingToolConfirmation? pendingConfirmation,
    bool clearPendingConfirmation = false,
  }) {
    return BrainState(
      messages: messages ?? this.messages,
      isThinking: isThinking ?? this.isThinking,
      statusNote: clearStatusNote ? null : (statusNote ?? this.statusNote),
      pendingConfirmation: clearPendingConfirmation
          ? null
          : (pendingConfirmation ?? this.pendingConfirmation),
    );
  }
}

final llmProvider = Provider<LlmProvider>((ref) {
  return GeminiLlmProvider();
});

final toolRegistryProvider = Provider<ToolRegistry>((ref) {
  return ToolRegistry.standard();
});

final hybridBrainProvider = Provider<HybridBrain>((ref) {
  return HybridBrain(
    ref.watch(llmProvider),
    ref.watch(toolRegistryProvider),
  );
});

class BrainNotifier extends Notifier<BrainState> {
  static final _affirmativeRegex = RegExp(
    r'^(sí|si|claro|confirma|confirmar|dale|hazlo|envíalo|envialo|ok|okay|por favor|aceptar|haz eso)[\s.!]*$',
    caseSensitive: false,
  );
  static final _negativeRegex = RegExp(
    r'^(no|cancela|cancelar|olvídalo|olvidalo|detente|mejor no)[\s.!]*$',
    caseSensitive: false,
  );

  @override
  BrainState build() => const BrainState();

  Future<BrainReply> sendMessage(String rawInput) async {
    final input = rawInput.trim();
    if (input.isEmpty) {
      return const BrainReply(
        text: 'No alcancé a escuchar ningún mensaje.',
        source: ReplySource.offlineFallback,
      );
    }

    // Si había una confirmación pendiente y el usuario respondió por voz/texto:
    final pending = state.pendingConfirmation;
    if (pending != null) {
      if (_affirmativeRegex.hasMatch(input)) {
        return _resolveConfirmationWithUserTurn(input, pending, approved: true);
      }
      if (_negativeRegex.hasMatch(input)) {
        return _resolveConfirmationWithUserTurn(input, pending, approved: false);
      }
    }

    final historyBeforeTurn = List<ChatMessage>.from(state.messages);
    final userMsg = ChatMessage(
      role: ChatRole.user,
      text: input,
      timestamp: DateTime.now(),
    );

    state = state.copyWith(
      messages: [...historyBeforeTurn, userMsg],
      isThinking: true,
      clearStatusNote: true,
      clearPendingConfirmation: true,
    );

    final brain = ref.read(hybridBrainProvider);
    final profile = ref.read(userProvider);

    final reply = await brain.processTurn(
      userMessage: input,
      profile: profile,
      history: historyBeforeTurn,
    );

    final assistantMsg = ChatMessage(
      role: ChatRole.model,
      text: reply.text,
      timestamp: DateTime.now(),
      source: reply.source,
      toolName: reply.toolName,
    );

    state = state.copyWith(
      messages: [...state.messages, assistantMsg],
      isThinking: false,
      statusNote: reply.errorNote,
      clearStatusNote: reply.errorNote == null,
      pendingConfirmation: reply.pendingConfirmation,
      clearPendingConfirmation: reply.pendingConfirmation == null,
    );

    return reply;
  }

  Future<BrainReply> confirmPendingTool() async {
    final pending = state.pendingConfirmation;
    if (pending == null) {
      return const BrainReply(
        text: 'No hay ninguna acción pendiente por confirmar.',
        source: ReplySource.offlineFallback,
      );
    }
    return _resolveConfirmation(pending, approved: true);
  }

  Future<BrainReply> cancelPendingTool() async {
    final pending = state.pendingConfirmation;
    if (pending == null) {
      return const BrainReply(
        text: 'No hay ninguna acción pendiente por cancelar.',
        source: ReplySource.offlineFallback,
      );
    }
    return _resolveConfirmation(pending, approved: false);
  }

  Future<BrainReply> _resolveConfirmationWithUserTurn(
    String userText,
    PendingToolConfirmation pending, {
    required bool approved,
  }) async {
    final userMsg = ChatMessage(
      role: ChatRole.user,
      text: userText,
      timestamp: DateTime.now(),
    );
    state = state.copyWith(messages: [...state.messages, userMsg]);
    return _resolveConfirmation(pending, approved: approved);
  }

  Future<BrainReply> _resolveConfirmation(
    PendingToolConfirmation pending, {
    required bool approved,
  }) async {
    state = state.copyWith(
      isThinking: true,
      clearPendingConfirmation: true,
    );

    final brain = ref.read(hybridBrainProvider);
    final reply = await brain.resolvePendingConfirmation(
      pending: pending,
      approved: approved,
    );

    final assistantMsg = ChatMessage(
      role: ChatRole.model,
      text: reply.text,
      timestamp: DateTime.now(),
      source: reply.source,
      toolName: reply.toolName,
    );

    state = state.copyWith(
      messages: [...state.messages, assistantMsg],
      isThinking: false,
    );
    return reply;
  }

  void clearConversation() {
    state = const BrainState();
  }
}

final brainProvider = NotifierProvider<BrainNotifier, BrainState>(() {
  return BrainNotifier();
});
