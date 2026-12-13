package com.example.smartspace_admin

import android.app.KeyguardManager
import android.app.NotificationManager
import android.content.Context
import android.content.Intent
import android.net.Uri
import android.os.Build
import android.os.Bundle
import android.provider.Settings
import android.view.WindowManager
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import java.util.UUID

class MainActivity : FlutterActivity() {
    companion object {
        private const val CHANNEL = "smartspace_admin/sos_alert"
        private const val EXTRA_SOS_PAYLOAD = "smartspace_sos_payload"
        private const val EXTRA_INTERNAL_NONCE = "smartspace_sos_internal_nonce"
        private val INTERNAL_NONCE: String = UUID.randomUUID().toString()
    }

    private var methodChannel: MethodChannel? = null
    private var pendingSosPayload: String? = null

    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        val payload = captureSosIntent(intent)
        if (payload.isNullOrEmpty()) {
            applyEmergencyWindowFlags(false)
        }
    }

    override fun onNewIntent(intent: Intent) {
        super.onNewIntent(intent)
        setIntent(intent)
        val payload = captureSosIntent(intent)
        if (!payload.isNullOrEmpty()) {
            val ch = methodChannel
            if (ch != null) {
                ch.invokeMethod("onSosIntent", payload)
                pendingSosPayload = null
            }
        }
    }

    private fun captureSosIntent(intent: Intent?): String? {
        val nonce = intent?.getStringExtra(EXTRA_INTERNAL_NONCE)
        if (nonce != INTERNAL_NONCE) {
            return null
        }
        val payload = intent.getStringExtra(EXTRA_SOS_PAYLOAD)
        if (!payload.isNullOrEmpty()) {
            pendingSosPayload = payload
            applyEmergencyWindowFlags(true)
            return payload
        }
        return null
    }

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        methodChannel = MethodChannel(flutterEngine.dartExecutor.binaryMessenger, CHANNEL).also { ch ->
            ch.setMethodCallHandler { call, result ->
                when (call.method) {
                    "canUseFullScreenIntent" -> {
                        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.UPSIDE_DOWN_CAKE) {
                            val nm = getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager
                            result.success(nm.canUseFullScreenIntent())
                        } else {
                            result.success(true)
                        }
                    }

                    "openFullScreenIntentSettings" -> {
                        try {
                            val intent = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.UPSIDE_DOWN_CAKE) {
                                Intent(
                                    Settings.ACTION_MANAGE_APP_USE_FULL_SCREEN_INTENT,
                                    Uri.parse("package:$packageName")
                                )
                            } else {
                                Intent(Settings.ACTION_APP_NOTIFICATION_SETTINGS).apply {
                                    putExtra(Settings.EXTRA_APP_PACKAGE, packageName)
                                }
                            }
                            intent.addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
                            startActivity(intent)
                            result.success(true)
                        } catch (_: Exception) {
                            result.success(false)
                        }
                    }

                    "canDrawOverlays" -> {
                        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.M) {
                            result.success(Settings.canDrawOverlays(this))
                        } else {
                            result.success(true)
                        }
                    }

                    "openOverlaySettings" -> {
                        try {
                            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.M) {
                                val intent = Intent(
                                    Settings.ACTION_MANAGE_OVERLAY_PERMISSION,
                                    Uri.parse("package:$packageName")
                                )
                                intent.addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
                                startActivity(intent)
                            }
                            result.success(true)
                        } catch (_: Exception) {
                            result.success(false)
                        }
                    }

                    "setEmergencyLockscreenFlags" -> {
                        val enable = call.argument<Boolean>("enable") ?: false
                        applyEmergencyWindowFlags(enable)
                        result.success(true)
                    }

                    "bringToFront" -> {
                        val payload = call.argument<String>("payload")
                        try {
                            applyEmergencyWindowFlags(true)
                            val launchIntent = Intent(this, MainActivity::class.java).apply {
                                addFlags(
                                    Intent.FLAG_ACTIVITY_NEW_TASK or
                                        Intent.FLAG_ACTIVITY_SINGLE_TOP or
                                        Intent.FLAG_ACTIVITY_REORDER_TO_FRONT
                                )
                                if (!payload.isNullOrEmpty()) {
                                    putExtra(EXTRA_SOS_PAYLOAD, payload)
                                    putExtra(EXTRA_INTERNAL_NONCE, INTERNAL_NONCE)
                                }
                            }
                            startActivity(launchIntent)
                            result.success(true)
                        } catch (_: Exception) {
                            result.success(false)
                        }
                    }

                    "consumePendingSosPayload" -> {
                        val payload = pendingSosPayload
                        pendingSosPayload = null
                        result.success(payload)
                    }

                    else -> result.notImplemented()
                }
            }
        }
    }

    @Suppress("DEPRECATION")
    private fun applyEmergencyWindowFlags(enable: Boolean) {
        runOnUiThread {
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O_MR1) {
                setShowWhenLocked(enable)
                setTurnScreenOn(enable)
                if (enable) {
                    val km = getSystemService(Context.KEYGUARD_SERVICE) as? KeyguardManager
                    km?.requestDismissKeyguard(this, null)
                }
            } else {
                if (enable) {
                    window.addFlags(
                        WindowManager.LayoutParams.FLAG_SHOW_WHEN_LOCKED or
                            WindowManager.LayoutParams.FLAG_TURN_SCREEN_ON
                    )
                } else {
                    window.clearFlags(
                        WindowManager.LayoutParams.FLAG_SHOW_WHEN_LOCKED or
                            WindowManager.LayoutParams.FLAG_TURN_SCREEN_ON
                    )
                }
            }
        }
    }
}
