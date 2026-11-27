# LIS (`aplicacion_sup`) — Asistente Personal para Android

Asistente personal activado por voz desarrollado en **Flutter (Dart)** y **Kotlin nativo**, en evolución progresiva hacia un agente inteligente para Android.

> **Nota de mantenimiento:** Este archivo documenta únicamente las funciones **actualmente implementadas** y cómo activarlas. Se actualiza en cada etapa conforme se agregan o modifiquen capacidades.

---

## Estado Actual del Proyecto

* **Etapa actual:** Etapa 3 — Sistema de Herramientas Controladas (`ToolRegistry` + Gemini Function Calling + Confirmación para acciones sensibles).
* **Plataforma objetivo:** Android.
* **Estado global:** `flutter_riverpod` + `shared_preferences`.
* **Motor de interpretación:** `HybridBrain` (`CommandRouter` para vía rápida local/offline + `GeminiLlmProvider` con herramientas controladas en `ToolRegistry`).

---

## Flujo Principal de la App

1. **Inicio ([`lib/main.dart`](lib/main.dart)):**
   * Carga variables desde `.env` (`flutter_dotenv`) e inicializa `SharedPreferences`.
   * Si **no** hay un perfil guardado, abre `OnboardingScreen`.
   * Si **ya** existe un perfil guardado, salta el registro y abre directamente `AssistantScreen`.
2. **Perfil de Usuario ([`lib/features/onboarding/onboarding_screen.dart`](lib/features/onboarding/onboarding_screen.dart) / [`lib/core/providers/user_provider.dart`](lib/core/providers/user_provider.dart)):**
   * Solicita **Nombre**, **Edad** y **Preferencias** y los guarda en disco (`SharedPreferences`) y en Riverpod (`userProvider`).
   * Desde `AssistantScreen`, puedes pulsar el ícono de perfil (esquina superior derecha) para editar tus datos en cualquier momento.
3. **Cerebro Híbrido + Herramientas Controladas ([`lib/core/ai/hybrid_brain.dart`](lib/core/ai/hybrid_brain.dart) / [`lib/core/tools/tool_registry.dart`](lib/core/tools/tool_registry.dart)):**
   * **Paso 1 — Vía rápida local:** `CommandRouter.tryHandleAction` atiende comandos directos inmediatos sin consumir API ni requerir internet (si la petición trae parámetros específicos como hora de alarma o porcentaje de brillo, pasa al LLM).
   * **Paso 2 — LLM con Function Calling (`GeminiLlmProvider`):** El modelo recibe tu perfil, los últimos 12 mensajes y la lista de herramientas autorizadas. El modelo **nunca** ejecuta código arbitrario; solo solicita una herramienta declarada en `ToolRegistry`.
   * **Paso 3 — Validación y Confirmación:** `ToolRegistry` valida parámetros y permisos. Si la herramienta es sensible (`send_whatsapp_message` o `set_silent_mode`), LIS detiene la ejecución, te pide confirmación por voz/texto o mediante los botones **Confirmar / Cancelar** en pantalla, y solo ejecuta si apruebas.
   * **Paso 4 — Respaldo offline:** Si falta `GEMINI_API_KEY` o no hay conexión, usa el respaldo local y te indica qué comandos directos siguen disponibles.
4. **Voz y Texto ([`lib/features/voice/assistant_screen.dart`](lib/features/voice/assistant_screen.dart) / [`lib/features/voice/voice_service.dart`](lib/features/voice/voice_service.dart)):**
   * Puedes interactuar **por voz** (botón de micrófono, `es_ES`) o **por texto** desde la barra inferior.
   * Las burbujas muestran la etiqueta de origen (`IA`, `Herramienta · nombre`, `Comando` u `Offline`).

---

## Configuración de API de IA (Google Gemini)

1. Genera una clave gratuita en [Google AI Studio](https://aistudio.google.com/apikey).
2. Abre el archivo `.env` en la raíz del proyecto (ignorado por Git en `.gitignore`) y pega tu clave:

```env
GEMINI_API_KEY=tu_clave_aqui
GEMINI_MODEL=gemini-3.8-flash
```

3. También puedes pasar la clave en compilación sin editar archivos usando:
   `flutter run --dart-define=GEMINI_API_KEY=tu_clave_aqui`

> **Nota de seguridad:** Usar `.env` como asset sirve para pruebas locales en tu dispositivo. Antes de distribuir un APK público, no incluyas claves reales dentro de los assets de la app.

---

## Permisos y Cómo Activarlos

Algunos permisos de Android son **especiales** y no pueden concederse con un diálogo emergente normal; LIS te abre la pantalla exacta de Ajustes cuando se los pides:

| Permiso | Para qué sirve | Cómo se activa |
| :--- | :--- | :--- |
| **Micrófono** (`RECORD_AUDIO`) | Escuchar tus comandos de voz. | Se solicita automáticamente la primera vez que tocas el micrófono. |
| **Contactos** (`READ_CONTACTS`) | Buscar el teléfono de un contacto por su nombre al enviar WhatsApp. | Se solicita automáticamente al buscar contactos o enviar un mensaje. |
| **Acceso a Notificaciones** (`BIND_NOTIFICATION_LISTENER_SERVICE`) | Contar notificaciones activas de WhatsApp en tu barra de estado. | Di **"Activa mis mensajes"** (o pídelo a Lis) y activa **Lector de WhatsApp (Lis)** en la pantalla que se abre. |
| **Servicio de Accesibilidad** (`BIND_ACCESSIBILITY_SERVICE`) | Escribir el texto y pulsar "Enviar" automáticamente en WhatsApp (`com.whatsapp` y `com.whatsapp.w4b`). | Di **"Despierta"** o **"Actívate"** (o pídelo a Lis) y enciende **Lis Asistente Automático** en Accesibilidad. *(Si reinstalas la app por USB, Android suele desconectarlo: apágalo y vuélvelo a encender).* |
| **Modificar ajustes del sistema** (`WRITE_SETTINGS`) | Ajustar el brillo de la pantalla. | Pide cambiar el brillo; si falta permiso, LIS abrirá la pantalla de Ajustes para que lo autorices. |
| **Acceso a No Molestar** (`ACCESS_NOTIFICATION_POLICY`) | Activar el modo silencio del teléfono. | Pide silenciar el teléfono; si falta permiso, LIS abrirá la pantalla de acceso a No Molestar para que lo autorices. |

---

## Herramientas Controladas Disponibles (Etapa 3)

Con Gemini conectado, puedes pedir cualquiera de estas acciones en **lenguaje natural** (además de los comandos rápidos offline):

| Herramienta | Qué hace | Confirmación | Ejemplo natural |
| :--- | :--- | :--- | :--- |
| `open_application` | Abre cualquier app instalada por nombre visible (`PackageManager`). | No | *"Abre la cámara"* o *"Abre Instagram"* |
| `search_youtube` | Abre YouTube buscando un término. | No | *"Quiero ver videos de cocina italiana en YouTube"* |
| `search_spotify` | Abre Spotify buscando canción, artista o género. | No | *"Pon algo de rock clásico en Spotify"* |
| `set_alarm` | Configura una alarma con hora (`0-23`), minuto (`0-59`) y etiqueta. | No | *"Despiértame mañana a las 6 y 30 para entrenar"* |
| `read_notifications` | Consulta notificaciones activas de WhatsApp en barra de estado. | No | *"¿Me ha escrito alguien por WhatsApp?"* |
| `change_brightness` | Ajusta el brillo de pantalla entre `0` y `100%`. | No | *"Baja el brillo al 25%"* |
| `set_silent_mode` | Pone el teléfono en modo silencio. | **Sí** | *"Silencia mi celular por favor"* |
| `find_contact` | Busca un contacto en la agenda y verifica su teléfono. | No | *"Busca el número de Julián"* |
| `send_whatsapp_message` | Envía uno o varios mensajes de WhatsApp por accesibilidad. | **Sí** | *"Avísale a Julián que llego en diez minutos"* |
| `open_permission_settings` | Abre ajustes de `accessibility` o `notifications`. | No | *"Quiero activar el permiso de notificaciones"* |

### Limitaciones conocidas heredadas
* **Conteo de notificaciones (`read_notifications`):** Si un mismo contacto envía varios mensajes seguidos, WhatsApp los agrupa en una sola notificación y se reporta como `1`.
* **Spotify:** Utiliza `MEDIA_PLAY_FROM_SEARCH`; la reproducción automática sin pulsar play depende del cliente de Spotify.
* **WhatsApp automático (`send_whatsapp_message`):** Requiere que **Lis Asistente Automático** siga activo en Accesibilidad; tiene expiración automática de seguridad de **20 segundos** en `AutomationState`.

---

## Estructura Principal del Código

```text
lib/
├── main.dart                                   # Arranque, .env, SharedPreferences y ruteo inicial
├── core/
│   ├── ai/
│   │   ├── ai_models.dart                      # Modelos ChatMessage, LlmTurnOutput, PendingToolConfirmation
│   │   ├── brain_provider.dart                 # Providers Riverpod, estado y confirmaciones interactivas
│   │   ├── gemini_llm_provider.dart            # Cliente REST Gemini con Function Calling + thoughtSignature
│   │   ├── hybrid_brain.dart                   # Orquestador híbrido (Fast-Path + Tool Loop + Offline)
│   │   └── llm_provider.dart                   # Contrato abstracto LlmProvider y LlmException
│   ├── native/
│   │   ├── contact_service.dart                # Búsqueda de teléfonos en la agenda
│   │   ├── intent_service.dart                 # Intents Android, openApplication y WhatsApp automático
│   │   ├── notification_service.dart           # Consulta de notificaciones WhatsApp vía MethodChannel
│   │   └── system_control_service.dart         # Brillo graduable (0-100%) y modo silencio vía MethodChannel
│   ├── providers/
│   │   └── user_provider.dart                  # Estado global + persistencia local del perfil
│   └── tools/
│       ├── tool_models.dart                    # Modelos ToolDefinition, ToolExecutionResult, ToolInteractionTurn
│       └── tool_registry.dart                  # Catálogo de 10 herramientas validadas y controladas
└── features/
    ├── onboarding/
    │   └── onboarding_screen.dart              # Registro inicial y edición de perfil
    └── voice/
        ├── assistant_screen.dart               # Chat híbrido por voz/texto y tarjeta de confirmación
        ├── command_router.dart                 # Fast-Path local y respaldo conversacional offline
        └── voice_service.dart                  # STT (speech_to_text) y TTS (flutter_tts)

android/app/src/main/
├── AndroidManifest.xml                         # Permisos y declaración de servicios
├── res/xml/accessibility_service_config.xml    # Configuración del AccessibilityService para WhatsApp
└── kotlin/com/example/aplicacion_sup/
    ├── MainActivity.kt                         # MethodChannel ("com.aplicacion.sup/system") + openApplication + setBrightness
    ├── AutomationState.kt                      # Estado y timeout de envío automático
    ├── WhatsAppAccessibilityService.kt         # Inyección de texto y clic automático en WhatsApp
    └── WhatsAppNotificationService.kt          # NotificationListenerService para WhatsApp
```

---

## Notas de Desarrollo (Windows + Xiaomi / MIUI / HyperOS)

* **Probar cambios sin reinstalar:** Si `flutter run` ya está corriendo en la terminal y solo editaste código Dart, presiona **`r`** (Hot Reload) o **`R`** (Hot Restart). *(Cambios en Kotlin como `MainActivity.kt` sí requieren `flutter run` completo).*
* **Probar persistencia al cerrar/abrir la app:** Si ya instalaste la app en tu teléfono, **no vuelvas a ejecutar `flutter run`** solo para abrirla; ábrela directamente desde el ícono en tu celular.
* **Error `INSTALL_FAILED_USER_RESTRICTED` en Xiaomi:**
  1. Mantén el teléfono **desbloqueado y con la pantalla encendida** mientras instala, y acepta rápido el aviso emergente de instalación por USB.
  2. En el teléfono ve a **Ajustes > Ajustes adicionales > Opciones de desarrollador** y verifica que estén activados:
     * **Instalar vía USB**
     * **Depuración USB (Ajustes de seguridad)**
  3. Desactiva temporalmente **"Analizar aplicaciones por USB"** si sigue cancelando la instalación automáticamente.
