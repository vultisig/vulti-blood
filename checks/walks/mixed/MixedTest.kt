// The released app beside the Blood app: the frames of one go by TCP, those of the other by files in a folder (app.link.Shelf).
package com.vulti.desktop.core

import com.vulti.engine.HubCandidate
import com.vulti.engine.Outcome
import java.io.DataInputStream
import java.io.DataOutputStream
import java.io.EOFException
import java.net.InetAddress
import java.net.InetSocketAddress
import java.net.ServerSocket
import java.net.Socket
import java.nio.file.Files
import java.nio.file.Path
import java.nio.file.StandardCopyOption
import java.util.concurrent.ConcurrentHashMap
import java.util.concurrent.TimeUnit
import javax.imageio.ImageIO
import kotlin.concurrent.thread
import kotlin.test.Test
import kotlin.test.assertEquals
import kotlin.test.assertTrue

class Bridge(private val link: Path, private val net: LocalNet) : AutoCloseable {
    @Volatile private var over = false
    private val seen = ConcurrentHashMap.newKeySet<String>()
    private val server = ServerSocket(0, 50, InetAddress.getLoopbackAddress())
    val port get() = server.localPort
    @Volatile var frames = 0
    init {
        Files.createDirectories(link)
        // A Blood guest: its first frame says it is there, and the released host is whoever is advertised.
        thread(isDaemon = true) { while (!over) {
            link.toFile().list()?.filter { it.endsWith(".guest.0") }?.forEach { f ->
                val sid = f.removeSuffix(".guest.0")
                val at = net.advertised.filter { it.key != "Blood" && !net.autoAds.containsKey(it.key) }.values.firstOrNull()
                if (at != null && seen.add(sid)) thread(isDaemon = true) {
                    val s = Socket(); s.connect(InetSocketAddress(at.address, at.port), 3000); pump(sid, s, false)
                }
            }
            Thread.sleep(5)
        } }
        // A released guest of a Blood host.
        thread(isDaemon = true) { while (!over) {
            val s = try { server.accept() } catch (_: Exception) { break }
            thread(isDaemon = true) {
                try {
                    val i = DataInputStream(s.getInputStream()); val first = frame(i)
                    val sid = Regex("\"sid\"\\s*:\\s*\"([0-9a-f]+)\"").find(String(first))!!.groupValues[1]
                    seen.add(sid); put(sid, "guest", 0, first); pump(sid, s, true, i, 1)
                } catch (_: Exception) { s.close() }
            }
        } }
    }
    /** The Blood app shows a code. */
    fun hosts(on: Boolean) { if (on) net.advertised["Blood"] = InetSocketAddress(InetAddress.getLoopbackAddress(), port) else net.advertised.remove("Blood") }
    private fun frame(i: DataInputStream): ByteArray { val n = i.readInt(); check(n ushr 24 == 0) { "a raw frame, which nobody asked for" }; return ByteArray(n).also { i.readFully(it) } }
    private fun put(sid: String, side: String, n: Int, b: ByteArray) {
        val t = Files.createTempFile(link, ".in", ""); Files.write(t, b); Files.move(t, link.resolve("$sid.$side.$n"), StandardCopyOption.ATOMIC_MOVE); frames++
    }
    private fun pump(sid: String, s: Socket, bloodHosts: Boolean, given: DataInputStream? = null, from: Int = 0) {
        val (blood, released) = if (bloodHosts) "host" to "guest" else "guest" to "host"
        thread(isDaemon = true) { try {
            val o = DataOutputStream(s.getOutputStream()); var n = 0
            while (!over && !s.isClosed) {
                val f = link.resolve("$sid.$blood.$n")
                if (!Files.exists(f)) { Thread.sleep(2); continue }
                val b = Files.readAllBytes(f); Files.delete(f); o.writeInt(b.size); o.write(b); o.flush(); n++; frames++
            }
        } catch (_: Exception) { } }
        try { val i = given ?: DataInputStream(s.getInputStream()); var n = from; while (true) put(sid, released, n++, frame(i)) } catch (_: EOFException) { } catch (_: java.net.SocketException) { }
    }
    override fun close() { over = true; server.close() }
}

/** The Blood app as a program, a script at a time; what it has stays in its folder. */
class Blood(private val dir: Path, private val name: String, private val link: Path) {
    private var n = 0
    val logs = StringBuilder()
    inner class Run(private val p: Process, private val out: Path, private val which: String) {
        fun end(seconds: Long = 90): String {
            val good = p.waitFor(seconds, TimeUnit.SECONDS); if (!good) p.destroyForcibly().waitFor()
            val t = Files.readString(out); logs.append("--- $name $which\n$t\n")
            check(good) { "$name $which did not end:\n$t" }
            check(t.lines().none { it.startsWith("FAIL") } && "blood trap" !in t) { "$name $which:\n$t" }
            return t
        }
    }
    fun start(which: String, script: String): Run {
        val f = dir.resolve("s${++n}.txt"); Files.writeString(f, script.trimIndent().lines().joinToString("\n") { it.trim().replace(" | ", "\t") } + "\nend\n")
        val out = dir.resolve("s$n.log")
        val b = ProcessBuilder(System.getenv("MIX_UI"), "walk", dir.toString(), f.toString()).redirectErrorStream(true).redirectOutput(out.toFile())
        b.environment()["VULTI_NAME"] = name; b.environment()["VULTI_LINK"] = link.toString()
        return Run(b.start(), out, which)
    }
    fun run(which: String, script: String) = start(which, script).end()
    fun shows(qr: String, file: String) {
        val t = dir.resolve("$file.part"); ImageIO.write(QrCodes.image(QrCodes.matrix(qr)), "png", t.toFile()); Files.move(t, dir.resolve(file), StandardCopyOption.ATOMIC_MOVE)
    }
    fun code(file: String): String {
        check(eventually(40_000) { Files.exists(dir.resolve(file)) }) { "$name shows no code" }; Thread.sleep(150)
        return QrCodes.decode(ImageIO.read(dir.resolve(file).toFile()))!!
    }
}

interface Member { fun join(qr: String): () -> Unit; fun add(site: String, user: String, pw: String); fun get(site: String): String }

class MixedTest : LoopbackHarness() {
    private val root: Path = Files.createDirectories(Path.of(System.getenv("MIX_DIR")))
    private val link: Path = Files.createTempDirectory(root, "link")
    private val bridge = Bridge(link, net)

    private fun released(name: String) = object : Member {
        val p = phone(name)
        override fun join(qr: String): () -> Unit { val q = p.joinShare(qr); return { val o = q.next(60); assertTrue(o is Outcome.SharedBy, "$o") } }
        override fun add(site: String, user: String, pw: String) { p.addLocked(site, user, pw) }
        override fun get(site: String) = p.get(site).map { "${it.username} ${it.password}" }.sorted().toString()
    }
    private fun blood(name: String) = object : Member {
        val b = Blood(Files.createTempDirectory(root, "member"), name, link); var n = 0
        override fun join(qr: String): () -> Unit {
            val f = "code${++n}.png"; b.shows(qr, f)
            val r = b.start("scans", "wait | locked | 8\ndrop | $f\nwait | finished | 30\ntree\npress | Done\nsleep | 0.5\nwait | locked | 5")
            return { r.end() }
        }
        override fun add(site: String, user: String, pw: String) {
            b.run("adds $site", "wait | locked | 8\nnav | add\nsleep | 0.3\ntype | #0 | $site\ntype | #1 | $user\ntype | #2 | $pw\ntree\npress | Save\nsleep | 0.5\ntree")
        }
        override fun get(site: String) = b.run("gets $site", "wait | locked | 8\ntype | #0 | $site\npress | Get\nsleep | 0.5\ntree")
            .lines().map { it.trim() }.filter { it.startsWith("AX") }.toString()
    }

    private fun shareTo(d: Desk, m: Member, first: Boolean) {
        d.model.openSettings(); d.screen<Screen.Settings>("settings"); d.model.showShareCode()
        val qr = d.screen<Screen.ShowCode>("share code") { it.title == "Scan with their device" }.qr
        val end = m.join(qr)
        if (first) { d.screen<Screen.ShareAsk>("asked"); d.model.answerShare(true) }
        d.screen<Screen.Sharing>("shared", 60_000) { it.end == true }; end(); d.model.done(); d.model.done()
        Thread.sleep(300)
    }
    private fun facts(d: Desk): String { val s = d.state
        return "logins " + s.entries.filter { !it.deleted }.map { "${it.host} ${it.username} ${it.password}${if (it.id in s.sharedIds) " shared" else ""}" }.sorted() +
            "; waiting ${s.pending.size}; members ${s.members.map { "${it.name} ${it.status}" }}; error ${s.error}" }

    /** What a released owner has after each step, with [m] as the member. */
    private fun ownersSide(m: Member, say: (String) -> Unit) {
        val (d, _, _) = newVault()
        d.add("amber.example", "ada", "owner-pw-1"); d.add("cedar.example", "cy", "shared-pw-1")
        val cedar = login(d.state.entries, "cedar.example")!!.id
        d.model.setShared(cedar, true); d.await("marked") { cedar in it.sharedIds }
        shareTo(d, m, true); say("joined: ${facts(d)}")
        m.add("amber.example", "ada", "member-pw-1"); m.add("new.example", "mo", "member-pw-2")
        shareTo(d, m, false); say("sent: ${facts(d)}")
        shareTo(d, m, false); say("again: ${facts(d)}")
        d.model.openActivity(); d.await("activity") { it.activity.isNotEmpty() }
        // Of one second, in either order.
        say("activity: ${d.state.activity.map { it.text }.sorted()}")
        println("GETS amber ${m.get("amber.example")}\nGETS new ${m.get("new.example")}\nGETS cedar ${m.get("cedar.example")}")
    }

    @Test fun releasedOwnerWithABloodMember() {
        val today = ArrayList<String>(); val mixed = ArrayList<String>()
        ownersSide(released("Pat")) { today += it; println("TODAY $it") }
        desks.forEach { it.close() }; desks.clear()
        val b = blood("Pat"); try { ownersSide(b) { mixed += it; println("MIXED $it") } } finally { println(b.b.logs); println("frames ${bridge.frames}") }
        assertEquals(today, mixed)
    }

    private val open = "wait | locked | 8\npress | Unlock\nwait | keyopen | 3\ndrop | picture.png\nwait | emergencyopen | 20\ntype | Vault name | blood test one\npress | Open\nwait | unlocked | 10\n"
    private fun addTo(site: String, user: String, pw: String) = "nav | add\nsleep | 0.3\ntype | #0 | $site\ntype | #1 | $user\ntype | #2 | $pw\npress | Save\nsleep | 0.5\n"
    private fun code(f: String, first: Boolean) = "nav | settings\nsleep | 0.3\npress | Sharing\nsleep | 0.3\npress | Show share code\nwait | sharing | 10\nsavekey | $f\n" +
        (if (first) "wait | shareask | 60\npress | Share\n" else "") + "wait | finished | 60\ntree\npress | Done\nsleep | 0.5\n"
    private fun tree(log: String, last: Boolean = true) = log.lines().map { it.trim() }.filter { it.startsWith("AX") }.let { if (last) it.takeLast(45) else it }
    private fun Phone.side(): String = "waits here ${vaults.sharedSaves().size}; " + listOf("amber.example", "new.example", "cedar.example").joinToString { s -> "$s ${get(s).map { "${it.username} ${it.password}" }.sorted()}" }

    /** The desktop is the vault's first device, the Blood app its third, and that one shares with the released phone. */
    private inner class Vault2(val m: Phone) {
        val d = desk(); val a = phone("Phone A"); val b = Blood(Files.createTempDirectory(root, "second"), "Test PC", link); var n = 0
        init {
            d.model.startUnlock(); d.screen<Screen.VaultName>("vault name"); d.model.unlock("home"); d.screen<Screen.NoVault>("no vault")
            d.model.createVault("home", twoDevices = false)
            val qa = a.scan(d.screen<Screen.ShowCode>("phone 1 code") { it.title == "Scan with your second device" }.qr)
            b.shows(d.screen<Screen.ShowCode>("phone 2 code") { it.title == "Scan with your third device" }.qr, "setup.png")
            val r = b.start("joins", "wait | locked | 8\ndrop | setup.png\nwait | unlocked | 40\npress | Lock\nsleep | 1")
            (qa.next(60) as Outcome.SetupDone).vault!!.lock(); r.end()
            d.await("unlocked after setup") { it.screen == Screen.VaultList && it.ready }; d.model.closeHelp()
            d.add("amber.example", "ada", "owner-pw-1"); d.add("cedar.example", "cy", "shared-pw-1")
            val cedar = login(d.state.entries, "cedar.example")!!.id; d.model.setShared(cedar, true); d.await("marked") { cedar in it.sharedIds }
            d.lock()
        }
        fun opened(which: String, script: String, then: () -> Unit = {}): String {
            d.model.startUnlock(); d.screen<Screen.VaultName>("vault name"); d.model.unlock("home")
            val f = "u${++n}.png"; b.shows(d.screen<Screen.ShowCode>("unlock code") { it.title == "Scan with your other device" }.qr, f)
            bridge.hosts(true)
            val s = b.start(which, "wait | locked | 8\ndrop | $f\nwait | unlocked | 40\nsleep | 2\n$script\nsleep | 3\npress | Lock\nsleep | 1")
            d.await("linked", 40_000) { it.screen == Screen.VaultList && it.linkedTo == "Test PC" }
            try { then() } catch (e: Throwable) { println("RESULT then: $e; desk ${facts(d)} ${d.state.screen}"); try { s.end() } catch (x: Throwable) { println(x.message) }; throw e }
            val t = s.end(); bridge.hosts(false); if (d.state.unlocked) d.lock(); return t
        }
        fun share(first: Boolean) { val f = "c${n + 1}.png"; opened("shares", code(f, first)) { m.joinShare(b.code(f)).next(60).let { assertTrue(it is Outcome.SharedBy, "$it") } } }
    }

    @Test fun bloodOwnerWithAReleasedMember() {
        val (d, _, _) = newVault(); val today = ArrayList<String>()
        d.add("amber.example", "ada", "owner-pw-1"); d.add("cedar.example", "cy", "shared-pw-1")
        val cedar = login(d.state.entries, "cedar.example")!!.id; d.model.setShared(cedar, true); d.await("marked") { cedar in it.sharedIds }
        val m0 = released("Pat"); shareTo(d, m0, true); today += m0.p.side()
        m0.add("amber.example", "ada", "member-pw-1"); m0.add("new.example", "mo", "member-pw-2"); today += m0.p.side()
        shareTo(d, m0, false); today += m0.p.side(); shareTo(d, m0, false); today += m0.p.side()
        today.forEach { println("TODAY $it") }
        desks.forEach { it.close() }; desks.clear()
        val m = released("Pat"); val mixed = ArrayList<String>(); val v = Vault2(m.p)
        fun note() { mixed += m.p.side(); println("MIXED ${mixed.last()}") }
        try {
            v.share(true); note()
            m.add("amber.example", "ada", "member-pw-1"); m.add("new.example", "mo", "member-pw-2"); note()
            v.share(false); note(); v.share(false); note()
            assertEquals(today, mixed)
            v.opened("reviews", "rows\ncompare | amber.example | ada | owner-pw-1\ntree\npress | 1 saved logins to review\nsleep | 0.4\ntree\npress | Keep both\nsleep | 0.8\nrows\nnav | settings\nsleep | 0.3\npress | Activity\nsleep | 0.3\ntree")
            v.share(false); note(); println("RESULT after Keep both")
            assertTrue("member-pw-1" in mixed.last() && "owner-pw-1" !in mixed.last(), mixed.last())
        } finally { println(v.b.logs) }
    }

    @Test fun oneVaultOnAReleasedAndABloodDevice() {
        val d = desk(); val a = phone("Phone A"); val b = Blood(Files.createTempDirectory(root, "second"), "Blood phone", link)
        try {
            d.model.startUnlock(); d.screen<Screen.VaultName>("vault name"); d.model.unlock("home"); d.screen<Screen.NoVault>("no vault")
            d.model.createVault("home", twoDevices = false)
            val qa = a.scan(d.screen<Screen.ShowCode>("phone 1 code") { it.title == "Scan with your second device" }.qr)
            b.shows(d.screen<Screen.ShowCode>("phone 2 code") { it.title == "Scan with your third device" }.qr, "setup.png")
            val r = b.start("joins", "wait | locked | 8\ndrop | setup.png\nsleep | 6\ntree\nwait | unlocked | 30\ntree\npress | Lock\nsleep | 1")
            (qa.next(60) as Outcome.SetupDone).vault!!.lock(); r.end()
            d.await("unlocked after setup") { it.screen == Screen.VaultList && it.ready }; d.model.closeHelp()
            d.add("amber.example", "ada", "owner-pw-1"); d.add("cedar.example", "cy", "shared-pw-1")
            val cedar = login(d.state.entries, "cedar.example")!!.id; d.model.setShared(cedar, true); d.await("marked") { cedar in it.sharedIds }
            d.lock()
            val m = released("Pat"); var n = 0
            fun linked(share: String, ask: Boolean, then: (Desk) -> Unit) {
                d.model.startUnlock(); d.screen<Screen.VaultName>("vault name"); d.model.unlock("home")
                val f = "u${++n}.png"; b.shows(d.screen<Screen.ShowCode>("unlock code") { it.title == "Scan with your other device" }.qr, f)
                bridge.hosts(true)
                val s = b.start("linked $n", "wait | locked | 8\ndrop | $f\nwait | unlocked | 40\nsleep | 2\nrows\n" + code(share, ask) + "sleep | 5\ntree\nsleep | 6\ntree\npress | Lock\nsleep | 1")
                d.await("linked", 40_000) { it.screen == Screen.VaultList && it.linkedTo == "Blood phone" }
                m.join(b.code(share))(); then(d); s.end(); bridge.hosts(false)
                if (d.state.unlocked) d.lock()
            }
            linked("s1.png", true) { Thread.sleep(3000); println("RESULT first: ${facts(it)}") }
            m.add("amber.example", "ada", "member-pw-1"); m.add("new.example", "mo", "member-pw-2")
            linked("s2.png", false) {
                it.await("the held save has come") { s -> s.pending.size == 1 }
                Thread.sleep(1500); println("RESULT second: ${facts(it)}")
                it.model.openActivity(); it.await("activity") { s -> s.activity.isNotEmpty() }
                println("RESULT activity: ${it.state.activity.map { x -> "${x.text} (${x.device})" }}")
                it.model.back()
            }
            println("RESULT released device alone: "); unlockHosted(d, a); eventually { a.entries().size >= 3 }; Thread.sleep(500); println("RESULT third device: ${a.vault!!.contents.pending.size} wait, ${a.entries().filter { !it.deleted }.map { "${it.host} ${it.password}" }.sorted()}")
            assertEquals("owner-pw-1", login(d.state.entries, "amber.example")!!.password)
        } finally { println(b.logs) }
    }
}
