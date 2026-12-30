// A phone of the released app whose watch already helps its vaults takes a second watch app beside it, and lets the first go.
// Three programs: this one as the phone, and itself twice more as a watch app, each with an engine and a libvulti_ffi.so of its own. Nothing but
// the messages of the released link (MessageLink) goes between them, over pipes. The two watch apps are on one watch, as they would be: the
// phone's link reaches the one in front. Test vaults only. The harness is the released app's own (android/engine-test).
import com.vulti.engine.*
import uniffi.vulti_ffi.*
import java.io.DataInputStream
import java.io.DataOutputStream
import java.util.concurrent.LinkedBlockingQueue
import kotlin.concurrent.thread

private const val LINK = 0
private const val SAY = 1

private class Pipe(from: java.io.InputStream, to: java.io.OutputStream, val message: (ByteArray) -> Unit, val said: (String) -> Unit) {
    private val i = DataInputStream(from.buffered()); private val o = DataOutputStream(to.buffered())
    fun put(kind: Int, b: ByteArray) = synchronized(o) { o.writeByte(kind); o.writeInt(b.size); o.write(b); o.flush() }
    fun say(s: String) = put(SAY, s.toByteArray())
    fun read() { try { while (true) { val k = i.readByte().toInt(); val b = ByteArray(i.readInt()); i.readFully(b); if (k == LINK) message(b) else said(String(b)) } } catch (_: java.io.EOFException) {} }
}

/** A watch app: the released CosignWatch, in front when it is told so. */
private fun watchApp(name: String) {
    val out = System.out; System.setOut(System.err)     // the pipe is stdout: nothing else may write there
    lateinit var pipe: Pipe
    var front = false
    val link = WatchLink(object : MessageLink {
        override val maxMessage = 700
        override fun send(message: ByteArray) { if (!front) throw java.io.IOException("not in front"); pipe.put(LINK, message) }
    })
    val identity = SoftwareIdentity()
    val watch = CosignWatch(link, { identity }, CosignerStore(MemorySecrets()), FakeRadio(), object : CosignWatch.Hooks {
        override fun ask(host: String): String? = name
        override fun joined(error: Throwable?) = pipe.say("joined " + (error?.toString() ?: "ok"))
        override fun changed() {}
        override fun event(e: CosignerServe.Event) {}
        override val foreground get() = front
    })
    pipe = Pipe(System.`in`, out, { link.received(it) }, { s ->
        when (s) {
            "front" -> { front = true; link.here(); pipe.say("done") }
            "back" -> { watch.close(); Thread.sleep(200); front = false; pipe.say("done") }
            "helps" -> pipe.say("helps " + watch.store.all().size)
            "leave" -> { watch.stop(watch.store.all().single().vaultKey); pipe.say("done") }
        }
    })
    pipe.read()
    System.exit(0)
}

/** The watch as the phone has it: two apps, one of them in front or none. */
private class OneWatch(val jar: String) {
    inner class App(val name: String, lib: String) {
        val says = LinkedBlockingQueue<String>()
        val process: Process = ProcessBuilder("java", "-Duniffi.component.vulti_ffi.libraryOverride=$lib", "-cp", jar, "MovesKt", "watch", name)
            .redirectError(java.io.File(System.getenv("WATCH_LOG") ?: "/dev/null").let { ProcessBuilder.Redirect.appendTo(it) }).start()
        val pipe: Pipe = Pipe(process.inputStream, process.outputStream, { if (front === this) link.received(it) }, { says.put(it) })
        init { thread(isDaemon = true) { pipe.read() } }
        fun ask(s: String): String { pipe.say(s); return says.next() }
    }
    @Volatile var front: App? = null
    val link: WatchLink = WatchLink(object : MessageLink {
        override val maxMessage = 700
        override fun send(message: ByteArray) { (front ?: throw java.io.IOException("not reachable")).pipe.put(LINK, message) }
    })
    fun show(a: App?) {
        front?.let { it.ask("back"); link.closeAll() }
        front = a
        a?.ask("front")
    }
}

private fun phone(jar: String, old: String, new: String) {
    val net = LocalNet()
    val pair = OneWatch(jar)
    val first = pair.App("Released", old); val second = pair.App("Blood", new)

    // ---- a phone, its watch and the emergency code ----
    val m = Device("Pixel Moves", net)
    m.biometrics()
    val setup = OneDevice.prepare(m.vaults.locate("wrist"), ownIdentity(m.identity))
    val s = OneDevice.commit(m.vaults, setup)
    val e = s.add("solo.example", "ann", "pw-solo", "")
    s.add("bank.example", "al", "pw", "", totp = Totp("JBSWY3DPEHPK3PXP", "", "", 6u, 30u, TotpAlgorithm.SHA1, 0u, false))
    val p = CosignPhone(pair.link, { m.identity }, m.vaults, FakeRadio(), { m.name })
    fun live(d: Device = m) = d.vaults.mainRoster()!!.cosigners.filter { !it.gone }.map { it.id }
    fun unlock(d: Device, with: CosignPhone, name: String): Pair<Int, VaultSession>? {
        d.biometrics()
        val at = d.vaults.locate(name)
        val h = with.unlock(at.slot.state!!)
        val v = h?.let { d.vaults.openWithPartial(at, it.partial, it.cosigner.id) }
        if (v == null) at.close()
        return v?.let { h.cosigner.id to it }
    }
    /** A session with [id], in time: the phone offers one when it can. */
    fun met(with: CosignPhone, id: Int) = eventually(20_000) { with.connect(); with.connected == id }
    /** The vault opens by co-signer [id], with what is in it. */
    fun opens(id: Int) = met(p, id) && unlock(m, p, "wrist").let { r -> (r != null && r.first == id && !r.second.isDecoy && r.second.entry(e.id)?.password == "pw-solo").also { r?.second?.lock() } }
    fun decoy(id: Int) = unlock(m, p, "another name").let { r -> (r != null && r.first == id && r.second.isDecoy && r.second.entry(e.id) == null).also { r?.second?.lock() } }
    fun open(v: VaultSession, id: Int): Boolean {
        if (!met(p, id)) return false
        p.sendPieces(v); Thread.sleep(300)
        val mine = v.codePieces(v.contents.entries).first { it.host == "bank.example" }.totp!!
        return p.code(mine)?.secret == "JBSWY3DPEHPK3PXP"
    }

    p.setActive(true); pair.show(first)
    val a1 = m.async { it.hostWatch(s, p, setup.qrKey, emptyList()) }.next()
    check(a1 is Outcome.WatchAdded && a1.entry.id == 6 && first.says.next() == "joined ok", "moves: the first watch app helps the vault, as 6 ($a1)")
    check(open(s, 6), "moves: a code with the first one's piece")
    pair.show(second)
    check(second.ask("helps") == "helps 0", "moves: the second app starts with nothing: the first one's shares stay where they are")
    val a2 = m.async { it.hostWatch(s, p, setup.qrKey, emptyList()) }.next()
    check(a2 is Outcome.WatchAdded && a2.entry.id == 7 && second.says.next() == "joined ok" && live() == listOf(6, 7), "moves: the second is added beside it, as 7 ($a2, ${live()})")
    check(open(s, 7), "moves: a code with the second one's piece")
    s.lock()
    check(opens(7) && decoy(7), "moves: the second opens the vault, and another name's decoy")
    pair.show(first)
    check(opens(6) && decoy(6), "moves: and the first still does, both of them")
    pair.show(null)
    check(unlock(m, p, "wrist") == null, "moves: neither in front, no answer")

    // The first is let go: only then is it gone.
    m.vaults.changeCosigners { CosignerEntry.removing(6, it) }; p.removed(6)
    pair.show(first)
    check(unlock(m, p, "wrist") == null, "moves: removed, the first opens nothing")
    pair.show(second)
    check(live() == listOf(7) && opens(7) && decoy(7), "moves: the second opens both without it")

    // The keys change: what either holds is of no use, and the second is added again.
    m.biometrics()
    val again = OneDevice.commitNewKeys(m.vaults, OneDevice.newKeys(m.vaults.locate("wrist"), setup.qrKey))!!
    check(unlock(m, p, "wrist") == null, "moves: after a new code and key the second opens nothing either")
    m.vaults.changeCosigners { CosignerEntry.removing(7, it) }; p.removed(7)
    val a3 = m.async { it.hostWatch(again.vault, p, again.emergency, emptyList()) }.next()
    check(a3 is Outcome.WatchAdded && a3.entry.id == 8 && second.says.next() == "joined ok" && open(again.vault, 8), "moves: added again, as 8, with its piece of the code ($a3)")
    again.vault.lock()
    check(opens(8), "moves: and it opens the vault with the new keys")
    check(met(p, 8), "moves: a session is open")
    second.ask("leave")
    check(eventually { live().isEmpty() } && second.ask("helps") == "helps 0", "moves: it stops by its own choice, and the phone hears")
    pair.show(null); p.setActive(false)

    // ---- a vault on three devices: the other phone gives the second part ----
    val hub = net.hub("Moves Mac")
    val a = Device("Pixel MA", net); val b = Device("Pixel MB", net)
    check(setupVault(hub, a, b, "main"), "moves: a vault on three devices")
    val hosting = a.host("main"); val scanned = b.scan(a.qrs.next())
    check(a.adopt(hosting.next()) && b.adopt(scanned.next()), "moves: two phones unlock together")
    val q = CosignPhone(pair.link, { a.identity }, a.vaults, FakeRadio(), { a.name })
    val third = pair.App("Released", old); val fourth = pair.App("Blood", new)
    q.setActive(true); pair.show(third)
    val b1 = a.async { it.hostWatch(a.vault!!, q, null, listOf(a.link!!)) }.next()
    check(b1 is Outcome.WatchAdded && third.says.next() == "joined ok" && eventually { live(b) == listOf(6) }, "moves: the first helps it, over the open link ($b1)")
    pair.show(fourth)
    val b2 = a.async { it.hostWatch(a.vault!!, q, null, listOf(a.link!!)) }.next()
    check(b2 is Outcome.WatchAdded && fourth.says.next() == "joined ok" && eventually { live(b) == listOf(6, 7) }, "moves: the second beside it, and the other phone knows both ($b2)")
    check(a.vaults.changeCosigners { CosignerEntry.removing(6, it) }.also { a.vault!!.cosignersChanged() } && eventually { live(b) == listOf(7) }, "moves: the first let go, on both phones")
    b.lock(); a.lock()
    val r = if (met(q, 7)) unlock(a, q, "main") else null; check(r != null && r.first == 7 && !r.second.isDecoy, "moves: the second opens it"); r?.second?.lock()
    pair.show(third); check(unlock(a, q, "main") == null, "moves: the first does not")
    listOf(first, second, third, fourth).forEach { it.process.destroy() }
    println(if (failures == 0) "moves: $checks checks, 0 failed" else "moves: $failures of $checks checks FAILED")
}

fun main(args: Array<String>) {
    if (args[0] == "watch") watchApp(args[1]) else phone(args[1], args[2], args[3])
    System.exit(if (failures == 0) 0 else 1)
}
