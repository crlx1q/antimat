package com.antimat.app

import android.Manifest
import android.content.Context
import android.content.Intent
import android.content.pm.PackageManager
import android.os.Build
import androidx.core.app.ActivityCompat
import androidx.core.content.ContextCompat
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

class MainActivity: FlutterActivity() {
    private val CHANNEL = "com.antimat.app/recording"
    private val PERMISSION_REQUEST_CODE = 1001

    override fun provideFlutterEngine(context: Context): FlutterEngine? {
        val app = applicationContext as MainApplication
        return app.flutterEngine
    }

    override fun shouldDestroyEngineWithHost(): Boolean = false

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, CHANNEL).setMethodCallHandler { call, result ->
            when (call.method) {
                "startService" -> {
                    val isPremium = call.argument<Boolean>("isPremium") ?: false
                    val bannedWords = call.argument<List<String>>("bannedWords") ?: emptyList()
                    
                    if (checkPermissions()) {
                        startRecordingService(isPremium, bannedWords)
                        result.success(true)
                    } else {
                        requestPermissions()
                        result.error("PERMISSION_DENIED", "Microphone permission required", null)
                    }
                }
                "stopService" -> {
                    stopRecordingService()
                    result.success(true)
                }
                "isServiceRunning" -> {
                    val running = RecordingService.isRunning
                    result.success(running)
                }
                else -> result.notImplemented()
            }
        }
    }

    private fun checkPermissions(): Boolean {
        val micPermission = ContextCompat.checkSelfPermission(this, Manifest.permission.RECORD_AUDIO)
        val notificationPermission = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU) {
            ContextCompat.checkSelfPermission(this, Manifest.permission.POST_NOTIFICATIONS)
        } else {
            PackageManager.PERMISSION_GRANTED
        }
        return micPermission == PackageManager.PERMISSION_GRANTED && 
               notificationPermission == PackageManager.PERMISSION_GRANTED
    }

    private fun requestPermissions() {
        val permissions = mutableListOf(Manifest.permission.RECORD_AUDIO)
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU) {
            permissions.add(Manifest.permission.POST_NOTIFICATIONS)
        }
        ActivityCompat.requestPermissions(this, permissions.toTypedArray(), PERMISSION_REQUEST_CODE)
    }

    private fun startRecordingService(isPremium: Boolean, bannedWords: List<String>) {
        val intent = Intent(this, RecordingService::class.java).apply {
            putExtra("isPremium", isPremium)
            putStringArrayListExtra("bannedWords", ArrayList(bannedWords))
        }
        
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            startForegroundService(intent)
        } else {
            startService(intent)
        }
    }

    private fun stopRecordingService() {
        val intent = Intent(this, RecordingService::class.java)
        stopService(intent)
    }
}
