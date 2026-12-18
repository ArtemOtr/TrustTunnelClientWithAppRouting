package com.adguard.trusttunnel.vpn_plugin

import android.Manifest
import android.content.Context
import android.content.pm.ApplicationInfo
import android.content.pm.PackageManager
import android.os.Handler
import android.os.Looper
import io.flutter.plugin.common.BinaryMessenger
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel
import java.util.concurrent.Executors

/** Android-only API. Package queries and synchronous disk writes stay off the UI thread. */
class AppRoutingChannel(private val context: Context, messenger: BinaryMessenger) : MethodChannel.MethodCallHandler {
    private val channel = MethodChannel(messenger, "vpn_plugin/app_routing")
    private val executor = Executors.newSingleThreadExecutor()
    private val main = Handler(Looper.getMainLooper())
    private val store = AppRoutingStore(context)

    init { channel.setMethodCallHandler(this) }

    override fun onMethodCall(call: MethodCall, result: MethodChannel.Result) {
        executor.execute {
            try {
                val value: Any? = when (call.method) {
                    "getSettings" -> store.load().let { mapOf("mode" to it.mode, "packages" to it.packages.sorted()) }
                    "getApps" -> {
                        val pm = context.packageManager
                        pm.getInstalledApplications(PackageManager.GET_META_DATA)
                            .filter { it.uid != context.applicationInfo.uid &&
                                pm.checkPermission(Manifest.permission.INTERNET, it.packageName) == PackageManager.PERMISSION_GRANTED }
                            .map { mapOf(
                                "packageName" to it.packageName,
                                "name" to pm.getApplicationLabel(it).toString(),
                                "system" to (it.flags and ApplicationInfo.FLAG_SYSTEM != 0),
                            ) }
                            .sortedBy { (it["name"] as String).lowercase() }
                    }
                    "saveSettings" -> {
                        val mode = requireNotNull(call.argument<String>("mode"))
                        val packages = requireNotNull(call.argument<List<String>>("packages"))
                        store.save(AppRoutingPolicy(mode, packages.toSet()))
                        null
                    }
                    else -> { main.post { result.notImplemented() }; return@execute }
                }
                main.post { result.success(value) }
            } catch (e: Exception) {
                main.post { result.error("app_routing", e.message, null) }
            }
        }
    }

    fun dispose() {
        channel.setMethodCallHandler(null)
        executor.shutdown()
    }
}
