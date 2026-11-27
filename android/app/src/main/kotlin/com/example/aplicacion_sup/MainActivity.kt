package com.example.aplicacion_sup

import android.accessibilityservice.AccessibilityServiceInfo
import android.app.NotificationManager
import android.content.Context
import android.content.Intent
import android.media.AudioManager
import android.os.Build
import android.provider.Settings
import android.util.Log
import android.view.accessibility.AccessibilityManager
import androidx.annotation.NonNull
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import java.io.OutputStreamWriter
import java.net.HttpURLConnection
import java.net.URL
import kotlin.concurrent.thread

class MainActivity : FlutterActivity() {
    private val METHOD_CHANNEL = "com.aplicacion.sup/system"

    override fun configureFlutterEngine(@NonNull flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)

        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, METHOD_CHANNEL).setMethodCallHandler { call, result ->
            when (call.method) {
                "maxBrightness" -> {
                    applyBrightness(100, result)
                }
                "setBrightness" -> {
                    val level = call.argument<Int>("level")
                    if (level == null || level < 0 || level > 100) {
                        result.error("INVALID_ARGS", "El nivel de brillo debe estar entre 0 y 100.", null)
                    } else {
                        applyBrightness(level, result)
                    }
                }
                "silentMode" -> {
                    val notificationManager = getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager
                    if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.M && !notificationManager.isNotificationPolicyAccessGranted) {
                        val intent = Intent(Settings.ACTION_NOTIFICATION_POLICY_ACCESS_SETTINGS)
                        startActivity(intent)
                        result.error("PERMISO", "Redirigiendo a pedir permiso de No Molestar", null)
                        return@setMethodCallHandler
                    }
                    val audioManager = getSystemService(Context.AUDIO_SERVICE) as AudioManager
                    try {
                        audioManager.ringerMode = AudioManager.RINGER_MODE_SILENT
                        result.success(true)
                    } catch (e: Exception) {
                        result.error("ERROR", "No se pudo cambiar el sonido: ${e.message}", null)
                    }
                }
                "requestNotificationAccess" -> {
                    val intent = Intent(Settings.ACTION_NOTIFICATION_LISTENER_SETTINGS)
                    startActivity(intent)
                    result.success(true)
                }
                "getUnreadWhatsAppCount" -> {
                    val service = WhatsAppNotificationService.instance
                    if (service != null) {
                        val notifications = service.activeNotifications
                        var count = 0
                        var lastSender = ""

                        for (sbn in notifications) {
                            val pkg = sbn.packageName
                            if (pkg == "com.whatsapp" || pkg == "com.whatsapp.w4b") {
                                val isGroupSummary = (sbn.notification.flags and android.app.Notification.FLAG_GROUP_SUMMARY) != 0
                                if (!isGroupSummary) {
                                    count++
                                    val extras = sbn.notification.extras
                                    lastSender = extras.getString("android.title") ?: lastSender
                                }
                            }
                        }
                        result.success(mapOf("count" to count, "lastSender" to lastSender))
                    } else {
                        result.error("UNAVAILABLE", "El servicio no está activo", null)
                    }
                }
                "isAccessibilityEnabled" -> {
                    result.success(isLisAccessibilityActive())
                }
                "startAutoSend" -> {
                    val messages = call.argument<List<String>>("messages")
                    if (!isLisAccessibilityActive()) {
                        result.error("ACCESSIBILITY_OFF", "El servicio de accesibilidad no está conectado", null)
                        return@setMethodCallHandler
                    }
                    if (!messages.isNullOrEmpty()) {
                        AutomationState.arm(messages)
                        result.success(true)
                    } else {
                        result.error("ERROR", "No se proporcionaron mensajes", null)
                    }
                }
                "openApplication" -> {
                    val appName = call.argument<String>("appName")?.trim()
                    if (appName.isNullOrEmpty()) {
                        result.error("INVALID_ARGS", "Falta el nombre de la aplicación.", null)
                        return@setMethodCallHandler
                    }
                    openInstalledApplication(appName, result)
                }
                "nativeHttpPost" -> {
                    val urlStr = call.argument<String>("url")
                    val headers = call.argument<Map<String, String>>("headers") ?: emptyMap()
                    val body = call.argument<String>("body") ?: ""
                    val timeoutMs = call.argument<Int>("timeoutMs") ?: 25000

                    if (urlStr.isNullOrEmpty()) {
                        result.error("INVALID_ARGS", "Falta url", null)
                        return@setMethodCallHandler
                    }

                    thread {
                        var conn: HttpURLConnection? = null
                        try {
                            val url = URL(urlStr)
                            conn = (url.openConnection() as HttpURLConnection).apply {
                                requestMethod = "POST"
                                connectTimeout = timeoutMs
                                readTimeout = timeoutMs
                                doOutput = true
                                for ((k, v) in headers) {
                                    setRequestProperty(k, v)
                                }
                            }
                            OutputStreamWriter(conn.outputStream, Charsets.UTF_8).use { writer ->
                                writer.write(body)
                                writer.flush()
                            }
                            val code = conn.responseCode
                            val stream = if (code in 200..299) conn.inputStream else conn.errorStream
                            val responseBody = stream?.bufferedReader(Charsets.UTF_8)?.use { it.readText() } ?: ""
                            runOnUiThread {
                                result.success(mapOf("statusCode" to code, "body" to responseBody))
                            }
                        } catch (e: Exception) {
                            Log.e("LisHttp", "Error en nativeHttpPost: ${e.message}", e)
                            runOnUiThread {
                                result.error("NETWORK_ERROR", e.message ?: "Error de red", e.javaClass.simpleName)
                            }
                        } finally {
                            conn?.disconnect()
                        }
                    }
                }
                else -> {
                    result.notImplemented()
                }
            }
        }
    }

    private fun applyBrightness(levelPercent: Int, result: MethodChannel.Result) {
        if (Settings.System.canWrite(this)) {
            Settings.System.putInt(
                contentResolver,
                Settings.System.SCREEN_BRIGHTNESS_MODE,
                Settings.System.SCREEN_BRIGHTNESS_MODE_MANUAL
            )
            val value = ((levelPercent.coerceIn(0, 100) * 255) / 100).coerceIn(10, 255)
            Settings.System.putInt(contentResolver, Settings.System.SCREEN_BRIGHTNESS, value)
            result.success(true)
        } else {
            val intent = Intent(Settings.ACTION_MANAGE_WRITE_SETTINGS)
            startActivity(intent)
            result.error("PERMISO", "Redirigiendo a pedir permiso de escritura", null)
        }
    }

    private fun openInstalledApplication(query: String, result: MethodChannel.Result) {
        val pm = packageManager
        val mainIntent = Intent(Intent.ACTION_MAIN, null).apply {
            addCategory(Intent.CATEGORY_LAUNCHER)
        }
        val apps = pm.queryIntentActivities(mainIntent, 0)
        val normalizedQuery = query.lowercase()

        // Primero coincidencia exacta; si no, coincidencia parcial en el nombre visible
        val exactMatch = apps.firstOrNull {
            it.loadLabel(pm).toString().trim().equals(normalizedQuery, ignoreCase = true)
        }
        val partialMatch = exactMatch ?: apps.firstOrNull {
            it.loadLabel(pm).toString().lowercase().contains(normalizedQuery)
        }

        if (partialMatch == null) {
            result.success(mapOf("opened" to false, "reason" to "No encontré una aplicación llamada $query."))
            return
        }

        val targetPackage = partialMatch.activityInfo.packageName
        val label = partialMatch.loadLabel(pm).toString()
        val launchIntent = pm.getLaunchIntentForPackage(targetPackage)
        if (launchIntent == null) {
            result.success(mapOf("opened" to false, "reason" to "No se puede iniciar $label."))
            return
        }

        launchIntent.addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
        startActivity(launchIntent)
        result.success(mapOf("opened" to true, "appName" to label, "packageName" to targetPackage))
    }

    private fun isLisAccessibilityActive(): Boolean {
        if (WhatsAppAccessibilityService.isConnected) return true
        val am = getSystemService(Context.ACCESSIBILITY_SERVICE) as AccessibilityManager
        val enabledServices = am.getEnabledAccessibilityServiceList(AccessibilityServiceInfo.FEEDBACK_ALL_MASK)
        return enabledServices.any {
            it.resolveInfo.serviceInfo.packageName == packageName &&
                it.resolveInfo.serviceInfo.name == WhatsAppAccessibilityService::class.java.name
        }
    }
}
