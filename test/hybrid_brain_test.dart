import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:aplicacion_sup/core/ai/ai_models.dart';
import 'package:aplicacion_sup/core/ai/brain_provider.dart';
import 'package:aplicacion_sup/core/ai/llm_provider.dart';
import 'package:aplicacion_sup/core/providers/user_provider.dart';
import 'package:aplicacion_sup/core/tools/tool_models.dart';
import 'package:aplicacion_sup/core/tools/tool_registry.dart';

class _FakeLlmProvider implements LlmProvider {
  String? lastSystemPrompt;
  List<ChatMessage> lastHistory = const [];
  String? lastUserMessage;
  List<ToolDefinition> lastTools = const [];
  List<ToolInteractionTurn> lastToolTurns = const [];
  LlmException? errorToThrow;
  String replyToReturn = 'Respuesta simulada de Lis.';
  List<LlmTurnOutput> scriptedOutputs = [];
  int _callCount = 0;

  @override
  Future<String> generateReply({
    required String systemPrompt,
    required List<ChatMessage> history,
    required String userMessage,
  }) async {
    final out = await generateWithTools(
      systemPrompt: systemPrompt,
      history: history,
      userMessage: userMessage,
    );
    return out.text ?? replyToReturn;
  }

  @override
  Future<LlmTurnOutput> generateWithTools({
    required String systemPrompt,
    required List<ChatMessage> history,
    required String userMessage,
    List<ToolDefinition> tools = const [],
    List<ToolInteractionTurn> toolTurns = const [],
  }) async {
    lastSystemPrompt = systemPrompt;
    lastHistory = List<ChatMessage>.from(history);
    lastUserMessage = userMessage;
    lastTools = List<ToolDefinition>.from(tools);
    lastToolTurns = List<ToolInteractionTurn>.from(toolTurns);

    if (errorToThrow != null) {
      throw errorToThrow!;
    }
    if (scriptedOutputs.isNotEmpty && _callCount < scriptedOutputs.length) {
      return scriptedOutputs[_callCount++];
    }
    return LlmTurnOutput(text: replyToReturn);
  }
}

Future<ProviderContainer> _createTestContainer(
  _FakeLlmProvider fakeLlm, {
  ToolRegistry? registry,
}) async {
  SharedPreferences.setMockInitialValues({
    'user_nombre': 'Carlos',
    'user_edad': 24,
    'user_preferencias': 'Respuestas directas',
  });
  final prefs = await SharedPreferences.getInstance();
  return ProviderContainer(
    overrides: [
      sharedPreferencesProvider.overrideWithValue(prefs),
      llmProvider.overrideWithValue(fakeLlm),
      if (registry != null) toolRegistryProvider.overrideWithValue(registry),
    ],
  );
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('Fast-path local command bypasses remote LLM', () async {
    final fakeLlm = _FakeLlmProvider();
    final container = await _createTestContainer(fakeLlm);
    addTearDown(container.dispose);

    final reply = await container
        .read(brainProvider.notifier)
        .sendMessage('Sube el brillo al máximo');

    expect(reply.source, ReplySource.localAction);
    expect(fakeLlm.lastUserMessage, isNull);
  });

  test('Remote LLM receives user profile and multi-turn conversation history', () async {
    final fakeLlm = _FakeLlmProvider()
      ..replyToReturn = '¿Qué género prefieres escuchar hoy?';
    final container = await _createTestContainer(fakeLlm);
    addTearDown(container.dispose);

    final notifier = container.read(brainProvider.notifier);

    final firstReply = await notifier.sendMessage('Lis, estoy aburrido, ponme música');
    expect(firstReply.source, ReplySource.remoteLlm);
    expect(fakeLlm.lastSystemPrompt, contains('Nombre: Carlos'));
    expect(fakeLlm.lastSystemPrompt, contains('Respuestas directas'));
    expect(fakeLlm.lastHistory, isEmpty);
    expect(fakeLlm.lastTools, isNotEmpty);

    fakeLlm.replyToReturn = 'Buena elección, el rock levanta el ánimo.';
    final secondReply = await notifier.sendMessage('Algo de rock');
    expect(secondReply.source, ReplySource.remoteLlm);
    expect(fakeLlm.lastHistory.length, 2);
    expect(fakeLlm.lastHistory[0].role, ChatRole.user);
    expect(fakeLlm.lastHistory[0].text, 'Lis, estoy aburrido, ponme música');
    expect(fakeLlm.lastHistory[1].role, ChatRole.model);
    expect(fakeLlm.lastHistory[1].text, '¿Qué género prefieres escuchar hoy?');
  });

  test('LLM tool loop executes tool and preserves thoughtSignature across turns', () async {
    var executedHour = -1;
    var executedMinute = -1;
    final registry = ToolRegistry([
      ToolDefinition(
        name: 'set_alarm',
        description: 'Configura alarma',
        parametersSchema: const {'type': 'OBJECT', 'properties': {}},
        execute: (args) async {
          executedHour = args['hour'] as int;
          executedMinute = args['minute'] as int;
          return const ToolExecutionResult(
            success: true,
            message: 'Alarma configurada para las 06:30.',
          );
        },
      ),
    ]);

    final fakeLlm = _FakeLlmProvider()
      ..scriptedOutputs = [
        const LlmTurnOutput(
          toolCalls: [
            ToolCallRequest(
              name: 'set_alarm',
              arguments: {'hour': 6, 'minute': 30},
            ),
          ],
          rawModelParts: [
            {
              'thoughtSignature': 'sig_opaque_123',
              'functionCall': {
                'name': 'set_alarm',
                'args': {'hour': 6, 'minute': 30},
              },
            },
          ],
        ),
        const LlmTurnOutput(text: 'Listo Carlos, dejé tu alarma a las 6:30.'),
      ];

    final container = await _createTestContainer(fakeLlm, registry: registry);
    addTearDown(container.dispose);

    final reply = await container
        .read(brainProvider.notifier)
        .sendMessage('Despiértame mañana a las 6 y media');

    expect(executedHour, 6);
    expect(executedMinute, 30);
    expect(reply.source, ReplySource.toolAction);
    expect(reply.toolName, 'set_alarm');
    expect(reply.text, 'Listo Carlos, dejé tu alarma a las 6:30.');
    expect(fakeLlm.lastToolTurns.length, 1);
    expect(fakeLlm.lastToolTurns.first.rawModelParts.first['thoughtSignature'], 'sig_opaque_123');
    expect(fakeLlm.lastToolTurns.first.responses.first.result.success, isTrue);
  });

  test('Sensitive tools pause for confirmation and execute only when confirmed', () async {
    var sentCount = 0;
    final registry = ToolRegistry([
      ToolDefinition(
        name: 'send_whatsapp_message',
        description: 'Envía WhatsApp',
        requiresConfirmation: true,
        parametersSchema: const {'type': 'OBJECT', 'properties': {}},
        confirmationPromptBuilder: (args) =>
            '¿Confirmas enviar a ${args['contact_name']}: ${args['messages']}?',
        execute: (args) async {
          sentCount++;
          return const ToolExecutionResult(
            success: true,
            message: 'WhatsApp enviado.',
          );
        },
      ),
    ]);

    final fakeLlm = _FakeLlmProvider()
      ..scriptedOutputs = [
        const LlmTurnOutput(
          toolCalls: [
            ToolCallRequest(
              name: 'send_whatsapp_message',
              arguments: {
                'contact_name': 'Julián',
                'messages': ['arroz'],
              },
            ),
          ],
        ),
      ];

    final container = await _createTestContainer(fakeLlm, registry: registry);
    addTearDown(container.dispose);

    final notifier = container.read(brainProvider.notifier);
    final promptReply = await notifier.sendMessage('Avísale a Julián que lleve arroz');

    expect(sentCount, 0);
    expect(promptReply.pendingConfirmation, isNotNull);
    expect(container.read(brainProvider).pendingConfirmation, isNotNull);

    // Usuario cancela primero
    final cancelReply = await notifier.sendMessage('no');
    expect(sentCount, 0);
    expect(cancelReply.text, contains('cancelé'));
    expect(container.read(brainProvider).pendingConfirmation, isNull);

    // Nuevo intento y usuario confirma por voz ("sí")
    fakeLlm.scriptedOutputs = [
      const LlmTurnOutput(
        toolCalls: [
          ToolCallRequest(
            name: 'send_whatsapp_message',
            arguments: {
              'contact_name': 'Julián',
              'messages': ['arroz'],
            },
          ),
        ],
      ),
    ];
    // Reiniciamos fakeLlm para la nueva secuencia
    final fakeLlm2 = _FakeLlmProvider()
      ..scriptedOutputs = [
        const LlmTurnOutput(
          toolCalls: [
            ToolCallRequest(
              name: 'send_whatsapp_message',
              arguments: {
                'contact_name': 'Julián',
                'messages': ['arroz'],
              },
            ),
          ],
        ),
      ];
    final container2 = await _createTestContainer(fakeLlm2, registry: registry);
    addTearDown(container2.dispose);
    final notifier2 = container2.read(brainProvider.notifier);

    await notifier2.sendMessage('Avísale a Julián que lleve arroz');
    final confirmReply = await notifier2.sendMessage('sí');
    expect(sentCount, 1);
    expect(confirmReply.text, 'WhatsApp enviado.');
    expect(container2.read(brainProvider).pendingConfirmation, isNull);
  });

  test('ToolRegistry validates arguments and blocks unknown tools', () async {
    final registry = ToolRegistry.standard();

    final unknown = await registry.execute('delete_all_files', {});
    expect(unknown.success, isFalse);

    final badBrightness = await registry.execute('change_brightness', {'level': 150});
    expect(badBrightness.success, isFalse);
    expect(badBrightness.message, contains('0 y 100'));

    final badAlarm = await registry.execute('set_alarm', {'hour': 25, 'minute': 0});
    expect(badAlarm.success, isFalse);
    expect(badAlarm.message, contains('0 y 23'));
  });

  test('Offline fallback handles greetings locally when network fails', () async {
    final fakeLlm = _FakeLlmProvider()
      ..errorToThrow = const LlmException(LlmErrorType.networkError, 'Sin red');
    final container = await _createTestContainer(fakeLlm);
    addTearDown(container.dispose);

    final notifier = container.read(brainProvider.notifier);

    final greetingReply = await notifier.sendMessage('Hola Lis');
    expect(greetingReply.source, ReplySource.offlineFallback);
    expect(greetingReply.text, contains('Carlos'));

    final unknownReply = await notifier.sendMessage('Explícame la física cuántica');
    expect(unknownReply.source, ReplySource.offlineFallback);
    expect(unknownReply.text, contains('No tengo conexión a internet'));
  });
}
