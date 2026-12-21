package com.absen.absen_mobile

import io.flutter.embedding.android.FlutterActivity

import android.content.Intent
import android.os.Build
import android.provider.Settings
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import org.json.JSONArray

class MainActivity : FlutterActivity() {
    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "absen/shifts")
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "sync" -> {
                        val items = JSONArray(call.arguments as String)
                        ShiftReceiver.replace(this, items)
                        result.success(ShiftReceiver.enabled(this))
                    }
                    "allow" -> {
                        if (Build.VERSION.SDK_INT >= 33 &&
                            checkSelfPermission(android.Manifest.permission.POST_NOTIFICATIONS) != 0 &&
                            !getSharedPreferences("shift", MODE_PRIVATE).getBoolean("asked", false)) {
                            getSharedPreferences("shift", MODE_PRIVATE).edit().putBoolean("asked", true).apply()
                            requestPermissions(arrayOf(android.Manifest.permission.POST_NOTIFICATIONS), 901)
                        } else if (Build.VERSION.SDK_INT >= 26) {
                            startActivity(Intent(Settings.ACTION_APP_NOTIFICATION_SETTINGS)
                                .putExtra(Settings.EXTRA_APP_PACKAGE, packageName))
                        } else {
                            startActivity(Intent(Settings.ACTION_APPLICATION_DETAILS_SETTINGS,
                                android.net.Uri.parse("package:$packageName")))
                        }
                        result.success(null)
                    }
                    else -> result.notImplemented()
                }
            }
    }
}
