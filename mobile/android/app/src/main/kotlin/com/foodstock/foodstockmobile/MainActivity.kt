package com.foodstock.foodstockmobile

import android.content.Context
import android.content.pm.PackageManager
import android.net.ConnectivityManager
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

class MainActivity : FlutterActivity() {
    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        // Gegenseite: lib/services/network.dart
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "foodstock/network").setMethodCallHandler { call, result ->
            if (call.method == "isMetered") {
                val networks = getSystemService(Context.CONNECTIVITY_SERVICE) as ConnectivityManager
                result.success(networks.isActiveNetworkMetered)
            } else {
                result.notImplemented()
            }
        }
        // Gegenseite: lib/scan/plugin_camera_driver.dart
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "foodstock/camera").setMethodCallHandler { call, result ->
            if (call.method == "hasLight") {
                result.success(packageManager.hasSystemFeature(PackageManager.FEATURE_CAMERA_FLASH))
            } else {
                result.notImplemented()
            }
        }
    }
}
