// The released app's engine as one device, told what to do by lines on its input (pair.py). It is compiled with the released app's own
// android/engine-test, whose Device this is: its files are in memory, its keys in software, and its local network has nobody else on it.
import com.vulti.engine.*
import java.util.concurrent.LinkedBlockingQueue

object Peer {
    @JvmStatic fun main(args: Array<String>) {
        // The relay of tailcat that it would have measured as the nearest.
        if (!NEAR) { val region = Json.parse(java.io.File(args[0]).readText()) as Map<*, *>
        for ((n, v) in listOf("relay" to region, "relayAt" to System.currentTimeMillis())) Tailcat::class.java.getDeclaredField(n).also { it.isAccessible = true }.set(Tailcat, v) }
        Tailnet.testAddresses = emptyList()
        Iroh.off = false
        val d = Device("Released", LocalNet(), 60_000, if (NEAR) EngineConfig(tailcat = false) else EngineConfig(bindAddress = java.net.InetAddress.getLoopbackAddress()))
        println("open tailcat=${Tailcat.available} iroh=${Iroh.available}")
        var out = LinkedBlockingQueue<Outcome>()
        while (true) {
            val a = (readLine() ?: break).split("\t")
            println(try { when (a[0]) {
                "address" -> Iroh.split(d.vaults.tailcat()!!.address(waitMs = 30_000) ?: "").let { "${it.first != null} ${eventually(20_000) { Iroh.split(d.vaults.tailcat()!!.address() ?: "").second != null }}" }
                "setup" -> { d.setupQrs.clear(); out = d.async { d.biometrics(); it.hostSetup(d.vaults.locate(a[1]), 2) }; d.setupQrs.next().second }
                "host" -> { d.qrs.clear(); out = d.host(a[1]); d.qrs.next() }
                // Where the code says that its host is by iroh.
                "where" -> Iroh.split(readScan(a[1]).tailcat).second ?: ""
                "scan" -> { out = d.scan(a[1]); "scanned" }
                "made" -> when (val o = out.poll(60, java.util.concurrent.TimeUnit.SECONDS)) {
                    is Outcome.SetupDone -> { o.link?.close(); o.vault?.lock(); "made" }
                    is Outcome.SetupHosted -> { o.link?.close(); o.vault.lock(); "made" }
                    is Outcome.AddedHere -> "made"
                    else -> "no: $o"
                }
                "unlocked" -> out.poll(60, java.util.concurrent.TimeUnit.SECONDS).let { o -> if (o != null && d.adopt(o)) "unlocked ${d.link!!.way} ${d.link!!.route}" else "no: $o" }
                "add" -> { d.vault!!.add(a[1], a[2], a[3], a[4]); "added" }
                "edit" -> { val e = d.entries().first { it.host == a[1] }; d.vault!!.edit(e, e.host, e.username, a[2], e.notes, true); "changed" }
                "has" -> "${eventually(20_000) { d.entries().any { it.host == a[1] && it.username == a[2] && it.password == a[3] && it.notes == a[4] } }}"
                "count" -> "${d.entries().size}"
                "linked" -> "${d.link?.linked}"
                "lock" -> { d.lock(); "locked" }
                // What its own search finds now.
                "look" -> com.vulti.desktop.core.JmdnsHubFinder(300, 300).find().joinToString(" ") { "${it.name}@${it.address}" }
                "counts" -> NetTrial.line(NetTrial.Way.IROH) + "; " + NetTrial.line(NetTrial.Way.TAILCAT)
                else -> "?"
            } } catch (e: Throwable) { "threw $e" })
        }
        kotlin.system.exitProcess(0)
    }
}
