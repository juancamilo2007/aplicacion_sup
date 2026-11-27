package com.example.aplicacion_sup

object AutomationState {
    private const val DEFAULT_TIMEOUT_MS = 20_000L

    @Volatile
    var isAutoSending: Boolean = false

    @Volatile
    var messagesToSend: MutableList<String> = mutableListOf()

    @Volatile
    var expiresAtMillis: Long = 0L

    @Synchronized
    fun arm(messages: List<String>, timeoutMs: Long = DEFAULT_TIMEOUT_MS) {
        messagesToSend = messages.toMutableList()
        isAutoSending = messagesToSend.isNotEmpty()
        expiresAtMillis = if (isAutoSending) System.currentTimeMillis() + timeoutMs else 0L
    }

    @Synchronized
    fun disarm() {
        isAutoSending = false
        messagesToSend.clear()
        expiresAtMillis = 0L
    }

    @Synchronized
    fun isArmedAndValid(): Boolean {
        if (!isAutoSending) return false
        if (messagesToSend.isEmpty() || System.currentTimeMillis() > expiresAtMillis) {
            disarm()
            return false
        }
        return true
    }
}
