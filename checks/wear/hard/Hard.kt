// A watch app that is treated badly, beside the same with another library: damaged messages, a link that is cut or slow, a full disk, a process killed
// while it saves. Programs: this one as the phone (always the released engine and library), and itself as the watch app with the library under test;
// only the released link's messages go between them, over pipes (as checks/wear/moves). The watch keeps its states in files as WatchSecrets.kt does:
// a sealed file written beside, then renamed; the key is the test's own in place of the keystore's. Test vaults only.
//   phone CLASSPATH WATCH.so WORK SEED PART N      PART: fields | link | cut | slow | disk | kill | saves
import com.vulti.engine.*
import uniffi.vulti_ffi.*
import java.io.DataInputStream
import java.io.DataOutputStream
import java.io.File
import java.io.IOException
import java.util.Random
import java.util.concurrent.LinkedBlockingQueue
import java.util.concurrent.TimeUnit
import javax.crypto.Cipher
import javax.crypto.spec.GCMParameterSpec
import javax.crypto.spec.SecretKeySpec
import kotlin.concurrent.thread

private const val LINK = 0
private const val SAY = 1

private class Pipe(from: java.io.InputStream, to: java.io.OutputStream, val message: (ByteArray) -> Unit, val said: (String) -> Unit) {
    private val i = DataInputStream(from.buffered()); private val o = DataOutputStream(to.buffered())
    fun put(kind: Int, b: ByteArray) = synchronized(o) { o.writeByte(kind); o.writeInt(b.size); o.write(b); o.flush() }
    fun say(s: String) = put(SAY, s.toByteArray())
    fun read() { try { while (true) { val k = i.readByte().toInt(); val b = ByteArray(i.readInt()); i.readFully(b); if (k == LINK) message(b) else said(String(b)) } } catch (_: IOException) {} }
}

/** WatchSecrets.kt, with a key of the test's. */
private class FileSecrets(val dir: File) : CosignerSecrets {
    private val key = SecretKeySpec(ByteArray(32) { 7 }, "AES")
    init { dir.mkdirs() }
    override fun accounts(): List<String> = dir.list().orEmpty().filter { !it.endsWith(".tmp") }.sorted()
    @Synchronized override fun get(account: String): ByteArray? {
        val sealed = File(dir, account).takeIf { it.isFile }?.readBytes() ?: return null
        return try { Cipher.getInstance("AES/GCM/NoPadding").run { init(Cipher.DECRYPT_MODE, key, GCMParameterSpec(128, sealed, 0, 12)); updateAAD(account.toByteArray()); doFinal(sealed, 12, sealed.size - 12) } } catch (e: Exception) { null }
    }
    @Synchronized override fun set(account: String, bytes: ByteArray) {
        val sealed = Cipher.getInstance("AES/GCM/NoPadding").run { init(Cipher.ENCRYPT_MODE, key); updateAAD(account.toByteArray()); iv + doFinal(bytes) }
        // The check of this check: a store that writes in place, a piece at a time.
        if (System.getenv("BROKEN") == "in place") { File(dir, account).outputStream().use { o -> sealed.asList().chunked(512).forEach { o.write(it.toByteArray()) } }; return }
        val tmp = File(dir, "$account.tmp"); tmp.writeBytes(sealed)
        if (!tmp.renameTo(File(dir, account))) { tmp.delete(); throw IOException("could not store the co-signer's share") }
    }
    @Synchronized override fun delete(account: String) { File(dir, account).delete() }
}

/** The watch's identity, the same after a restart, as the keystore's is. */
private class KeptIdentity(f: File) : IdentityKeyProvider {
    private val kept = if (f.exists()) java.io.ObjectInputStream(f.inputStream()).use { @Suppress("UNCHECKED_CAST") (it.readObject() as Array<ByteArray>) }
        else p256Pair().let { arrayOf(it.private.encoded, toX963(it.public), newPqIdentitySeed()) }.also { k -> java.io.ObjectOutputStream(f.outputStream()).use { it.writeObject(k) } }
    private val key = java.security.KeyFactory.getInstance("EC").generatePrivate(java.security.spec.PKCS8EncodedKeySpec(kept[0]))
    override fun publicKey() = kept[1].copyOf()
    override fun sign(message: ByteArray): ByteArray = java.security.Signature.getInstance("SHA256withECDSA").run { initSign(key); update(message); sign() }
    override fun pqSeed(): ByteArray = kept[2].copyOf()
}

private fun why(e: Throwable?) = e?.let { "${it::class.java.simpleName}: ${it.message}" } ?: "ok"

private fun watchApp(dir: String, seedFile: String) {
    val out = System.out; System.setOut(System.err)
    lateinit var pipe: Pipe
    // An exception that nobody takes would end the app on a watch.
    Thread.setDefaultUncaughtExceptionHandler { t, e -> System.err.println("UNCAUGHT in ${t.name}: $e ${e.stackTrace.take(3)}"); pipe.say("uncaught ${why(e)}") }
    val link = WatchLink(object : MessageLink { override val maxMessage = 700; override fun send(message: ByteArray) = pipe.put(LINK, message) })
    val identity = KeptIdentity(File(dir).absoluteFile.parentFile.resolve("identity"))
    val store = CosignerStore(FileSecrets(File(dir)))
    val watch = CosignWatch(link, { identity }, store, FakeRadio(), object : CosignWatch.Hooks {
        override fun ask(host: String): String? = "Watch"
        override fun joined(error: Throwable?) = pipe.say("joined " + why(error))
        override fun changed() {}
        override fun event(e: CosignerServe.Event) {}
        override val foreground get() = true
    })
    pipe = Pipe(System.`in`, out, { m -> link.received(m) }, { s ->
        when {
            s == "here" -> { link.here(); pipe.say("done") }
            s == "gone" -> { watch.close(); pipe.say("done") }
            s == "helps" -> pipe.say("helps " + store.all().map { "${it.account}/${it.id}/${it.pieces.size}" }.sorted().joinToString(" ") + " of " + FileSecrets(File(dir)).accounts().size)
        }
    })
    pipe.say("up"); pipe.read(); System.exit(0)
}

private class Watch(val cp: String, val lib: String, val dir: File) {
    /** What happens to a message on its way: null loses it. [up]: from the watch. */
    @Volatile var way: (up: Boolean, m: ByteArray) -> List<ByteArray> = { _, m -> listOf(m) }
    val says = LinkedBlockingQueue<String>(); val bad = LinkedBlockingQueue<String>(); val joins = LinkedBlockingQueue<String>()
    @Volatile var process: Process? = null
    private var pipe: Pipe? = null
    @Volatile var there = false
    val link: WatchLink = WatchLink(object : MessageLink {
        override val maxMessage = 700
        override fun send(message: ByteArray) { val p = pipe; if (!there || p == null) throw IOException("not reachable"); for (x in way(false, message)) p.put(LINK, x) }
    })
    fun start() {
        val b = ProcessBuilder("java", "-XX:TieredStopAtLevel=1", "-Xshare:auto", "-Duniffi.component.vulti_ffi.libraryOverride=$lib", "-cp", cp, "HardKt", "watch", dir.path, "-")
        val p = b.redirectError(ProcessBuilder.Redirect.appendTo(File(System.getenv("WATCH_LOG") ?: "/dev/null"))).start(); process = p
        val q = Pipe(p.inputStream, p.outputStream, { m -> if (there) try { for (x in way(true, m)) link.received(x) } catch (e: IOException) {} }, { s ->
            when { s.startsWith("joined ") -> joins.put(s); s.startsWith("uncaught") -> bad.put(s); else -> says.put(s) } })
        pipe = q; thread(isDaemon = true) { q.read() }
        says.poll(60, TimeUnit.SECONDS) ?: error("the watch app does not start"); there = true
    }
    fun ask(s: String): String { pipe!!.say(s); return says.poll(60, TimeUnit.SECONDS) ?: "no answer: ${process!!.isAlive}" }
    fun cut() { there = false; link.closeAll(); ask("gone"); there = true }
    fun kill() { there = false; process!!.destroyForcibly(); process!!.waitFor(); link.closeAll() }
    val helps: String get() = ask("helps")
}

private class Phone(net: LocalNet, w: Watch, n: Int) {
    val m = Device("Phone $n", net).also { it.biometrics() }
    val setup = OneDevice.prepare(m.vaults.locate("wrist"), ownIdentity(m.identity))
    val s = OneDevice.commit(m.vaults, setup)
    val e = s.add("solo.example", "ann", "pw-solo", "")
    init { s.add("bank.example", "al", "pw", "", totp = Totp("JBSWY3DPEHPK3PXP", "", "", 6u, 30u, TotpAlgorithm.SHA1, 0u, false)) }
    val share = KeyShare.fromBytes(s.slot.state!!.share)
    val account = CosignerState.account(share.vaultPublicKey())
    private val w = w
    private fun made() = CosignPhone(w.link, { m.identity }, m.vaults, FakeRadio(), { m.name })
    var phone = made()
    /** The link is this phone's again: another was made since. */
    fun back() { phone = made(); phone.setActive(true) }
    fun live() = m.vaults.mainRoster()!!.cosigners.filter { !it.gone }.map { it.id }
    fun add(): LinkedBlockingQueue<Outcome> = m.async { it.hostWatch(s, phone, setup.qrKey, emptyList()) }
    fun met(id: Int, ms: Long = 20_000) = eventually(ms) { phone.connect(); phone.connected == id }
    fun opens(): Boolean {
        val id = live().lastOrNull() ?: return false
        if (!met(id)) return false
        m.biometrics(); val at = m.vaults.locate("wrist"); val h = phone.unlock(at.slot.state!!)
        val v = h?.let { m.vaults.openWithPartial(at, it.partial, it.cosigner.id) } ?: run { at.close(); return false }
        return (!v.isDecoy && v.entry(e.id)?.password == "pw-solo").also { v.lock() }
    }
    fun off() { phone.setActive(false) }
}

/** Neighbours' first numbers are alike in java.util.Random, unless the seed is mixed first. */
private fun rng(seed: Long, i: Int): Random { var z = seed * 1_000_003 + i + -7046029254386353131L; z = (z xor (z ushr 30)) * -4658895280553007687L; z = (z xor (z ushr 27)) * -7723592293110705685L; return Random(z xor (z ushr 31)) }
private val counts = java.util.TreeMap<String, Int>()
private fun count(k: String) { counts[k] = (counts[k] ?: 0) + 1 }

// ------------------------------------------------------------------ fields: a session that is whole, a message in it that is not

/** One place in [v], altered: a byte of what base64 holds, a length, a type, a missing or a foreign value. The name of what was done. */
private fun hurt(v: MutableMap<String, Any?>, r: Random): String {
    val k = v.keys.filter { it != "t" }.sorted().let { it[r.nextInt(it.size)] }
    fun bytes(s: String): Pair<String, String> {
        val b = try { B64.decode(s) } catch (e: Exception) { return "text" to s.reversed() + "?" }
        if (b.isEmpty()) return "longer" to B64.encode(byteArrayOf(1))
        return when (r.nextInt(6)) {
            0 -> "bit" to B64.encode(b.copyOf().also { val i = r.nextInt(b.size); it[i] = (it[i].toInt() xor (1 shl r.nextInt(8))).toByte() })
            1 -> "shorter" to B64.encode(b.copyOf(r.nextInt(b.size)))
            2 -> "longer" to B64.encode(b + ByteArray(1 + r.nextInt(40)).also { r.nextBytes(it) })
            3 -> "empty" to ""
            4 -> "random" to B64.encode(ByteArray(b.size).also { r.nextBytes(it) })
            else -> "no base64" to s.dropLast(1) + "*"
        }
    }
    fun any(x: Any?): Pair<String, Any?> = if (r.nextInt(8) == 0) listOf("null" to null, "number" to 1e300, "list" to listOf(1, null, "x"), "map" to mapOf("a" to 1))[r.nextInt(4)] else when (x) {
        is String -> bytes(x)
        is Number -> "number" to listOf(-1, 0, 5, 16, 255, 256, Long.MAX_VALUE, 1.5)[r.nextInt(8)]
        is List<*> -> if (x.isEmpty() || r.nextInt(3) == 0) listOf("list turned" to x.reversed(), "list doubled" to x + x, "list cut" to x.drop(1))[r.nextInt(3)]
            else { val i = r.nextInt(x.size); val (n, y) = any(x[i]); "[] $n" to x.toMutableList().also { it[i] = y } }
        is Map<*, *> -> if (x.isEmpty()) "map" to mapOf("x" to 1) else { val i = x.keys.toList()[r.nextInt(x.size)]; val (n, y) = any(x[i]); "{} $n" to x.toMutableMap().also { it[i] = y } }
        else -> "text" to "x"
    }
    if (r.nextInt(10) == 0) { v.remove(k); return "$k missing" }
    val (n, y) = any(v[k]); v[k] = y; return "$k $n"
}

private fun fields(w: Watch, seed: Long, n: Int) {
    val p = Phone(LocalNet(), w, 0); val state = p.s.slot.state!!; val both = byteArrayOf(state.deviceId.toByte(), p.setup.qrKey.deviceId().toByte()).also { it.sort() }
    val streams = LinkedBlockingQueue<FrameConnection>(); w.link.onStream = { streams.put(it) }
    fun session(purpose: SessionPurpose, allowed: List<ByteArray>?): CosignSession {
        val i = SessionInitiator(purpose, p.m.identity); // The watch app takes no second question while it ends the first (CosignWatch.join): asked again then, as a phone does.
        val c = (0 until 10).firstNotNullOfOrNull { w.link.offer(i.qr(), "Phone"); streams.poll(3, TimeUnit.SECONDS) } ?: error("no stream"); c.setReadTimeout(15_000); val hello = c.receive()
        val f = i.finish(hello.bytes("response"), allowed); c.sendFinish(hello, f.finishMessage); c.setReadTimeout(0)
        val events = LinkedBlockingQueue<Any>(); return CosignSession(Channel(c, f.session, events).also { it.startReader() }, events)
    }
    fun enroll(key: ByteArray, id: Int): MutableMap<String, Any?> {
        val s = newEnrollSeed()
        return mutableMapOf("t" to "cosign_enroll", "id" to id, "public" to B64.encode(p.share.publicShares()),
            "parts" to listOf(p.share, p.setup.qrKey).map { B64.encode(sealEnrollPart(enrollPart(it, both, id.toUByte(), s), key)) },
            "challenges" to listOf(B64.encode(Vault.fromBytes(state.vault).unlockChallenge())), "owners" to state.roster.entries.associate { it.key.toString() to B64.encode(it.value) },
            "names" to mapOf(state.deviceId.toString() to "Phone"), "vault_key" to B64.encode(p.share.vaultPublicKey()), "mark" to vaultMark(state.vault), "pieces" to p.s.cosignerPieces(id).orEmpty())
    }
    /** Joins with an enroll that [change] was at: what came of it, the watch's pin and its key. */
    fun join(change: (MutableMap<String, Any?>) -> String): Triple<String, String, Pair<ByteArray, ByteArray>> {
        val s = session(SessionPurpose.COSIGN, null); val key = s.expect("cosign_hello", 20_000).bytes("key"); val pin = s.ch.session.peerIdentity()
        val m = enroll(key, 6); val what = change(m); s.ch.send(m)
        val a = try { s.next(20_000) { it.type == "cosign_saved" || it.type == "error" }?.let { if (it.type == "cosign_saved") "saved" else "refused" } ?: "NO ANSWER" } catch (e: RemoteError) { "refused" } catch (e: Exception) { "refused" }
        val j = w.joins.poll(20, TimeUnit.SECONDS) ?: "NO WORD"; s.ch.close()
        if ((a == "saved") != (j == "joined ok")) count("NOT THE SAME: the phone hears $a, the watch says $j")
        return Triple(what, if (j == "joined ok") "saved" else j.removePrefix("joined ").take(90), pin to key)
    }
    for (i in 0 until n) { val r = rng(seed, i); val (what, a, _) = join { hurt(it, r) }; println("join $i $what: $a"); count("join " + if (a == "saved") "saved" else "refused") }
    // The public shares are JSON with hex in it: one of its letters as a capital, each of the text's letters in turn, and two spellings that JSON allows.
    run {
        val text = String(p.share.publicShares()); val at = text.indices.filter { text[it] in 'a'..'f' && text.getOrNull(it - 1)?.let { c -> c in '0'..'9' || c in 'a'..'f' } == true && text.getOrNull(it + 1)?.let { c -> c in '0'..'9' || c in 'a'..'f' } == true }
        val step = maxOf(1, at.size / 60); val tried = at.filterIndexed { i, _ -> i % step == 0 }.map { "capital" to text.substring(0, it) + text[it].uppercaseChar() + text.substring(it + 1) } +
            listOf("space" to text.replace(":", ": ").replace(",", ", "), "all capitals" to Regex("[0-9a-f]{32,}").replace(text) { it.value.uppercase() })
        for ((what, t) in tried) { val a = join { m -> m["public"] = B64.encode(t.toByteArray()); what }.second; count("spelling, $what: " + a.substringBefore(":")); println("spelling $what: $a") }
    }
    // The same inside a session with a watch that helps already.
    val (_, ok, keys) = join { "whole" }; if (ok != "saved") { count("NOT SAVED: $ok"); return }
    var s = session(SessionPurpose.SYNC, listOf(keys.first)); val entry = p.s.contents.entries.first { it.host == "bank.example" }.id
    val challenge = B64.encode(Vault.fromBytes(state.vault).unlockChallenge()); val mark = vaultMark(state.vault); val vk = B64.encode(p.share.vaultPublicKey()); val epoch = p.share.epoch().toLong()
    for (i in 0 until n) {
        val r = rng(seed, 500_000_000 + i); val kind = r.nextInt(4)
        val m: MutableMap<String, Any?> = when (kind) {
            0 -> mutableMapOf("t" to "cosign_unlock", "id" to "a$i", "challenge" to challenge, "epoch" to epoch, "mark" to mark)
            1 -> mutableMapOf("t" to "cosign_code", "id" to "a$i", "entry" to entry, "mark" to mark)
            2 -> mutableMapOf("t" to "cosign_pieces", "pieces" to p.s.cosignerPieces(6).orEmpty(), "mark" to mark, "vault_key" to vk)
            else -> enroll(keys.second, 6)
        }
        val t = m["t"] as String; val what = hurt(m, r); s.ch.send(m)
        // What answers for certain comes after it: so the message was dealt with, and the watch is still there.
        s.ch.send(mapOf("t" to "cosign_unlock", "id" to "whole$i", "challenge" to "", "epoch" to epoch))
        var a = "no answer"
        while (true) {
            val x = try { s.next(20_000) { it.type in setOf("cosign_partial", "cosign_piece", "cosign_none", "cosign_saved", "cosign_refused", "near_start") } } catch (e: Exception) { a = "THE SESSION ENDED"; null } ?: break
            if (x.type == "near_start") { s.ch.send(mapOf("t" to "near_started", "id" to x["id"], "uwb" to B64.encode(byteArrayOf(1)))); continue }
            if (x["id"] == "whole$i") break
            a = x.type + (x["reason"]?.let { ": ${it.toString().take(80)}" } ?: "")
        }
        println("serve $i $t $what: $a"); count("$t " + a.substringBefore(":"))
        if (a == "THE SESSION ENDED") s = session(SessionPurpose.SYNC, listOf(keys.first))
        // A piece or an enrolment that was taken changes what it keeps: put back.
        if (kind == 2) s.ch.send(mapOf("t" to "cosign_pieces", "pieces" to p.s.cosignerPieces(6).orEmpty(), "mark" to mark, "vault_key" to vk))
    }
    s.ch.close(); println("in the end the watch " + w.helps); if (!w.helps.contains(p.account + "/6/1 of 1")) count("LOST: ${w.helps}")
}

// ------------------------------------------------------------------ the released phone, a bad link

private fun link(w: Watch, seed: Long, n: Int) = badly(w, n) { i ->
    val r = rng(seed, i); val at = r.nextInt(60); var k = 0; var done = "nothing"
    w.way = { up, m -> if (synchronized(r) { k++ } != at) listOf(m) else when (r.nextInt(6)) {
        0 -> { done = "bit"; listOf(m.copyOf().also { val j = r.nextInt(m.size); it[j] = (it[j].toInt() xor (1 shl r.nextInt(8))).toByte() }) }
        1 -> { done = "shorter"; listOf(m.copyOf(r.nextInt(m.size))) }
        2 -> { done = "lost"; emptyList() }
        3 -> { done = "twice"; listOf(m, m) }
        4 -> { done = "longer"; listOf(m + ByteArray(1 + r.nextInt(30))) }
        else -> { done = "foreign before it"; listOf(ByteArray(r.nextInt(690)).also { r.nextBytes(it); if (it.isNotEmpty()) it[0] = r.nextInt(8).toByte() }, m) }
    } }; { "$done at $at" }
}

private fun cut(w: Watch, seed: Long, n: Int) = badly(w, n) { i ->
    var k = 0; w.way = { _, m -> if (synchronized(w) { k++ } == i) { w.there = false; thread(isDaemon = true) { w.cut() }; emptyList() } else listOf(m) }; { "cut at $i" }
}

private fun slow(w: Watch, seed: Long, n: Int) = badly(w, n, all = true) { i ->
    val r = rng(seed, i); w.way = { _, m -> Thread.sleep(synchronized(r) { r.nextInt(120) }.toLong()); listOf(m) }; { "slow" }
}

/** [n] vaults, each added while [bad] is on; then the link is whole, and each has to be added (again, where it was not) and open. */
private fun badly(w: Watch, n: Int, all: Boolean = false, bad: (Int) -> (() -> String)) {
    for (i in 0 until n) {
        val p = Phone(LocalNet(), w, i); p.phone.setActive(true); w.joins.clear()
        val what = bad(i); val q = p.add()
        // A message that is lost leaves both waiting for a minute, as it would on a watch: here the link is ended for them after a while.
        var a = q.poll(if (all) 60 else 4, TimeUnit.SECONDS); if (a == null) { w.cut(); a = q.poll(3, TimeUnit.SECONDS) }
        w.way = { _, m -> listOf(m) }
        // The question may have been lost: the phone asks again when the watch app comes to the front.
        if (a == null) { w.ask("here"); a = q.poll(20, TimeUnit.SECONDS) }
        // The answer to it was lost instead: the released phone waits until its user presses Cancel.
        if (a == null) { count("the phone waits until Cancel"); p.m.engine.cancel(); a = q.poll(20, TimeUnit.SECONDS) }
        val added = a is Outcome.WatchAdded; count(if (added) "added" else "added only when asked again")
        if (added && !w.helps.contains(p.account)) count("LOST: the phone has it, the watch does not")
        // (A watch that waits for a share takes no other question for a minute: CosignJoin, "cosign_enroll", 60_000. The phone's is asked again when the watch app comes to the front.)
        if (!added) { val again = p.add(); val b = again.poll(62, TimeUnit.SECONDS) ?: run { count("the watch takes it after a minute"); w.ask("here"); again.poll(60, TimeUnit.SECONDS) }; if (b !is Outcome.WatchAdded) { count("NOT ADDED on a whole link after ${what()}: $b"); println("$i ${what()}: $a, then $b"); p.off(); continue } }
        if (p.opens()) count("opens") else { count("DOES NOT OPEN after ${what()}") }
        println("$i ${what()}: ${if (added) "added" else a}"); p.off(); w.cut()
    }
}

// ------------------------------------------------------------------ a full disk, a killed app

private fun disk(w: Watch, seed: Long, n: Int) {
    val first = Phone(LocalNet(), w, 0); first.phone.setActive(true); check(first.add().poll(60, TimeUnit.SECONDS) is Outcome.WatchAdded && first.opens(), "a first vault"); first.off(); w.cut()
    val filler = File(w.dir.parentFile, "filler")
    for (i in 0 until n) {
        // Room for 0 to 5 pages: a state takes two.
        w.dir.listFiles()!!.filter { it.name.endsWith(".tmp") }.forEach { it.delete() }; filler.delete()
        filler.outputStream().use { o -> val b = ByteArray(512); try { while (true) o.write(b) } catch (_: IOException) {} }
        java.io.RandomAccessFile(filler, "rw").use { it.setLength(maxOf(0, it.length() - (i % 6) * 4096L)) }
        val p = Phone(LocalNet(), w, i + 1); p.phone.setActive(true); w.joins.clear()
        val a = p.add().poll(60, TimeUnit.SECONDS); val said = w.joins.poll(10, TimeUnit.SECONDS)
        val added = a is Outcome.WatchAdded; count(if (added) "added" else "refused"); println("$i room ${(i % 6) * 4096}: ${if (added) "added" else a} / $said / ${w.helps}")
        if (added != (said == "joined ok") || added != w.helps.contains(p.account)) count("NOT THE SAME: $a, $said, ${w.helps}")
        if (!w.helps.contains(first.account)) count("LOST: the first vault")
        filler.delete()
        if (!added) { w.joins.clear(); if (p.add().poll(60, TimeUnit.SECONDS) !is Outcome.WatchAdded) count("NOT ADDED with room") else count("added with room") }
        if (p.opens()) count("opens") else count("DOES NOT OPEN"); p.off(); w.cut(); File(w.dir, p.account).delete()
    }
    first.back(); if (!first.opens()) count("THE FIRST DOES NOT OPEN") else count("the first opens"); first.off()
}

private fun kill(w: Watch, seed: Long, n: Int) {
    val first = Phone(LocalNet(), w, 0); first.phone.setActive(true); check(first.add().poll(60, TimeUnit.SECONDS) is Outcome.WatchAdded && first.opens(), "a first vault"); first.off(); w.cut()
    val r = Random(seed); var span = 400.0
    for (i in 0 until n) {
        val p = Phone(LocalNet(), w, i + 1); p.phone.setActive(true); val t0 = System.nanoTime(); val q = p.add()
        val wait = (r.nextDouble() * span).toLong(); val a0 = q.poll(wait, TimeUnit.MILLISECONDS); w.kill()
        if (a0 != null) span = maxOf(60.0, minOf(span, (System.nanoTime() - t0) / 1e6 * 1.1))
        val tmp = w.dir.list()!!.count { it.endsWith(".tmp") }; w.start()
        val h = w.helps; val has = h.contains(p.account); val whole = h.split(" of ").let { (x, y) -> x.removePrefix("helps ").split(" ").count { it.isNotEmpty() } == y.toInt() }
        if (!whole) count("A STATE THAT CANNOT BE READ: $h"); if (!h.contains(first.account)) count("LOST: the first vault")
        var a = a0 ?: q.poll(200, TimeUnit.MILLISECONDS)
        if (a is Outcome.WatchAdded && !has) count("LOST: the phone has it, the watch does not")
        count("killed: " + (if (a is Outcome.WatchAdded) "added" else "not added") + (if (has) ", its share kept" else ", nothing kept") + (if (tmp > 0) ", a file half written beside" else ""))
        // The watch app is started again: the phone is still asking, or is asked to add it again. 
        if (a == null) { w.ask("here"); a = q.poll(90, TimeUnit.SECONDS) }
        val b = if (a is Outcome.WatchAdded && a0 == null) a else p.add().poll(60, TimeUnit.SECONDS)
        if (b !is Outcome.WatchAdded) count("NOT ADDED after it: $b") else if (p.opens()) count("then added and opens") else count("DOES NOT OPEN after it")
        println("$i killed after $wait ms: $a0 / $h"); p.off(); w.cut(); File(w.dir, p.account).delete()
    }
    first.back(); if (!first.opens()) count("THE FIRST DOES NOT OPEN") else count("the first opens"); first.off()
}

/** Killed while a state is written again and again: each time the old one or the new one is there, whole. */
private fun saves(w: Watch, seed: Long, n: Int) {
    val r = Random(seed); val p = Phone(LocalNet(), w, 0); p.phone.setActive(true); check(p.add().poll(60, TimeUnit.SECONDS) is Outcome.WatchAdded, "a vault"); val saved = File(w.dir, p.account).readBytes(); p.off()
    for (i in 0 until n) {
        val x = ProcessBuilder("java", "-XX:TieredStopAtLevel=1", "-Duniffi.component.vulti_ffi.libraryOverride=${w.lib}", "-cp", w.cp, "HardKt", "saver", w.dir.path, "x").redirectError(ProcessBuilder.Redirect.DISCARD).start()
        x.inputStream.read(); Thread.sleep(r.nextInt(60).toLong()); x.destroyForcibly(); x.waitFor()
        val tmp = w.dir.list()!!.any { it.endsWith(".tmp") }; val h = w.helps
        if (h.contains(p.account + "/6/") && h.endsWith(" of 1")) count("whole" + if (tmp) ", a file half written beside" else "") else { count("NOT WHOLE: $h"); File(w.dir, p.account).writeBytes(saved) }
    }
}

fun main(args: Array<String>) {
    if (args[0] == "watch") return watchApp(args[1], args[2])
    if (args[0] == "saver") { val f = CosignerStore(FileSecrets(File(args[1]))); val s = f.all().single(); val t = s.pieces.values.first(); print("x"); System.out.flush(); var i = 0; while (true) f.save(s.with((0..(i++ % 200)).associate { "e$it" to t })) }
    val (_, cp, lib, work, seed) = args; val part = args[5]; val n = args[6].toInt()
    val w = Watch(cp, lib, File(work, "cosigner").also { it.mkdirs() }); w.start()
    val t = System.nanoTime()
    when (part) { "fields" -> fields(w, seed.toLong(), n); "link" -> link(w, seed.toLong(), n); "cut" -> cut(w, seed.toLong(), n); "slow" -> slow(w, seed.toLong(), n)
        "disk" -> disk(w, seed.toLong(), n); "kill" -> kill(w, seed.toLong(), n); "saves" -> saves(w, seed.toLong(), n) }
    while (true) count("UNCAUGHT IN THE WATCH APP: " + (w.bad.poll() ?: break))
    if (!w.process!!.isAlive) count("THE WATCH APP ENDED: ${w.process!!.exitValue()}")
    w.process!!.destroyForcibly()
    val wrong = counts.keys.filter { it.first().isUpperCase() && it.take(3).all(Char::isUpperCase) }.sumOf { counts[it]!! } + failures
    println("== $part, $n: " + counts.entries.joinToString("; ") { "${it.key} ${it.value}" } + "; ${(System.nanoTime() - t) / 1_000_000_000} s"); println(if (wrong == 0) "hard $part: 0 wrong" else "hard $part: $wrong WRONG")
    System.exit(if (wrong == 0) 0 else 1)
}
