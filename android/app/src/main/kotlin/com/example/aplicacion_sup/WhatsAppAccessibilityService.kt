package com.example.aplicacion_sup

import android.accessibilityservice.AccessibilityService
import android.os.Bundle
import android.os.Handler
import android.os.Looper
import android.util.Log
import android.view.accessibility.AccessibilityEvent
import android.view.accessibility.AccessibilityNodeInfo

class WhatsAppAccessibilityService : AccessibilityService() {

    companion object {
        private const val TAG = "LisAccessibility"
        private const val MAX_SEND_ATTEMPTS = 5
        private const val RETRY_DELAY_MS = 250L

        @Volatile
        var isConnected: Boolean = false
    }

    private val mainHandler = Handler(Looper.getMainLooper())
    private var isProcessing = false

    override fun onServiceConnected() {
        super.onServiceConnected()
        isConnected = true
        Log.d(TAG, "Servicio de Accesibilidad conectado")
    }

    override fun onUnbind(intent: android.content.Intent?): Boolean {
        isConnected = false
        AutomationState.disarm()
        isProcessing = false
        Log.d(TAG, "Servicio de Accesibilidad desvinculado")
        return super.onUnbind(intent)
    }

    override fun onDestroy() {
        isConnected = false
        AutomationState.disarm()
        isProcessing = false
        super.onDestroy()
    }

    override fun onAccessibilityEvent(event: AccessibilityEvent?) {
        if (event == null) return

        // El SEGURO con timeout: si no está armado o expiró, ignoramos cualquier evento
        if (!AutomationState.isArmedAndValid()) {
            isProcessing = false
            return
        }

        if (isProcessing) return

        val rootNode = rootInActiveWindow ?: return
        val pkg = rootNode.packageName?.toString() ?: return
        if (pkg != "com.whatsapp" && pkg != "com.whatsapp.w4b") return

        isProcessing = true
        processNextMessage(rootNode, pkg)
    }

    private fun processNextMessage(rootNode: AccessibilityNodeInfo, pkg: String) {
        if (!AutomationState.isArmedAndValid()) {
            isProcessing = false
            return
        }

        val message = AutomationState.messagesToSend.first()
        val entryNodes = rootNode.findAccessibilityNodeInfosByViewId("$pkg:id/entry")

        if (entryNodes.isEmpty()) {
            // WhatsApp aún está cargando la pantalla del chat; esperamos el siguiente evento
            Log.d(TAG, "Caja de texto aún no visible en $pkg")
            isProcessing = false
            return
        }

        val entryBox = entryNodes[0]
        entryBox.performAction(AccessibilityNodeInfo.ACTION_FOCUS)

        val arguments = Bundle().apply {
            putCharSequence(AccessibilityNodeInfo.ACTION_ARGUMENT_SET_TEXT_CHARSEQUENCE, message)
        }
        val textSet = entryBox.performAction(AccessibilityNodeInfo.ACTION_SET_TEXT, arguments)
        Log.d(TAG, "Inyectando texto ($textSet): $message")

        // Esperamos un momento a que WhatsApp cambie el ícono de micrófono por el botón Enviar
        attemptClickSend(pkg, message, attempt = 1)
    }

    private fun attemptClickSend(pkg: String, expectedMessage: String, attempt: Int) {
        mainHandler.postDelayed({
            if (!AutomationState.isArmedAndValid()) {
                isProcessing = false
                return@postDelayed
            }

            val updatedRoot = rootInActiveWindow
            if (updatedRoot != null && clickSendButton(updatedRoot, pkg)) {
                Log.d(TAG, "Mensaje enviado exitosamente: $expectedMessage")
                synchronized(AutomationState) {
                    if (AutomationState.messagesToSend.isNotEmpty()) {
                        AutomationState.messagesToSend.removeAt(0)
                    }
                }

                if (AutomationState.messagesToSend.isEmpty()) {
                    AutomationState.disarm()
                    isProcessing = false
                    exitWhatsAppSafely()
                } else {
                    // Breve pausa antes de escribir el siguiente mensaje de la cola
                    mainHandler.postDelayed({
                        isProcessing = false
                        val nextRoot = rootInActiveWindow
                        val nextPkg = nextRoot?.packageName?.toString()
                        if (nextRoot != null && (nextPkg == "com.whatsapp" || nextPkg == "com.whatsapp.w4b")) {
                            isProcessing = true
                            processNextMessage(nextRoot, nextPkg)
                        }
                    }, 450L)
                }
                return@postDelayed
            }

            if (attempt < MAX_SEND_ATTEMPTS) {
                Log.d(TAG, "Botón enviar aún no disponible (intento $attempt/$MAX_SEND_ATTEMPTS)")
                attemptClickSend(pkg, expectedMessage, attempt + 1)
            } else {
                // Si tras varios intentos no encontramos el botón, desarmamos por seguridad
                Log.w(TAG, "No se pudo pulsar Enviar tras $MAX_SEND_ATTEMPTS intentos. Desarmando seguro.")
                AutomationState.disarm()
                isProcessing = false
            }
        }, RETRY_DELAY_MS)
    }

    private fun clickSendButton(root: AccessibilityNodeInfo, pkg: String): Boolean {
        val sendNodesById = root.findAccessibilityNodeInfosByViewId("$pkg:id/send")
        for (node in sendNodesById) {
            if (performClickOnNodeOrParent(node)) return true
        }

        val sendNodesByDesc = findNodesByContentDescription(root, listOf("Enviar", "Send"))
        for (node in sendNodesByDesc) {
            if (performClickOnNodeOrParent(node)) return true
        }
        return false
    }

    private fun performClickOnNodeOrParent(node: AccessibilityNodeInfo?): Boolean {
        var current = node
        var depth = 0
        while (current != null && depth < 3) {
            if (current.isClickable && current.isEnabled) {
                return current.performAction(AccessibilityNodeInfo.ACTION_CLICK)
            }
            current = current.parent
            depth++
        }
        return false
    }

    private fun exitWhatsAppSafely() {
        mainHandler.postDelayed({
            val pkg = rootInActiveWindow?.packageName?.toString()
            if (pkg == "com.whatsapp" || pkg == "com.whatsapp.w4b") {
                performGlobalAction(GLOBAL_ACTION_BACK)
                mainHandler.postDelayed({
                    val stillInWhatsApp = rootInActiveWindow?.packageName?.toString()
                    if (stillInWhatsApp == "com.whatsapp" || stillInWhatsApp == "com.whatsapp.w4b") {
                        performGlobalAction(GLOBAL_ACTION_BACK)
                    }
                }, 250L)
            }
        }, 500L)
    }

    private fun findNodesByContentDescription(
        root: AccessibilityNodeInfo?,
        descList: List<String>
    ): List<AccessibilityNodeInfo> {
        if (root == null) return emptyList()
        val result = mutableListOf<AccessibilityNodeInfo>()
        val queue = ArrayDeque<AccessibilityNodeInfo>()
        queue.add(root)

        while (queue.isNotEmpty()) {
            val node = queue.removeFirst()
            val desc = node.contentDescription?.toString()
            if (desc != null && descList.any { it.equals(desc, ignoreCase = true) }) {
                result.add(node)
            }
            for (i in 0 until node.childCount) {
                val child = node.getChild(i)
                if (child != null) queue.add(child)
            }
        }
        return result
    }

    override fun onInterrupt() {
        AutomationState.disarm()
        isProcessing = false
        Log.d(TAG, "Servicio de Accesibilidad interrumpido")
    }
}
