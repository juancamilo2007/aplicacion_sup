import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_dotenv/flutter_dotenv.dart';
import 'package:http/http.dart' as http;

import 'package:aplicacion_sup/core/ai/ai_models.dart';
import 'package:aplicacion_sup/core/ai/llm_provider.dart';
import 'package:aplicacion_sup/core/tools/tool_models.dart';

class GeminiLlmProvider implements LlmProvider {
  static const String _defaultModel = 'gemini-3.8-flash';
  static const String _defineApiKey = String.fromEnvironment('GEMINI_API_KEY');
  static const String _defineModel = String.fromEnvironment('GEMINI_MODEL');
  static const MethodChannel _systemChannel = MethodChannel('com.aplicacion.sup/system');

  final http.Client? _overrideClient;
  late final http.Client _fallbackClient = http.Client();
  final String? _overrideApiKey;
  final String? _overrideModel;
  final Duration _timeout;

  GeminiLlmProvider({
    http.Client? client,
    String? apiKey,
    String? model,
    Duration timeout = const Duration(seconds: 25),
  })  : _overrideClient = client,
        _overrideApiKey = apiKey,
        _overrideModel = model,
        _timeout = timeout;

  String _resolveApiKey() {
    if (_overrideApiKey != null && _overrideApiKey.trim().isNotEmpty) {
      return _overrideApiKey.trim();
    }
    if (_defineApiKey.trim().isNotEmpty) {
      return _defineApiKey.trim();
    }
    if (dotenv.isInitialized) {
      return (dotenv.env['GEMINI_API_KEY'] ?? '').trim();
    }
    return '';
  }

  String _resolveModel() {
    if (_overrideModel != null && _overrideModel.trim().isNotEmpty) {
      return _overrideModel.trim();
    }
    if (_defineModel.trim().isNotEmpty) {
      return _defineModel.trim();
    }
    if (dotenv.isInitialized) {
      final envModel = (dotenv.env['GEMINI_MODEL'] ?? '').trim();
      if (envModel.isNotEmpty) return envModel;
    }
    return _defaultModel;
  }

  @override
  Future<String> generateReply({
    required String systemPrompt,
    required List<ChatMessage> history,
    required String userMessage,
  }) async {
    final output = await generateWithTools(
      systemPrompt: systemPrompt,
      history: history,
      userMessage: userMessage,
    );
    final text = output.text?.trim() ?? '';
    if (text.isEmpty) {
      throw const LlmException(
        LlmErrorType.apiError,
        'No se pudo extraer texto de la respuesta de Gemini.',
      );
    }
    return text;
  }

  @override
  Future<LlmTurnOutput> generateWithTools({
    required String systemPrompt,
    required List<ChatMessage> history,
    required String userMessage,
    List<ToolDefinition> tools = const [],
    List<ToolInteractionTurn> toolTurns = const [],
  }) async {
    final apiKey = _resolveApiKey();
    if (apiKey.isEmpty) {
      throw const LlmException(
        LlmErrorType.missingApiKey,
        'Falta configurar GEMINI_API_KEY.',
      );
    }

    final model = _resolveModel();
    final uri = Uri.parse(
      'https://generativelanguage.googleapis.com/v1beta/models/$model:generateContent',
    );

    final contents = <Map<String, dynamic>>[
      for (final msg in history)
        {
          'role': msg.role == ChatRole.user ? 'user' : 'model',
          'parts': [
            {'text': msg.text},
          ],
        },
      {
        'role': 'user',
        'parts': [
          {'text': userMessage},
        ],
      },
      for (final turn in toolTurns) ...[
        {
          'role': 'model',
          // Preservamos intactas las partes del modelo (incluyendo thoughtSignature)
          'parts': turn.rawModelParts,
        },
        {
          'role': 'user',
          'parts': [
            for (final entry in turn.responses)
              {
                'functionResponse': {
                  'name': entry.toolName,
                  'response': {
                    'output': entry.result.toResponsePayload(),
                  },
                },
              },
          ],
        },
      ],
    ];

    final payload = <String, dynamic>{
      'system_instruction': {
        'parts': [
          {'text': systemPrompt},
        ],
      },
      'contents': contents,
      'generationConfig': {
        'temperature': 0.6,
        'maxOutputTokens': 500,
      },
      if (tools.isNotEmpty)
        'tools': [
          {
            'functionDeclarations': [
              for (final tool in tools)
                {
                  'name': tool.name,
                  'description': tool.description,
                  'parameters': tool.parametersSchema,
                },
            ],
          },
        ],
    };

    final headers = <String, String>{
      'Content-Type': 'application/json',
      'x-goog-api-key': apiKey,
    };
    final encodedBody = jsonEncode(payload);

    try {
      final result = await _performPost(uri, headers, encodedBody);

      if (result.statusCode == 200) {
        return _parseTurnOutput(result.body);
      }

      debugPrint('Gemini API error ${result.statusCode}: ${result.body}');
      if (result.statusCode == 401 || result.statusCode == 403) {
        throw const LlmException(
          LlmErrorType.unauthorized,
          'La clave de Gemini no es válida o no tiene permisos.',
        );
      }
      if (result.statusCode == 429) {
        throw const LlmException(
          LlmErrorType.rateLimited,
          'Se alcanzó el límite temporal de peticiones a Gemini.',
        );
      }
      throw LlmException(
        LlmErrorType.apiError,
        'Error de Gemini (${result.statusCode}).',
      );
    } on LlmException {
      rethrow;
    } on SocketException catch (e) {
      debugPrint('Gemini SocketException: $e');
      throw LlmException(
        LlmErrorType.networkError,
        'Sin conexión a internet (${e.message}).',
      );
    } on TimeoutException catch (e) {
      debugPrint('Gemini TimeoutException: $e');
      throw const LlmException(
        LlmErrorType.networkError,
        'Tiempo de espera agotado al conectar con Gemini.',
      );
    } on http.ClientException catch (e) {
      debugPrint('Gemini ClientException: $e');
      throw LlmException(
        LlmErrorType.networkError,
        'Error de red al conectar con Gemini (${e.message}).',
      );
    } catch (e) {
      debugPrint('Gemini unexpected error: $e');
      throw LlmException(
        LlmErrorType.apiError,
        'Error inesperado consultando Gemini: $e',
      );
    }
  }

  Future<({int statusCode, String body})> _performPost(
    Uri uri,
    Map<String, String> headers,
    String encodedBody,
  ) async {
    // En Android usamos el stack HTTP nativo (HttpURLConnection) cuando no se inyecta
    // un cliente de prueba, evitando bloqueos de sockets IPv6 de dart:io en redes Wi-Fi.
    if (_overrideClient == null && !kIsWeb && Platform.isAndroid) {
      try {
        final response = await _systemChannel
            .invokeMapMethod<String, dynamic>(
              'nativeHttpPost',
              {
                'url': uri.toString(),
                'headers': headers,
                'body': encodedBody,
                'timeoutMs': _timeout.inMilliseconds,
              },
            )
            .timeout(_timeout + const Duration(seconds: 2));

        if (response != null) {
          final statusCode = response['statusCode'] as int? ?? 0;
          final body = response['body']?.toString() ?? '';
          return (statusCode: statusCode, body: body);
        }
      } on MissingPluginException {
        // En tests de VM sin binding nativo, caemos al cliente Dart estándar.
      } on PlatformException catch (e) {
        debugPrint('Gemini nativeHttpPost error (${e.details}): ${e.message}');
        throw LlmException(
          LlmErrorType.networkError,
          'Error de red nativo (${e.details ?? e.code}): ${e.message ?? ''}',
        );
      }
    }

    final client = _overrideClient ?? _fallbackClient;
    final response = await client
        .post(uri, headers: headers, body: encodedBody)
        .timeout(_timeout);
    return (statusCode: response.statusCode, body: response.body);
  }

  LlmTurnOutput _parseTurnOutput(String body) {
    final decoded = jsonDecode(body) as Map<String, dynamic>;
    final candidates = decoded['candidates'] as List<dynamic>?;
    if (candidates == null || candidates.isEmpty) {
      throw const LlmException(
        LlmErrorType.apiError,
        'Gemini no devolvió candidatos de respuesta.',
      );
    }

    final firstCandidate = candidates.first as Map<String, dynamic>;
    final content = firstCandidate['content'] as Map<String, dynamic>?;
    final parts = content?['parts'] as List<dynamic>?;
    if (parts == null || parts.isEmpty) {
      throw const LlmException(
        LlmErrorType.apiError,
        'La respuesta de Gemini llegó vacía.',
      );
    }

    final rawModelParts = <Map<String, dynamic>>[];
    final toolCalls = <ToolCallRequest>[];
    final textBuffer = StringBuffer();

    for (final rawPart in parts) {
      if (rawPart is! Map) continue;
      final part = Map<String, dynamic>.from(rawPart);
      rawModelParts.add(part);

      if (part['text'] is String) {
        textBuffer.write(part['text']);
      }

      final fnCall = part['functionCall'];
      if (fnCall is Map) {
        final name = fnCall['name']?.toString().trim() ?? '';
        final rawArgs = fnCall['args'];
        final args = rawArgs is Map
            ? Map<String, dynamic>.from(rawArgs)
            : <String, dynamic>{};
        if (name.isNotEmpty) {
          toolCalls.add(ToolCallRequest(name: name, arguments: args));
        }
      }
    }

    final text = textBuffer.toString().trim();
    if (text.isEmpty && toolCalls.isEmpty) {
      throw const LlmException(
        LlmErrorType.apiError,
        'La respuesta de Gemini no incluyó texto ni solicitud de herramienta.',
      );
    }

    return LlmTurnOutput(
      text: text.isEmpty ? null : text,
      toolCalls: toolCalls,
      rawModelParts: rawModelParts,
    );
  }
}
