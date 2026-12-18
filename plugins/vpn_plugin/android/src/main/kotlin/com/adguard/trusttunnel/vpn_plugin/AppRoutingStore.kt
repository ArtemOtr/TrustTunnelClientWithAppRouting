package com.adguard.trusttunnel.vpn_plugin

import android.content.Context
import android.content.pm.PackageManager
import android.net.VpnService
import org.json.JSONArray
import org.json.JSONObject

/** One atomic preference record, also readable on an Android Always-On service start. */
class AppRoutingStore(private val context: Context) {
    private val prefs = context.getSharedPreferences("trusttunnel_app_routing", Context.MODE_PRIVATE)

    fun load(): AppRoutingPolicy {
        val raw = prefs.getString("policy", null) ?: return AppRoutingPolicy()
        val json = JSONObject(raw)
        val packages = json.getJSONArray("packages")
        return AppRoutingPolicy(json.getString("mode"), (0 until packages.length()).map { packages.getString(it) }.toSet())
    }

    fun save(policy: AppRoutingPolicy) {
        // Validate against the same package visibility used by the VPN service.
        policy.apply(context.packageName, installedPackages(), {}, {})
        val json = JSONObject().put("mode", policy.mode)
            .put("packages", JSONArray(policy.packages.sorted()))
        check(prefs.edit().putString("policy", json.toString()).commit()) { "Could not save app routing" }
    }

    private fun installedPackages(): Set<String> = context.packageManager
        .getInstalledApplications(PackageManager.GET_META_DATA)
        .filter { it.uid != context.applicationInfo.uid }
        .map { it.packageName }.toSet()

    fun validate() = load().apply(context.packageName, installedPackages(), {}, {})

    fun applyTo(builder: VpnService.Builder) {
        load().apply(
            context.packageName,
            installedPackages(),
            { builder.addAllowedApplication(it) },
            { builder.addDisallowedApplication(it) },
        )
    }
}
