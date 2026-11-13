package com.antimat.app

import android.app.Notification
import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.app.Service
import android.content.Context
import android.content.Intent
import android.os.Build
import android.os.IBinder
import android.os.PowerManager
import androidx.core.app.NotificationCompat
import kotlinx.coroutines.*
import java.util.concurrent.TimeUnit

class RecordingService : Service() {
    private val serviceScope = CoroutineScope(SupervisorJob() + Dispatchers.Default)
    private var wakeLock: PowerManager.WakeLock? = null
    private var timerJob: Job? = null
    private var limitJob: Job? = null
    
    private var isPremium = false
    private var bannedWords = emptyList<String>()
    private var remainingTimeMs = 0L
    private var isListening = false

    companion object {
        private const val CHANNEL_ID = "antimat_recording_channel"
        private const val NOTIFICATION_ID = 1001
        private const val NON_PREMIUM_LIMIT_MS = 3 * 60 * 60 * 1000L // 3 hours
        
        var isRunning = false
            private set
    }

    override fun onBind(intent: Intent?): IBinder? = null

    override fun onCreate() {
        super.onCreate()
        createNotificationChannel()
        acquireWakeLock()
        isRunning = true
    }

    override fun onStartCommand(intent: Intent?, flags: Int, startId: Int): Int {
        isPremium = intent?.getBooleanExtra("isPremium", false) ?: false
        bannedWords = intent?.getStringArrayListExtra("bannedWords") ?: emptyList()
        
        remainingTimeMs = if (isPremium) -1 else NON_PREMIUM_LIMIT_MS
        
        startForeground(NOTIFICATION_ID, createNotification())
        startListening()
        startTimerUpdates()
        
        if (!isPremium) {
            scheduleLimitStop()
        }
        
        return START_STICKY
    }

    override fun onDestroy() {
        super.onDestroy()
        stopListening()
        timerJob?.cancel()
        limitJob?.cancel()
        releaseWakeLock()
        isRunning = false
        serviceScope.cancel()
    }

    private fun createNotificationChannel() {
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            val channel = NotificationChannel(
                CHANNEL_ID,
                "Фоновое прослушивание",
                NotificationManager.IMPORTANCE_LOW
            ).apply {
                description = "Уведомление о работе фонового распознавания речи"
                setShowBadge(false)
            }
            
            val manager = getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager
            manager.createNotificationChannel(channel)
        }
    }

    private fun createNotification(): Notification {
        val intent = Intent(this, MainActivity::class.java).apply {
            flags = Intent.FLAG_ACTIVITY_CLEAR_TOP or Intent.FLAG_ACTIVITY_SINGLE_TOP
        }
        
        val pendingIntent = PendingIntent.getActivity(
            this, 0, intent,
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
        )

        val statusText = if (isPremium) {
            "Безлимитный режим • Слушаю..."
        } else {
            val hours = TimeUnit.MILLISECONDS.toHours(remainingTimeMs)
            val minutes = TimeUnit.MILLISECONDS.toMinutes(remainingTimeMs) % 60
            "Осталось: ${hours}ч ${minutes}м"
        }

        return NotificationCompat.Builder(this, CHANNEL_ID)
            .setContentTitle("ANTIMAT • Активно")
            .setContentText(statusText)
            .setSmallIcon(android.R.drawable.ic_btn_speak_now)
            .setOngoing(true)
            .setSilent(true)
            .setContentIntent(pendingIntent)
            .build()
    }

    private fun updateNotification() {
        val notification = createNotification()
        val manager = getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager
        manager.notify(NOTIFICATION_ID, notification)
    }

    private fun startListening() {
        isListening = true
        // Vosk integration will happen through Flutter's VoskService
        // Native service just manages lifecycle and notifications
    }

    private fun stopListening() {
        isListening = false
    }

    private fun startTimerUpdates() {
        if (isPremium) return
        
        timerJob = serviceScope.launch {
            while (isActive && remainingTimeMs > 0) {
                delay(60000) // Update every minute
                remainingTimeMs -= 60000
                
                if (remainingTimeMs > 0) {
                    updateNotification()
                }
            }
            
            if (remainingTimeMs <= 0) {
                notifyTimeLimitReached()
                stopSelf()
            }
        }
    }

    private fun scheduleLimitStop() {
        limitJob = serviceScope.launch {
            delay(NON_PREMIUM_LIMIT_MS)
            notifyTimeLimitReached()
            stopSelf()
        }
    }

    private fun notifyTimeLimitReached() {
        val notification = NotificationCompat.Builder(this, CHANNEL_ID)
            .setContentTitle("Лимит достигнут")
            .setContentText("Лимит 3 часа исчерпан. Перезапустите для продолжения.")
            .setSmallIcon(android.R.drawable.ic_dialog_info)
            .setAutoCancel(true)
            .build()
        
        val manager = getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager
        manager.notify(NOTIFICATION_ID + 1, notification)
    }

    private fun acquireWakeLock() {
        val powerManager = getSystemService(Context.POWER_SERVICE) as PowerManager
        wakeLock = powerManager.newWakeLock(
            PowerManager.PARTIAL_WAKE_LOCK,
            "Antimat::RecordingWakeLock"
        ).apply {
            setReferenceCounted(false)
            if (isPremium) {
                acquire()
            } else {
                acquire(NON_PREMIUM_LIMIT_MS)
            }
        }
    }

    private fun releaseWakeLock() {
        wakeLock?.let {
            if (it.isHeld) {
                it.release()
            }
        }
        wakeLock = null
    }
}
