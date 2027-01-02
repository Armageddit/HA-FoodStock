package com.foodstock.foodstockmobile

import android.content.Context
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
    }
}
