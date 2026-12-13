package com.example.smartspace_client

import android.app.Activity
import android.content.Intent
import com.google.android.gms.common.api.ResolvableApiException
import com.google.android.gms.location.LocationRequest
import com.google.android.gms.location.LocationServices
import com.google.android.gms.location.LocationSettingsRequest
import com.google.android.gms.location.Priority
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

class MainActivity : FlutterActivity() {
    companion object {
        private const val LOCATION_CHANNEL = "smartspace_client/location_settings"
        private const val REQUEST_CHECK_LOCATION_SETTINGS = 4102
    }

    private var pendingLocationResult: MethodChannel.Result? = null

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, LOCATION_CHANNEL)
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "requestLocationService" -> requestLocationService(result)
                    else -> result.notImplemented()
                }
            }
    }

    private fun completeLocationResult(status: String) {
        val pending = pendingLocationResult ?: return
        pendingLocationResult = null
        try {
            pending.success(status)
        } catch (_: Exception) {
        }
    }

    private fun requestLocationService(result: MethodChannel.Result) {
        if (pendingLocationResult != null) {
            result.error("ALREADY_PENDING", "Location settings request already in progress", null)
            return
        }

        val locationRequest = LocationRequest.Builder(Priority.PRIORITY_HIGH_ACCURACY, 10_000L)
            .setMinUpdateIntervalMillis(5_000L)
            .build()

        val settingsRequest = LocationSettingsRequest.Builder()
            .addLocationRequest(locationRequest)
            .setAlwaysShow(true)
            .build()

        pendingLocationResult = result

        val client = LocationServices.getSettingsClient(this)
        client.checkLocationSettings(settingsRequest)
            .addOnSuccessListener {
                completeLocationResult("enabled")
            }
            .addOnFailureListener { exception ->
                if (exception is ResolvableApiException && !isFinishing && !isDestroyed) {
                    try {
                        exception.startResolutionForResult(this, REQUEST_CHECK_LOCATION_SETTINGS)
                    } catch (e: Exception) {
                        completeLocationResult("unavailable")
                    }
                } else {
                    completeLocationResult("unavailable")
                }
            }
    }

    @Deprecated("Deprecated in Java")
    override fun onActivityResult(requestCode: Int, resultCode: Int, data: Intent?) {
        if (requestCode == REQUEST_CHECK_LOCATION_SETTINGS) {
            val pending = pendingLocationResult
            pendingLocationResult = null
            if (pending != null) {
                pending.success(if (resultCode == Activity.RESULT_OK) "enabled" else "denied")
                return
            }
        }
        super.onActivityResult(requestCode, resultCode, data)
    }

    override fun onDestroy() {
        completeLocationResult("unavailable")
        super.onDestroy()
    }
}
