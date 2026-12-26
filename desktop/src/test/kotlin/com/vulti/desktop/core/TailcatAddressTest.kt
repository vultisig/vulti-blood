package com.vulti.desktop.core

import com.vulti.engine.Iroh
import com.vulti.engine.Tailcat
import com.vulti.engine.TailcatAddress
import com.vulti.engine.TailcatNode
import java.net.InetAddress
import java.net.ServerSocket
import java.net.SocketTimeoutException
import java.util.Base64
import kotlin.test.Test
import kotlin.test.assertEquals
import kotlin.test.assertFalse
import kotlin.test.assertNull
import kotlin.test.assertTrue

/**
 * What of a received address reaches tailcat (engine/TailcatAddress.kt). The
 * addresses are tailcat v0.8.0's own ([Addr]), from published test keys (0x11
 * and 0x22 repeated), changed by hand where it says so.
 */
class TailcatAddressTest {
    private val ours = { host: String -> host.endsWith(".ipn.dev") }

    private val taken = mapOf(
        "plain" to
            "tcpGFwWCB7TpCbvn_-RMRloiADfWCO41iX0x75cvB_dIkssPc_E2FrWCAvyn8NlZs9VXNL-Liu_GJpsXFAI7Ev2Tws42VIfpENK2FxWCAiIiIiIiIiIiIiIiIiIiIiIiIiIiIiIiIiIiIiIiIiImFygaFhToGjYWhudGMzMDJhLmlwbi5kZXZhNGkxOTIuMC4yLjdhNmsyMDAxOmRiODo6Nw",
        "two" to
            "tcpGFwWCB7TpCbvn_-RMRloiADfWCO41iX0x75cvB_dIkssPc_E2FrWCAvyn8NlZs9VXNL-Liu_GJpsXFAI7Ev2Tws42VIfpENK2FxWCAiIiIiIiIiIiIiIiIiIiIiIiIiIiIiIiIiIiIiIiIiImFygaFhToKjYWhudGMzMDJhLmlwbi5kZXZhNGkxOTIuMC4yLjdhNmsyMDAxOmRiODo6N6RhaG50YzMwMmIuaXBuLmRldmE2ZG5vbmVhcyBhZBkg-w",
        "withVn" to
            "tcpWFwWCB7TpCbvn_-RMRloiADfWCO41iX0x75cvB_dIkssPc_E2FrWCAvyn8NlZs9VXNL-Liu_GJpsXFAI7Ev2Tws42VIfpENK2FxWCAiIiIiIiIiIiIiIiIiIiIiIiIiIiIiIiIiIiIiIiIiImFygaFhToGjYWhudGMzMDJhLmlwbi5kZXZhNGkxOTIuMC4yLjdhNmsyMDAxOmRiODo6N2J2bmd2bmFiY2Qs",
    )

    private val refused = mapOf(
        "another relay" to
            "tcpGFwWCB7TpCbvn_-RMRloiADfWCO41iX0x75cvB_dIkssPc_E2FrWCAvyn8NlZs9VXNL-Liu_GJpsXFAI7Ev2Tws42VIfpENK2FxWCAiIiIiIiIiIiIiIiIiIiIiIiIiIiIiIiIiIiIiIiIiImFygaFhToGjYWhtcmVsYXkuZXhhbXBsZWE0aTE5Mi4wLjIuN2E2azIwMDE6ZGI4Ojo3",
        "another relay second" to
            "tcpGFwWCB7TpCbvn_-RMRloiADfWCO41iX0x75cvB_dIkssPc_E2FrWCAvyn8NlZs9VXNL-Liu_GJpsXFAI7Ev2Tws42VIfpENK2FxWCAiIiIiIiIiIiIiIiIiIiIiIiIiIiIiIiIiIiIiIiIiImFygaFhToKjYWhudGMzMDJhLmlwbi5kZXZhNGkxOTIuMC4yLjdhNmsyMDAxOmRiODo6N6NhaG1yZWxheS5leGFtcGxlYTRpMTkyLjAuMi43YTZrMjAwMTpkYjg6Ojc",
        "a name that only looks like one of ours" to
            "tcpGFwWCB7TpCbvn_-RMRloiADfWCO41iX0x75cvB_dIkssPc_E2FrWCAvyn8NlZs9VXNL-Liu_GJpsXFAI7Ev2Tws42VIfpENK2FxWCAiIiIiIiIiIiIiIiIiIiIiIiIiIiIiIiIiIiIiIiIiImFygaFhToGjYWh1aXBuLmRldi5yZWxheS5leGFtcGxlYTRpMTkyLjAuMi43YTZrMjAwMTpkYjg6Ojc",
        "and another" to
            "tcpGFwWCB7TpCbvn_-RMRloiADfWCO41iX0x75cvB_dIkssPc_E2FrWCAvyn8NlZs9VXNL-Liu_GJpsXFAI7Ev2Tws42VIfpENK2FxWCAiIiIiIiIiIiIiIiIiIiIiIiIiIiIiIiIiIiIiIiIiImFygaFhToGjYWhudGMzMDJhLWlwbi5kZXZhNGkxOTIuMC4yLjdhNmsyMDAxOmRiODo6Nw",
        "the certificate check turned off" to
            "tcpGFwWCB7TpCbvn_-RMRloiADfWCO41iX0x75cvB_dIkssPc_E2FrWCAvyn8NlZs9VXNL-Liu_GJpsXFAI7Ev2Tws42VIfpENK2FxWCAiIiIiIiIiIiIiIiIiIiIiIiIiIiIiIiIiIiIiIiIiImFygaFhToGkYWhudGMzMDJhLmlwbi5kZXZhNGkxOTIuMC4yLjdhNmsyMDAxOmRiODo6N2F49Q",
        "the same, under a key tailcat takes for it" to
            "tcpGFwWCB7TpCbvn_-RMRloiADfWCO41iX0x75cvB_dIkssPc_E2FrWCAvyn8NlZs9VXNL-Liu_GJpsXFAI7Ev2Tws42VIfpENK2FxWCAiIiIiIiIiIiIiIiIiIiIiIiIiIiIiIiIiIiIiIiIiImFygaFhToGkYVj1YWhudGMzMDJhLmlwbi5kZXZhNGkxOTIuMC4yLjdhNmsyMDAxOmRiODo6Nw",
        "another certificate accepted" to
            "tcpGFwWCB7TpCbvn_-RMRloiADfWCO41iX0x75cvB_dIkssPc_E2FrWCAvyn8NlZs9VXNL-Liu_GJpsXFAI7Ev2Tws42VIfpENK2FxWCAiIiIiIiIiIiIiIiIiIiIiIiIiIiIiIiIiIiIiIiIiImFygaFhToGkYWhudGMzMDJhLmlwbi5kZXZhdG1zaGEyNTYtcmF3OjAwYTRpMTkyLjAuMi43YTZrMjAwMTpkYjg6Ojc",
        "the other handshake" to
            "tcpWFwWCB7TpCbvn_-RMRloiADfWCO41iX0x75cvB_dIkssPc_E2FrWCAvyn8NlZs9VXNL-Liu_GJpsXFAI7Ev2Tws42VIfpENK2FxUCIiIiIiIiIiIiIiIiIiIiJhefVhcoGhYU6Bo2FobnRjMzAyYS5pcG4uZGV2YTRpMTkyLjAuMi43YTZrMjAwMTpkYjg6Ojc",
        "a region by number only" to
            "tcpGFwWCB7TpCbvn_-RMRloiADfWCO41iX0x75cvB_dIkssPc_E2FrWCAvyn8NlZs9VXNL-Liu_GJpsXFAI7Ev2Tws42VIfpENK2FxWCAiIiIiIiIiIiIiIiIiIiIiIiIiIiIiIiIiIiIiIiIiImFpGQEu",
        "no disco key" to
            "tco2FwWCB7TpCbvn_-RMRloiADfWCO41iX0x75cvB_dIkssPc_E2FxWCAiIiIiIiIiIiIiIiIiIiIiIiIiIiIiIiIiIiIiIiIiImFygaFhToGjYWhudGMzMDJhLmlwbi5kZXZhNGkxOTIuMC4yLjdhNmsyMDAxOmRiODo6Nw",
        "no pre-shared key" to
            "tco2FwWCB7TpCbvn_-RMRloiADfWCO41iX0x75cvB_dIkssPc_E2FrWCAvyn8NlZs9VXNL-Liu_GJpsXFAI7Ev2Tws42VIfpENK2FygaFhToGjYWhudGMzMDJhLmlwbi5kZXZhNGkxOTIuMC4yLjdhNmsyMDAxOmRiODo6Nw",
        "a key of zeros" to
            "tcpGFwWCAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAGFrWCAvyn8NlZs9VXNL-Liu_GJpsXFAI7Ev2Tws42VIfpENK2FxWCAiIiIiIiIiIiIiIiIiIiIiIiIiIiIiIiIiIiIiIiIiImFygaFhToGjYWhudGMzMDJhLmlwbi5kZXZhNGkxOTIuMC4yLjdhNmsyMDAxOmRiODo6Nw",
        "a byte after the end" to
            "tcpGFwWCB7TpCbvn_-RMRloiADfWCO41iX0x75cvB_dIkssPc_E2FrWCAvyn8NlZs9VXNL-Liu_GJpsXFAI7Ev2Tws42VIfpENK2FxWCAiIiIiIiIiIiIiIiIiIiIiIiIiIiIiIiIiIiIiIiIiImFygaFhToGjYWhudGMzMDJhLmlwbi5kZXZhNGkxOTIuMC4yLjdhNmsyMDAxOmRiODo6NwA",
        "a second key in the other case" to
            "tcpWFwWCB7TpCbvn_-RMRloiADfWCO41iX0x75cvB_dIkssPc_E2FrWCAvyn8NlZs9VXNL-Liu_GJpsXFAI7Ev2Tws42VIfpENK2FxWCAiIiIiIiIiIiIiIiIiIiIiIiIiIiIiIiIiIiIiIiIiImFygaFhToGjYWhudGMzMDJhLmlwbi5kZXZhNGkxOTIuMC4yLjdhNmsyMDAxOmRiODo6N2FLWCAzMzMzMzMzMzMzMzMzMzMzMzMzMzMzMzMzMzMzMzMzMw",
        "and one that folds to it" to
            "tcpWFwWCB7TpCbvn_-RMRloiADfWCO41iX0x75cvB_dIkssPc_E2FrWCAvyn8NlZs9VXNL-Liu_GJpsXFAI7Ev2Tws42VIfpENK2FxWCAiIiIiIiIiIiIiIiIiIiIiIiIiIiIiIiIiIiIiIiIiImFygaFhToGjYWhudGMzMDJhLmlwbi5kZXZhNGkxOTIuMC4yLjdhNmsyMDAxOmRiODo6N2PihKpYIDMzMzMzMzMzMzMzMzMzMzMzMzMzMzMzMzMzMzMzMzMz",
        "a key twice" to
            "tcpWFwWCB7TpCbvn_-RMRloiADfWCO41iX0x75cvB_dIkssPc_E2FrWCAvyn8NlZs9VXNL-Liu_GJpsXFAI7Ev2Tws42VIfpENK2FxWCAiIiIiIiIiIiIiIiIiIiIiIiIiIiIiIiIiIiIiIiIiImFygaFhToGjYWhudGMzMDJhLmlwbi5kZXZhNGkxOTIuMC4yLjdhNmsyMDAxOmRiODo6N2FwWCAzMzMzMzMzMzMzMzMzMzMzMzMzMzMzMzMzMzMzMzMzMw",
        "cut short" to
            "tcpGFwWCB7TpCbvn_-RMRloiADfWCO41iX0x75cvB_dIkssPc_E2FrWCAvyn8NlZs9VXNL-Liu_GJpsXFAI7Ev2Tws42VIfpENK2FxWCAiIiIiIiIiIiIiIiIiIiIiIiIiIiIiIiIiIiIiIiIiImFygaFhToGjYWhudGMzMDJhLmlwbi5kZXZhNGkxOTIuMC4yLjdhNmsyMDAxOmRiOA",
    )

    @Test fun `an address a device's server makes may be dialed`() {
        for ((what, tc) in taken) assertTrue(TailcatAddress.allowed(tc, ours), what)
        assertEquals(listOf("tc302a.ipn.dev", "tc302b.ipn.dev"), TailcatAddress.hosts(taken.getValue("two")))
        // The iroh address inside, as the app puts it there; and taken apart again.
        val joined = Iroh.join(taken.getValue("plain"), "vn" + "ab".repeat(32) + ",https://relay.example./")!!
        assertTrue(joined != taken["plain"] && TailcatAddress.allowed(joined, ours))
        assertTrue(TailcatAddress.allowed(Iroh.split(joined).first!!, ours))
    }

    @Test fun `any other is refused`() {
        for ((what, tc) in refused) assertFalse(TailcatAddress.allowed(tc, ours), what)
        val good = taken.getValue("plain")
        for (tc in listOf("", "t", "tc", "tcoQ", "tcoQA", "tcABC", "vnabc", "$good=", good.take(9) + "\n" + good.drop(9), "tc+" + good.drop(3), "tc" + "A".repeat(599)))
            assertFalse(TailcatAddress.allowed(tc, ours), tc.take(12))
    }

    @Test fun `no damaged address does more than be refused`() {
        val good = Base64.getUrlDecoder().decode(taken.getValue("withVn").drop(2))
        for (i in good.indices) for (b in 0..255) {
            val bytes = good.copyOf().also { it[i] = b.toByte() }
            // Whatever is still taken names only relays of ours.
            TailcatAddress.hosts("tc" + Base64.getUrlEncoder().withoutPadding().encodeToString(bytes))?.let { assertTrue(it.isNotEmpty()) }
        }
        for (n in good.indices) assertNull(TailcatAddress.hosts("tc" + Base64.getUrlEncoder().withoutPadding().encodeToString(good.copyOf(n))))
    }

    @Test fun `a relay of the map is known, one under tailcat's domain without it`() {
        val map = listOf(mapOf("Nodes" to listOf(mapOf("HostName" to "Relay.Example"), mapOf("HostName" to ""))), mapOf("Nodes" to null))
        assertEquals(setOf("relay.example"), Tailcat.relayHosts(map))
        assertTrue(Tailcat.knownRelay("tc302a.ipn.dev"))
        assertTrue(TailcatAddress.allowed(refused.getValue("another relay")) { it in Tailcat.relayHosts(map) })
    }

    @Test fun `an address that is kept is not dropped for what a dial refuses`() {
        for (tc in taken.values + refused.values) assertEquals(tc, Tailcat.parse(tc))
    }

    /** With the real library (scripts/build-tailcat.sh host), else nothing to see: a relay that an address names, here on loopback, is not contacted. */
    @Test fun `a refused address's relay hears nothing`() {
        org.junit.jupiter.api.Assumptions.assumeTrue(Tailcat.available, "libtailcat is not built")
        ServerSocket(0, 5, InetAddress.getByName("127.0.0.1")).use { relay ->
            relay.soTimeout = 3_000
            // The certificate check off, and a relay of the address's own.
            val port = relay.localPort
            val node = byteArrayOf(0xa5.toByte()) + text("h") + text("127.0.0.1") + text("4") + text("127.0.0.1") + text("6") + text("none") +
                text("d") + byteArrayOf(0x19, (port shr 8).toByte(), port.toByte()) + text("x") + byteArrayOf(0xf5.toByte())
            val plain = Base64.getUrlDecoder().decode(taken.getValue("plain").drop(2))
            val start = String(plain, Charsets.ISO_8859_1).indexOf("\u0061N\u0081") + 3
            val tc = "tc" + Base64.getUrlEncoder().withoutPadding().encodeToString(plain.copyOf(start) + node)
            assertNull(TailcatNode.of(MemoryStore())!!.dial(tc, Tailcat.QR_PORT, 2_000))
            val reached = try { relay.accept().close(); true } catch (_: SocketTimeoutException) { false }
            assertFalse(reached, "the relay in the address was contacted")
        }
    }

    private fun text(s: String) = byteArrayOf((0x60 + s.length).toByte()) + s.toByteArray()
}
