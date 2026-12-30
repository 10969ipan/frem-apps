package com.frem.frem

import android.app.Notification
import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.app.Service
import android.content.Context
import android.content.Intent
import android.content.pm.ServiceInfo
import android.os.Build
import io.flutter.plugin.common.BinaryMessenger
import io.flutter.plugin.common.MethodChannel

// Keep one foreground service alive across concurrent exports and nested batches.
internal class ExportChannel(private val context: Context, messenger: BinaryMessenger) {
    private val channel = MethodChannel(messenger, "com.frem.frem/export")
    private val intent = Intent(context, ExportService::class.java)
    private var active = 0

    init {
        channel.setMethodCallHandler { call, result ->
            try {
                when (call.method) {
                    "begin" -> {
                        if (active == 0) {
                            if (Build.VERSION.SDK_INT >= 26) context.startForegroundService(intent)
                            else context.startService(intent)
                        }
                        active++
                        result.success(true)
                    }
                    "end" -> {
                        if (active > 0 && --active == 0) context.stopService(intent)
                        result.success(null)
                    }
                    else -> result.notImplemented()
                }
            } catch (_: RuntimeException) {
                result.error("export_unavailable", "Foreground export unavailable", null)
            }
        }
    }

    fun close() {
        channel.setMethodCallHandler(null)
        if (active > 0) context.stopService(intent)
        active = 0
    }
}

// Rendering stays in the existing Dart worker while the app is minimized.
class ExportService : Service() {
    override fun onBind(intent: Intent?) = null

    override fun onCreate() {
        super.onCreate()
        val channelId = "photo_exports"
        val builder = if (Build.VERSION.SDK_INT >= 26) {
            getSystemService(NotificationManager::class.java).createNotificationChannel(
                NotificationChannel(channelId, "Frem", NotificationManager.IMPORTANCE_LOW)
            )
            Notification.Builder(this, channelId)
        } else {
            @Suppress("DEPRECATION")
            Notification.Builder(this)
        }
        val open = Intent(this, MainActivity::class.java).addFlags(Intent.FLAG_ACTIVITY_SINGLE_TOP)
        val notification = builder.setSmallIcon(android.R.drawable.stat_sys_upload)
            .setContentTitle("Frem")
            .setContentText(getString(R.string.export_running))
            .setContentIntent(PendingIntent.getActivity(this, 0, open, PendingIntent.FLAG_IMMUTABLE))
            .setOngoing(true).setProgress(0, 0, true).build()
        if (Build.VERSION.SDK_INT >= 35) {
            startForeground(42, notification, ServiceInfo.FOREGROUND_SERVICE_TYPE_MEDIA_PROCESSING)
        } else if (Build.VERSION.SDK_INT >= 29) {
            startForeground(42, notification, ServiceInfo.FOREGROUND_SERVICE_TYPE_DATA_SYNC)
        } else {
            startForeground(42, notification)
        }
    }

    override fun onStartCommand(intent: Intent?, flags: Int, startId: Int) = START_NOT_STICKY

    override fun onTimeout(startId: Int, fgsType: Int) {
        stopSelf()
    }
}
