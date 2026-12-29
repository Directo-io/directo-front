package com.directo.directo

import android.app.AlarmManager
import android.app.Notification
import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.app.Service
import android.content.Context
import android.content.Intent
import android.content.pm.ServiceInfo
import android.media.AudioAttributes
import android.media.RingtoneManager
import android.os.Build
import android.os.IBinder
import android.os.PowerManager
import android.os.SystemClock

/**
 * Keeps Directo listening for orders in background / screen off —
 * the anti-RusHour guarantee. The Flutter engine (and thus Dart
 * SSE sync + demo arrivals) stays alive because this foreground
 * service holds the process; a partial wake lock keeps the CPU
 * awake for the SSE stream / 15s fallback while the tablet is plugged in
 * the kitchen. START_STICKY + onTaskRemoved alarm restart cover
 * swipe-away where Android allows it.
 */
class DirectoForegroundService : Service() {

    private var wakeLock: PowerManager.WakeLock? = null

    companion object {
        const val CHANNEL_LISTENING = "directo_listening"
        const val CHANNEL_ORDERS = "directo_orders"
        private const val NOTIF_LISTENING = 4101
        private const val NOTIF_ORDER_BASE = 4200

        fun start(context: Context) {
            val intent = Intent(context, DirectoForegroundService::class.java)
            try {
                if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
                    context.startForegroundService(intent)
                } else {
                    context.startService(intent)
                }
            } catch (e: Exception) {
                // Android 12+ may refuse FGS start from background in
                // some states; the next foreground launch retries.
            }
        }

        fun stop(context: Context) {
            context.stopService(Intent(context, DirectoForegroundService::class.java))
        }

        fun ensureChannels(context: Context) {
            if (Build.VERSION.SDK_INT < Build.VERSION_CODES.O) return
            val manager =
                context.getSystemService(NotificationManager::class.java) ?: return
            val listening = NotificationChannel(
                CHANNEL_LISTENING,
                "Écoute des commandes",
                NotificationManager.IMPORTANCE_LOW,
            ).apply {
                description = "Directo reste en écoute des nouvelles commandes"
                setShowBadge(false)
            }
            val orders = NotificationChannel(
                CHANNEL_ORDERS,
                "Nouvelles commandes",
                NotificationManager.IMPORTANCE_HIGH,
            ).apply {
                description = "Alerte sonore à chaque nouvelle commande"
                enableVibration(true)
                val sound = RingtoneManager.getDefaultUri(
                    RingtoneManager.TYPE_NOTIFICATION,
                )
                setSound(
                    sound,
                    AudioAttributes.Builder()
                        .setUsage(AudioAttributes.USAGE_NOTIFICATION)
                        .setContentType(AudioAttributes.CONTENT_TYPE_SONIFICATION)
                        .build(),
                )
            }
            manager.createNotificationChannel(listening)
            manager.createNotificationChannel(orders)
        }

        /** Heads-up + sound alert for a new order while backgrounded. */
        fun notifyNewOrder(context: Context, title: String, body: String, id: Int) {
            ensureChannels(context)
            val launch = Intent(context, MainActivity::class.java).apply {
                flags = Intent.FLAG_ACTIVITY_SINGLE_TOP or
                    Intent.FLAG_ACTIVITY_CLEAR_TOP
            }
            val pending = PendingIntent.getActivity(
                context,
                id,
                launch,
                PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE,
            )
            val builder = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
                Notification.Builder(context, CHANNEL_ORDERS)
            } else {
                @Suppress("DEPRECATION")
                Notification.Builder(context)
            }
            val notification = builder
                .setSmallIcon(android.R.drawable.ic_dialog_info)
                .setContentTitle(title)
                .setContentText(body)
                .setStyle(Notification.BigTextStyle().bigText(body))
                .setCategory(Notification.CATEGORY_CALL)
                .setAutoCancel(true)
                .setContentIntent(pending)
                .build()
            val manager =
                context.getSystemService(NotificationManager::class.java)
            manager?.notify(NOTIF_ORDER_BASE + (id and 0x3FF), notification)
        }
    }

    override fun onBind(intent: Intent?): IBinder? = null

    override fun onCreate() {
        super.onCreate()
        ensureChannels(this)
        val power = getSystemService(PowerManager::class.java)
        wakeLock = power?.newWakeLock(
            PowerManager.PARTIAL_WAKE_LOCK,
            "Directo::OrderListening",
        )?.apply {
            setReferenceCounted(false)
            acquire()
        }
    }

    override fun onStartCommand(intent: Intent?, flags: Int, startId: Int): Int {
        val launch = Intent(this, MainActivity::class.java).apply {
            this.flags = Intent.FLAG_ACTIVITY_SINGLE_TOP or
                Intent.FLAG_ACTIVITY_CLEAR_TOP
        }
        val pending = PendingIntent.getActivity(
            this,
            0,
            launch,
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE,
        )
        val builder = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            Notification.Builder(this, CHANNEL_LISTENING)
        } else {
            @Suppress("DEPRECATION")
            Notification.Builder(this)
        }
        val notification: Notification = builder
            .setSmallIcon(android.R.drawable.ic_dialog_info)
            .setContentTitle("Directo — en écoute des commandes")
            .setContentText(
                "Uber Eats et Deliveroo sont surveillés, même écran éteint.",
            )
            .setOngoing(true)
            .setShowWhen(false)
            .setContentIntent(pending)
            .build()
        try {
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.UPSIDE_DOWN_CAKE) {
                startForeground(
                    NOTIF_LISTENING,
                    notification,
                    ServiceInfo.FOREGROUND_SERVICE_TYPE_DATA_SYNC or
                        ServiceInfo.FOREGROUND_SERVICE_TYPE_MEDIA_PLAYBACK,
                )
            } else {
                startForeground(NOTIF_LISTENING, notification)
            }
        } catch (e: Exception) {
            // If the platform refuses (background start restrictions),
            // keep the service object alive; next launch re-promotes.
        }
        return START_STICKY
    }

    override fun onTaskRemoved(rootIntent: Intent?) {
        // Swipe-away: schedule a restart in ~1s (best effort; some
        // OEMs still force-stop, battery exemption helps).
        try {
            val restart = Intent(this, DirectoForegroundService::class.java)
            val pending = PendingIntent.getService(
                this,
                1,
                restart,
                PendingIntent.FLAG_ONE_SHOT or PendingIntent.FLAG_IMMUTABLE,
            )
            val alarm = getSystemService(AlarmManager::class.java)
            alarm?.set(
                AlarmManager.ELAPSED_REALTIME_WAKEUP,
                SystemClock.elapsedRealtime() + 1000,
                pending,
            )
        } catch (e: Exception) {
            // Best effort only.
        }
        super.onTaskRemoved(rootIntent)
    }

    override fun onDestroy() {
        try {
            if (wakeLock?.isHeld == true) wakeLock?.release()
        } catch (e: Exception) {
            // Already released.
        }
        wakeLock = null
        super.onDestroy()
    }
}
