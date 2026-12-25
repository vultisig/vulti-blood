package com.vulti.desktop.core
import java.util.concurrent.ConcurrentHashMap
import java.util.concurrent.atomic.AtomicInteger
import kotlin.concurrent.thread
import kotlin.test.Test
/** Not for the repository. browserFillsTheCodeOnlyWhileUnlocked, over and over: what the browser gets after a lock. No code or secret is printed. */
class CodeProbe {
    private class H : LoopbackHarness() {
        fun one(): String { try {
            val (d, _, _) = newVault()
            d.model.saveEntry(null, "site.com", "old", "p0", "", true, uniffi.vulti_ffi.totpFromSecret("JBSWY3DPEHPK3PXP", "Site", "old"))
            d.screen<Screen.Detail>("saved")
            val open = d.model.browserActions.query("site.com").getOrThrow().single()
            if (open.totp?.let { it.piece.toInt() == 0 && it.secret.isNotEmpty() } != true) return "unlocked: no whole code"
            d.lock()
            fun q(): String = d.model.browserActions.query("site.com").fold({ l ->
                val c = l.singleOrNull() ?: return@fold "${l.size} logins"
                val t = c.totp; val page = BrowserRequests.credential(c)
                "piece=${t?.piece} length=${t?.secret?.length} equalsWhole=${t != null && t.secret == open.totp!!.secret} page: code=${page.containsKey("totp")} elsewhere=${page["codeElsewhere"]}"
            }, { "error ${it.message}" })
            val first = q(); Thread.sleep(400); val second = q()
            return if (first == second) first else "FIRST $first THEN $second"
        } finally { tearDown() } }
    }
    @Test fun codes() {
        val tries = System.getenv("PROBE_TRIES").toInt(); val end = System.currentTimeMillis() + System.getenv("PROBE_SECONDS").toLong() * 1000
        val got = ConcurrentHashMap<String, AtomicInteger>(); val n = AtomicInteger()
        (1..System.getenv("PROBE_THREADS").toInt()).map { thread { while (System.currentTimeMillis() < end && n.incrementAndGet() <= tries) {
            val r = try { H().one() } catch (e: Throwable) { "test error: ${e.message?.take(60)}" }
            if (got.getOrPut(r) { AtomicInteger() }.incrementAndGet() == 1) System.err.println("CODE new at ${n.get()}: $r")
        } } }.forEach { it.join() }
        got.forEach { (k, c) -> System.err.println("CODE $c x $k") }
        System.err.println("CODE end")
    }
}
