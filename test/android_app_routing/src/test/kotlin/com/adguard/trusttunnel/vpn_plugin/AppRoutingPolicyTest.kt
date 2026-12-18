package com.adguard.trusttunnel.vpn_plugin

import kotlin.test.*

class AppRoutingPolicyTest {
    private val own = "org.trusttunnel"
    private val installed = setOf(own, "org.browser", "org.chat")
    private val allowed = mutableListOf<String>()
    private val disallowed = mutableListOf<String>()
    private fun apply(policy: AppRoutingPolicy, available: Set<String> = installed) =
        policy.apply(own, available, { allowed.add(it) }, { disallowed.add(it) })

    @Test fun defaultPreservesUpstreamRouting() {
        apply(AppRoutingPolicy())
        assertEquals(listOf(own), disallowed)
        assertTrue(allowed.isEmpty())
    }
    @Test fun bypassNeverCallsAllow() {
        apply(AppRoutingPolicy(AppRoutingPolicy.BYPASS, setOf("org.browser")))
        assertEquals(setOf(own, "org.browser"), disallowed.toSet())
        assertTrue(allowed.isEmpty())
    }
    @Test fun onlyNeverCallsDisallow() {
        apply(AppRoutingPolicy(AppRoutingPolicy.ONLY, setOf("org.chat")))
        assertEquals(listOf("org.chat"), allowed)
        assertTrue(disallowed.isEmpty())
    }
    @Test fun emptyOnlyFailsBeforeTouchingBuilder() {
        assertFailsWith<IllegalArgumentException> { apply(AppRoutingPolicy(AppRoutingPolicy.ONLY)) }
        assertTrue(allowed.isEmpty() && disallowed.isEmpty())
    }
    @Test fun uninstalledOnlyFailsClosed() {
        assertFailsWith<IllegalArgumentException> {
            apply(AppRoutingPolicy(AppRoutingPolicy.ONLY, setOf("org.removed")))
        }
        assertTrue(allowed.isEmpty() && disallowed.isEmpty())
    }
    @Test fun removedPackagesAreIgnoredIfOtherSelectionsRemain() {
        apply(AppRoutingPolicy(AppRoutingPolicy.ONLY, setOf("org.removed", "org.chat")))
        assertEquals(listOf("org.chat"), allowed)
    }
    @Test fun ownPackageCannotEnterVpn() {
        apply(AppRoutingPolicy(AppRoutingPolicy.ONLY, setOf(own, "org.chat")))
        assertEquals(listOf("org.chat"), allowed)
    }
    @Test fun ownPackageAloneIsNotAValidAllowlist() {
        assertFailsWith<IllegalArgumentException> { apply(AppRoutingPolicy(AppRoutingPolicy.ONLY, setOf(own))) }
    }
    @Test fun missingBypassAppDoesNotBreakVpn() {
        apply(AppRoutingPolicy(packages = setOf("org.removed")))
        assertEquals(listOf(own), disallowed)
    }
    @Test fun invalidModeIsRejected() {
        assertFailsWith<IllegalArgumentException> { AppRoutingPolicy("unknown") }
    }
    @Test fun blankPackageIsRejected() {
        assertFailsWith<IllegalArgumentException> { AppRoutingPolicy(packages = setOf("")) }
    }
    @Test fun builderFailuresAreNotSwallowed() {
        assertFailsWith<IllegalStateException> {
            AppRoutingPolicy(AppRoutingPolicy.ONLY, setOf("org.chat"))
                .apply(own, installed, { error("app uninstalled during establishment") }, {})
        }
    }
}
