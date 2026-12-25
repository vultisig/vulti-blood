package com.vulti.desktop.core
import java.util.concurrent.atomic.AtomicInteger
import kotlin.concurrent.thread
import kotlin.test.Test
/** Not for the repository: setups over the loopback, PROBE_THREADS at a time for PROBE_SECONDS. */
class SetupProbe {
    private class H : LoopbackHarness() {
        fun one() { try { newVault() } finally { tearDown(); desks.clear(); phones.clear() } }
    }
    @Test fun setups() {
        val end = System.currentTimeMillis() + (System.getenv("PROBE_SECONDS") ?: "60").toLong() * 1000
        val n = AtomicInteger(); val bad = AtomicInteger()
        (1..(System.getenv("PROBE_THREADS") ?: "4").toInt()).map { t -> thread { while (System.currentTimeMillis() < end) {
            val k = n.incrementAndGet(); val t0 = System.currentTimeMillis()
            try { H().one() } catch (e: Throwable) { bad.incrementAndGet(); System.err.println("PROBE fail $k thread $t after ${System.currentTimeMillis() - t0} ms: ${e.message} ${e.stackTrace.firstOrNull { "TestSupport" in (it.fileName ?: "") }}") }
        } } }.forEach { it.join() }
        System.err.println("PROBE ${n.get()} setups, ${bad.get()} failed")
    }
}
