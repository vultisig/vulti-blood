// In place of desktop/core/Mdns.kt, and the only file of the original that is
// replaced: hosts come from the file VB_AGENTNET_PEERS names, not from the
// network. A line is `<instance name> <address> <port> <0|1>`; 1 is an
// automatic-sync host (TXT auto=1). The waits are those of the original.
package com.vulti.desktop.core

import com.vulti.engine.Advertiser
import com.vulti.engine.HubCandidate
import com.vulti.engine.HubFinder
import com.vulti.engine.SyncAdvertiser
import com.vulti.engine.SyncBrowser
import com.vulti.engine.SyncInstance
import java.io.File
import java.net.InetAddress
import java.net.InetSocketAddress
import kotlin.concurrent.thread

private fun peers(auto: Boolean): List<HubCandidate> = try {
    File(System.getenv("VB_AGENTNET_PEERS")).readLines().map { it.split(' ') }.filter { it.size == 4 && (it[3] == "1") == auto }
        .map { HubCandidate(it[0], InetSocketAddress(InetAddress.getByName(it[1]), it[2].toInt())) }
} catch (_: Exception) { emptyList() }

class JmdnsHubFinder(private val waitMs: Long = 1500, private val giveUpMs: Long = 8000) : HubFinder {
    override fun find(): List<HubCandidate> {
        val end = System.currentTimeMillis() + giveUpMs
        while (true) {
            val found = peers(false).distinctBy { it.address }
            if (found.isNotEmpty() || System.currentTimeMillis() >= end) return found
            Thread.sleep(waitMs)
        }
    }
}

class JmdnsSyncBrowser : SyncBrowser {
    @Volatile private var on: Any? = null
    override fun start(found: (SyncInstance) -> Unit, lost: (String) -> Unit) {
        val me = Any()
        on = me
        thread(name = "peers", isDaemon = true) {
            var seen = emptyMap<String, InetSocketAddress>()
            while (on === me) {
                val now = peers(true).associate { it.name to it.address }
                for (n in seen.keys) if (n !in now) lost(n)
                for ((n, a) in now) if (seen[n] != a) found(SyncInstance(n, a))
                seen = now
                Thread.sleep(100)
            }
        }
    }
    override fun stop() { on = null }
}

class JmdnsSyncAdvertiser : SyncAdvertiser {
    override fun start(instance: String, port: Int) {}
    override fun stop() {}
}

class JmdnsAdvertiser : Advertiser {
    override fun start(name: String, port: Int) {}
    override fun stop() {}
}
