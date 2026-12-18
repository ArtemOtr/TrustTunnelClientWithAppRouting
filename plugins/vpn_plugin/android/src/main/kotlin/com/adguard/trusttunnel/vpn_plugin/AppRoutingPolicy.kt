package com.adguard.trusttunnel.vpn_plugin

/** Pure policy; Android must never mix Builder's allowed and disallowed lists. */
data class AppRoutingPolicy(val mode: String = BYPASS, val packages: Set<String> = emptySet()) {
    init {
        require(mode == BYPASS || mode == ONLY) { "Unknown app routing mode" }
        require(packages.none { it.isBlank() }) { "Invalid package name" }
    }

    fun apply(
        ownPackage: String,
        installedPackages: Set<String>,
        allow: (String) -> Unit,
        disallow: (String) -> Unit,
    ) {
        val selected = (packages intersect installedPackages) - ownPackage
        if (mode == ONLY) {
            // An empty Android allowlist means ALL apps, not NO apps. Fail closed.
            require(selected.isNotEmpty()) { "Select at least one installed app for VPN" }
            selected.sorted().forEach(allow)
        } else {
            (selected + ownPackage).sorted().forEach(disallow)
        }
    }

    companion object {
        const val BYPASS = "bypass"
        const val ONLY = "only"
    }
}
