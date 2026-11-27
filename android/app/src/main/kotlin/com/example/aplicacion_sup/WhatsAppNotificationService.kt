package com.example.aplicacion_sup

import android.service.notification.NotificationListenerService
import android.service.notification.StatusBarNotification
import android.util.Log

class WhatsAppNotificationService : NotificationListenerService() {

    companion object {
        // Mantenemos una referencia activa al servicio para poder consultarle datos en cualquier momento
        var instance: WhatsAppNotificationService? = null
    }

    override fun onListenerConnected() {
        super.onListenerConnected()
        instance = this
        Log.d("AsistenteWhatsApp", "Servicio de notificaciones conectado")
    }

    override fun onListenerDisconnected() {
        super.onListenerDisconnected()
        instance = null
        Log.d("AsistenteWhatsApp", "Servicio de notificaciones desconectado")
    }

    // Ya no hacemos push inmediato. Guardamos este método por si en el futuro queremos volver a notificar en tiempo real.
    override fun onNotificationPosted(sbn: StatusBarNotification) {
        // Ignorado en esta fase. Usaremos la técnica de "Pull" (fotografía de las notificaciones activas).
    }
}
