import 'package:aplicacion_sup/core/native/contact_service.dart';
import 'package:aplicacion_sup/core/native/intent_service.dart';
import 'package:aplicacion_sup/core/native/notification_service.dart';
import 'package:aplicacion_sup/core/native/system_control_service.dart';
import 'package:aplicacion_sup/core/tools/tool_models.dart';

class ToolRegistry {
  final Map<String, ToolDefinition> _tools;

  ToolRegistry(List<ToolDefinition> definitions)
      : _tools = {for (final tool in definitions) tool.name: tool};

  List<ToolDefinition> get definitions => List.unmodifiable(_tools.values);

  ToolDefinition? find(String name) => _tools[name];

  /// Valida y ejecuta de forma controlada la herramienta solicitada.
  Future<ToolExecutionResult> execute(
    String name,
    Map<String, dynamic> arguments,
  ) async {
    final tool = _tools[name];
    if (tool == null) {
      return ToolExecutionResult(
        success: false,
        message: 'La herramienta "$name" no está registrada o no está autorizada.',
      );
    }

    final validationError = tool.validate?.call(arguments);
    if (validationError != null) {
      return ToolExecutionResult(
        success: false,
        message: validationError,
      );
    }

    try {
      return await tool.execute(arguments);
    } catch (e) {
      return ToolExecutionResult(
        success: false,
        message: 'Error ejecutando $name: $e',
      );
    }
  }

  /// Catálogo estándar conectado a los servicios reales de Android/Flutter.
  factory ToolRegistry.standard() {
    return ToolRegistry([
      ToolDefinition(
        name: 'open_application',
        description:
            'Abre una aplicación instalada en el teléfono Android buscando por su nombre visible (por ejemplo Cámara, Reloj, Calculadora, Instagram, WhatsApp, YouTube, Spotify).',
        parametersSchema: {
          'type': 'OBJECT',
          'properties': {
            'app_name': {
              'type': 'STRING',
              'description': 'Nombre aproximado o exacto de la aplicación a abrir.',
            },
          },
          'required': ['app_name'],
        },
        validate: (args) {
          final appName = args['app_name']?.toString().trim() ?? '';
          return appName.isEmpty ? 'Falta el nombre de la aplicación a abrir.' : null;
        },
        execute: (args) async {
          final appName = args['app_name'].toString().trim();
          final res = await IntentService.openApplication(appName);
          if (res.opened) {
            return ToolExecutionResult(
              success: true,
              message: 'Se abrió ${res.resolvedName ?? appName}.',
              data: {'app_name': res.resolvedName ?? appName},
            );
          }
          return ToolExecutionResult(
            success: false,
            message: res.reason ?? 'No se encontró la aplicación $appName.',
          );
        },
      ),
      ToolDefinition(
        name: 'search_youtube',
        description: 'Abre YouTube y busca videos, música o tutoriales.',
        parametersSchema: {
          'type': 'OBJECT',
          'properties': {
            'query': {
              'type': 'STRING',
              'description': 'Término de búsqueda para YouTube.',
            },
          },
          'required': ['query'],
        },
        validate: (args) {
          final query = args['query']?.toString().trim() ?? '';
          return query.isEmpty ? 'Falta indicar qué buscar en YouTube.' : null;
        },
        execute: (args) async {
          final query = args['query'].toString().trim();
          final ok = await IntentService.buscarEnYouTube(query);
          return ToolExecutionResult(
            success: ok,
            message: ok
                ? 'Se abrió YouTube buscando "$query".'
                : 'No pude abrir YouTube en este dispositivo.',
          );
        },
      ),
      ToolDefinition(
        name: 'search_spotify',
        description:
            'Abre Spotify buscando una canción, artista o género musical (ej. rock, salsa, jazz).',
        parametersSchema: {
          'type': 'OBJECT',
          'properties': {
            'query': {
              'type': 'STRING',
              'description': 'Canción, artista o género a buscar en Spotify.',
            },
          },
          'required': ['query'],
        },
        validate: (args) {
          final query = args['query']?.toString().trim() ?? '';
          return query.isEmpty ? 'Falta indicar qué buscar en Spotify.' : null;
        },
        execute: (args) async {
          final query = args['query'].toString().trim();
          final ok = await IntentService.buscarEnSpotify(query);
          return ToolExecutionResult(
            success: ok,
            message: ok
                ? 'Se abrió Spotify buscando "$query".'
                : 'No pude abrir Spotify en este dispositivo.',
          );
        },
      ),
      ToolDefinition(
        name: 'set_alarm',
        description:
            'Configura una alarma en la aplicación de reloj del teléfono con hora (0-23), minuto (0-59) y etiqueta opcional.',
        parametersSchema: {
          'type': 'OBJECT',
          'properties': {
            'hour': {
              'type': 'INTEGER',
              'description': 'Hora en formato 24 horas (0 a 23).',
            },
            'minute': {
              'type': 'INTEGER',
              'description': 'Minuto (0 a 59).',
            },
            'message': {
              'type': 'STRING',
              'description': 'Etiqueta o descripción de la alarma.',
            },
          },
          'required': ['hour', 'minute'],
        },
        validate: (args) {
          final hour = _toInt(args['hour']);
          final minute = _toInt(args['minute']);
          if (hour == null || hour < 0 || hour > 23) {
            return 'La hora de la alarma debe estar entre 0 y 23.';
          }
          if (minute == null || minute < 0 || minute > 59) {
            return 'Los minutos de la alarma deben estar entre 0 y 59.';
          }
          return null;
        },
        execute: (args) async {
          final hour = _toInt(args['hour'])!;
          final minute = _toInt(args['minute'])!;
          final label = (args['message']?.toString().trim().isNotEmpty ?? false)
              ? args['message'].toString().trim()
              : 'Alarma de Lis';
          final ok = await IntentService.ponerAlarma(hour, minute, label);
          final formatted =
              '${hour.toString().padLeft(2, '0')}:${minute.toString().padLeft(2, '0')}';
          return ToolExecutionResult(
            success: ok,
            message: ok
                ? 'Alarma configurada para las $formatted ($label).'
                : 'No pude abrir la aplicación de reloj para crear la alarma.',
          );
        },
      ),
      ToolDefinition(
        name: 'read_notifications',
        description:
            'Consulta cuántas notificaciones activas de WhatsApp hay actualmente en la barra de estado y quién envió la más reciente.',
        parametersSchema: {
          'type': 'OBJECT',
          'properties': {},
        },
        execute: (_) async {
          final summary = await NotificationService.obtenerResumenMensajes();
          return ToolExecutionResult(
            success: !summary.startsWith('No pude') && !summary.startsWith('Ocurrió'),
            message: summary,
          );
        },
      ),
      ToolDefinition(
        name: 'change_brightness',
        description:
            'Ajusta el brillo de la pantalla a un porcentaje entre 0 y 100.',
        parametersSchema: {
          'type': 'OBJECT',
          'properties': {
            'level': {
              'type': 'INTEGER',
              'description': 'Porcentaje de brillo deseado de 0 a 100.',
            },
          },
          'required': ['level'],
        },
        validate: (args) {
          final level = _toInt(args['level']);
          if (level == null || level < 0 || level > 100) {
            return 'El nivel de brillo debe estar entre 0 y 100.';
          }
          return null;
        },
        execute: (args) async {
          final level = _toInt(args['level'])!;
          final status = await SystemControlService.setBrightness(level);
          return switch (status) {
            SystemActionStatus.success => ToolExecutionResult(
                success: true,
                message: 'Brillo ajustado al $level%.',
              ),
            SystemActionStatus.permissionRequested => const ToolExecutionResult(
                success: false,
                message:
                    'Se abrió Ajustes para autorizar modificar la configuración del sistema.',
              ),
            SystemActionStatus.error => const ToolExecutionResult(
                success: false,
                message: 'No fue posible cambiar el brillo de la pantalla.',
              ),
          };
        },
      ),
      ToolDefinition(
        name: 'set_silent_mode',
        description:
            'Pone el teléfono en modo silencio. Requiere confirmación del usuario porque silencia llamadas y alertas.',
        requiresConfirmation: true,
        parametersSchema: {
          'type': 'OBJECT',
          'properties': {},
        },
        confirmationPromptBuilder: (_) =>
            '¿Confirmas que ponga el teléfono en modo silencio?',
        execute: (_) async {
          final status = await SystemControlService.silentMode();
          return switch (status) {
            SystemActionStatus.success => const ToolExecutionResult(
                success: true,
                message: 'Modo silencio activado.',
              ),
            SystemActionStatus.permissionRequested => const ToolExecutionResult(
                success: false,
                message:
                    'Se abrió Ajustes para autorizar el acceso a No Molestar.',
              ),
            SystemActionStatus.error => const ToolExecutionResult(
                success: false,
                message: 'No pude activar el modo silencio.',
              ),
          };
        },
      ),
      ToolDefinition(
        name: 'find_contact',
        description:
            'Busca un contacto en la agenda del teléfono por su nombre y verifica si tiene número telefónico disponible.',
        parametersSchema: {
          'type': 'OBJECT',
          'properties': {
            'name': {
              'type': 'STRING',
              'description': 'Nombre o apodo del contacto a buscar en la agenda.',
            },
          },
          'required': ['name'],
        },
        validate: (args) {
          final name = args['name']?.toString().trim() ?? '';
          return name.isEmpty ? 'Falta el nombre del contacto a buscar.' : null;
        },
        execute: (args) async {
          final name = args['name'].toString().trim();
          final phone = await ContactService.buscarNumero(name);
          if (phone == null) {
            return ToolExecutionResult(
              success: false,
              message:
                  'No encontré a "$name" en tus contactos o falta el permiso de contactos.',
            );
          }
          return ToolExecutionResult(
            success: true,
            message: 'Contacto "$name" encontrado con el número $phone.',
            data: {'name': name, 'phone': phone},
          );
        },
      ),
      ToolDefinition(
        name: 'send_whatsapp_message',
        description:
            'Envía uno o varios mensajes de WhatsApp a un contacto de la agenda usando el servicio de accesibilidad. Siempre requiere confirmación explícita del usuario.',
        requiresConfirmation: true,
        parametersSchema: {
          'type': 'OBJECT',
          'properties': {
            'contact_name': {
              'type': 'STRING',
              'description': 'Nombre del contacto en la agenda.',
            },
            'messages': {
              'type': 'ARRAY',
              'items': {'type': 'STRING'},
              'description': 'Lista ordenada de mensajes a enviar.',
            },
          },
          'required': ['contact_name', 'messages'],
        },
        validate: (args) {
          final contact = args['contact_name']?.toString().trim() ?? '';
          if (contact.isEmpty) return 'Falta el nombre del contacto.';
          final msgs = _toStringList(args['messages']);
          if (msgs.isEmpty) return 'Falta al menos un mensaje para enviar.';
          return null;
        },
        confirmationPromptBuilder: (args) {
          final contact = args['contact_name']?.toString().trim() ?? 'contacto';
          final msgs = _toStringList(args['messages']);
          final preview = msgs.map((m) => '"$m"').join(' y luego ');
          return '¿Confirmas enviar por WhatsApp a $contact: $preview?';
        },
        execute: (args) async {
          final contact = args['contact_name'].toString().trim();
          final msgs = _toStringList(args['messages']);

          final numero = await ContactService.buscarNumero(contact);
          if (numero == null) {
            return ToolExecutionResult(
              success: false,
              message:
                  'No pude encontrar a $contact en tus contactos o falta permiso de contactos.',
            );
          }

          final status = await IntentService.enviarWhatsAppDirecto(numero, msgs);
          return switch (status) {
            WhatsAppSendStatus.launched => ToolExecutionResult(
                success: true,
                message: 'Abriendo WhatsApp para enviar ${msgs.length} mensaje(s) a $contact.',
              ),
            WhatsAppSendStatus.accessibilityDisabled => const ToolExecutionResult(
                success: false,
                message:
                    'El servicio de accesibilidad de Lis está desconectado. Di "Despierta" o usa open_permission_settings para activarlo.',
              ),
            WhatsAppSendStatus.error => const ToolExecutionResult(
                success: false,
                message: 'Ocurrió un error al intentar abrir WhatsApp.',
              ),
          };
        },
      ),
      ToolDefinition(
        name: 'open_permission_settings',
        description:
            'Abre la pantalla de ajustes de Android para que el usuario active permisos especiales de Lis: "accessibility" o "notifications".',
        parametersSchema: {
          'type': 'OBJECT',
          'properties': {
            'permission_type': {
              'type': 'STRING',
              'description': 'Tipo de ajuste a abrir: "accessibility" o "notifications".',
            },
          },
          'required': ['permission_type'],
        },
        validate: (args) {
          final type = args['permission_type']?.toString().trim().toLowerCase() ?? '';
          if (type != 'accessibility' && type != 'notifications') {
            return 'permission_type debe ser "accessibility" o "notifications".';
          }
          return null;
        },
        execute: (args) async {
          final type = args['permission_type'].toString().trim().toLowerCase();
          if (type == 'accessibility') {
            final ok = await IntentService.solicitarAccesibilidad();
            return ToolExecutionResult(
              success: ok,
              message: ok
                  ? 'Abrí los ajustes de accesibilidad para activar Lis Asistente Automático.'
                  : 'No pude abrir los ajustes de accesibilidad.',
            );
          }
          await NotificationService.requestPermission();
          return const ToolExecutionResult(
            success: true,
            message: 'Abrí los ajustes de acceso a notificaciones.',
          );
        },
      ),
    ]);
  }

  static int? _toInt(dynamic value) {
    if (value is int) return value;
    if (value is num) return value.round();
    if (value is String) return int.tryParse(value.trim());
    return null;
  }

  static List<String> _toStringList(dynamic value) {
    if (value is List) {
      return value
          .map((e) => e?.toString().trim() ?? '')
          .where((e) => e.isNotEmpty)
          .toList();
    }
    if (value is String && value.trim().isNotEmpty) {
      return [value.trim()];
    }
    return const [];
  }
}
