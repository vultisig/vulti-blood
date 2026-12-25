package com.vulti.desktop.core
import java.util.concurrent.ConcurrentHashMap
import java.util.concurrent.atomic.AtomicInteger
import kotlin.concurrent.thread
import kotlin.test.Test
/** Not for the repository: what a query right after a lock says of a login's code. The numbers only. */
class CodeProbe {
    private class H : LoopbackHarness() {
        fun one(): String { try {
            val (d, _, _) = newVault()
            d.model.saveEntry(null, "site.com", "old", "p0", "", true, uniffi.vulti_ffi.totpFromSecret("JBSWY3DPEHPK3PXP", "Site", "old"))
            d.screen<Screen.Detail>("saved")
            d.lock()
            fun q() = d.model.browserActions.query("site.com").fold({ l -> l.singleOrNull()?.let { t -> t.totp?.let { "piece ${it.piece} whole=${it.piece.toInt() == 0 && it.secret.isNotEmpty()}" } ?: "no code" } ?: "${l.size} logins" }, { "error ${it.message}" })
            val first = q(); Thread.sleep(1_500)
            return "at once: $first; 1.5 s later: ${q()}"
        } finally { tearDown() } }
    }
    @Test fun codes() {
        val end = System.currentTimeMillis() + 150_000; val got = ConcurrentHashMap<String, AtomicInteger>()
        (1..6).map { thread { while (System.currentTimeMillis() < end) {
            val r = try { H().one() } catch (e: Throwable) { "test error: ${e.message?.take(60)}" }
            got.getOrPut(r) { AtomicInteger() }.incrementAndGet()
        } } }.forEach { it.join() }
        got.forEach { (k, n) -> System.err.println("CODE $n x $k") }
    }
}
