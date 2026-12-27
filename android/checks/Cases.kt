// Calls of the whole interface with made up arguments, through the app's own Kotlin, one after the other on one state: what a call gives is what
// others are called with. Run on twin.c, which asks the Rust and Blood the same and compares. All made up: no vault, key or person is real.
//
//     CasesKt SECONDS SEED        prints how many calls were made; twin.c says how many differed
@file:OptIn(ExperimentalUnsignedTypes::class)

import java.security.KeyFactory
import java.security.KeyPairGenerator
import java.security.Signature
import java.security.interfaces.ECPublicKey
import java.security.spec.*
import java.util.Random
import javax.crypto.KeyAgreement
import kotlin.system.exitProcess
import uniffi.vulti_ffi.*

class Row(val name: String, val call: (Cases) -> Any?) { var ns = 0L; var n = 0; var threw = 0 }

private val EC = KeyPairGenerator.getInstance("EC").apply { initialize(ECGenParameterSpec("secp256r1")) }
private fun java.math.BigInteger.fixed(): ByteArray { val b = toByteArray(); return if (b.size > 32) b.copyOfRange(b.size - 32, b.size) else ByteArray(32 - b.size) + b }
private fun x963(p: ECPublicKey) = byteArrayOf(4) + p.w.affineX.fixed() + p.w.affineY.fixed()

/** A device's keys, in software. `moods`: now and then it refuses, answers short, or fails as nothing expects. */
class Keys(private val r: Random, private val moods: Boolean) : DeviceKeyProvider, IdentityKeyProvider {
    private val pair = EC.generateKeyPair(); val point = x963(pair.public as ECPublicKey); private val seed = ByteArray(32).also(r::nextBytes)
    private fun mood(): Int = if (moods) r.nextInt(40) else 9
    private fun or(normal: () -> ByteArray): ByteArray = when (mood()) {
        0 -> throw VultiException.DeviceKey("the person said no"); 1 -> throw VultiException.Other("é \u0000 \"x\""); 2 -> throw IllegalStateException("nobody expects this")
        3 -> ByteArray(r.nextInt(40)); 4 -> throw VultiException.BadPeer(3u, "a peer"); else -> normal()
    }
    override fun `ecdh`(`peerPublicKey`: ByteArray): ByteArray = or {
        val f = KeyFactory.getInstance("EC"); val spec = (pair.public as ECPublicKey).params; val b = `peerPublicKey`
        KeyAgreement.getInstance("ECDH").run { init(pair.private); doPhase(f.generatePublic(ECPublicKeySpec(ECPoint(java.math.BigInteger(1, b.copyOfRange(1, 33)), java.math.BigInteger(1, b.copyOfRange(33, 65))), spec)), true); generateSecret() }
    }
    override fun `publicKey`(): ByteArray = or { point }
    override fun `sign`(`message`: ByteArray): ByteArray = or { Signature.getInstance("SHA256withECDSA").run { initSign(pair.private); update(`message`); sign() } }
    override fun `pqSeed`(): ByteArray = or { seed }
}

/** The values of before, a bounded number of each. */
class Pool<T>(private val r: Random, private val most: Int) {
    private val all = ArrayList<T>()
    fun add(x: T) { if (all.size < most) all.add(x) else all[r.nextInt(most)] = x }
    fun any(): T? = if (all.isEmpty()) null else all[r.nextInt(all.size)]
}

class Cases(val r: Random) {
    val texts = Pool<String>(r, 600); val blobs = Pool<ByteArray>(r, 400)
    private val objects = HashMap<String, Pool<Any>>(); private val records = HashMap<String, Pool<Any>>()
    private val keys = List(3) { Keys(r, it == 2) }
    fun odds(n: Int) = r.nextInt(n) == 0
    fun below(n: Int) = r.nextInt(n)
    fun hold(kind: String, x: Any) = objects.getOrPut(kind) { Pool<Any>(r, 8) }.add(x)
    fun record(kind: String, x: Any) = records.getOrPut(kind) { Pool(r, 60) }.add(x)
    class Nothing(kind: String) : Exception(kind)
    @Suppress("UNCHECKED_CAST") fun <T> held(kind: String): T {
        // Never one object twice in a call: the Rust waits for itself then.
        repeat(8) { val x = objects[kind]?.any() ?: throw Nothing(kind); if (lent.none { it === x }) { lent.add(x); return x as T } }
        throw Nothing(kind)
    }
    val lent = ArrayList<Any>()
    @Suppress("UNCHECKED_CAST") fun <T> again(kind: String): T? = if (odds(3)) null else records[kind]?.any() as T?
    fun key(): DeviceKeyProvider = if (odds(4)) keys[2] else keys[0]
    fun identity(): IdentityKeyProvider = if (odds(4)) keys[2] else keys[below(2)]
    fun flag(@Suppress("UNUSED_PARAMETER") n: String) = r.nextBoolean()
    fun u8(n: String): UByte = when { n.contains("evice") || n == "id" || n == "recipient" || n == "asker" || n == "cosigner" -> (if (odds(12)) below(256) else 1 + below(6)).toUByte(); n == "digits" -> (6 + 2 * below(2)).toUByte(); n == "piece" -> below(4).toUByte(); odds(8) -> below(256).toUByte(); else -> below(9).toUByte() }
    fun u32(n: String): UInt = when { n == "period" -> listOf(30u, 60u, 1u, 0u)[below(4)]; n == "width" || n == "height" -> below(40).toUInt(); n == "decoys" || n == "count" -> below(20).toUInt(); odds(20) -> r.nextInt().toUInt(); else -> below(300).toUInt() }
    fun u64(@Suppress("UNUSED_PARAMETER") n: String): ULong = when (below(12)) { 0 -> 0uL; 1 -> ULong.MAX_VALUE; 2 -> r.nextLong().toULong(); 3 -> below(100).toULong(); else -> (1_760_000_000L + below(90_000_000)).toULong() }
    fun f32(@Suppress("UNUSED_PARAMETER") n: String) = r.nextFloat() * 100
    fun f64(@Suppress("UNUSED_PARAMETER") n: String) = r.nextDouble() * 100
    private fun hex(n: Int) = (1..n).joinToString("") { "0123456789abcdef"[below(16)].toString() }
    private fun word() = (0..below(7)).joinToString("") { (if (odds(15)) "éßİΣ字😀\u200b"[below(5)] else 'a' + below(26)).toString() }
    fun text(name: String): String {
        val n = name.lowercase()
        if (odds(6)) texts.any()?.let { return it }
        if (odds(25)) return listOf("", " ", "\u0000", "\"\\\n", "x".repeat(below(3000)), "ﷺ", "\uFEFFa")[below(7)]
        return when {
            n.contains("host") || n.contains("site") || n == "address" || n.contains("url") || n == "origin" || n == "typed" || n == "rpid" ->
                listOf("", "https://", "http://", "www.", "login.")[below(5)] + HOSTS[below(HOSTS.size)] + listOf("", "", "/login?next=https://evil.example", ":8443/x", ".")[below(5)]
            n == "uri" -> "otpauth://totp/${word()}:${word()}?secret=JBSWY3DPEHPK3PXP&issuer=${word()}&digits=${6 + below(3)}&period=${10 * below(7)}&algorithm=${listOf("SHA1", "SHA256", "SHA512", "MD5")[below(4)]}"
            n == "secret" -> listOf("JBSWY3DPEHPK3PXP", "jbsw y3dp ehpk 3pxp", "bad!", hex(32), "GEZDGNBVGY3TQOJQGEZDGNBVGY3TQOJQ")[below(5)]
            n == "id" || n.endsWith("id") || n == "ids" || n == "record" || n == "blob" || n == "editof" -> if (odds(4)) hex(64) else "id-${below(30)}"
            n.contains("kind") -> KINDS[below(KINDS.size)]
            n == "query" -> listOf("bank", "shop", "a", "bank.example", word())[below(5)]
            n.contains("user") -> listOf("ann", "ann@mail.example", "Bob", "", "é", "e\u0301")[below(6)]
            n.contains("password") -> listOf("hunter2", "correct-horse-battery", "", "Aa1!Aa1!", word() + below(99))[below(5)]
            n == "name" || n == "vaultname" -> listOf("main", "Work", "a b", "", "Ünï", word())[below(6)]
            n.contains("folder") || n == "path" -> listOf("", "A", "A/B", "/A//b/", "Scans", "a/../b")[below(6)]
            n == "csv" || n == "text" -> listOf("url,username,password\nhttps://a.example,ann,x\n", "VULTI1:abc", "https://vulti.org/c#VULTI1:abc", "see https://shop.example/x now", word())[below(5)]
            n == "notes" || n == "line" -> listOf("", "a note", "two\nlines", word())[below(4)]
            else -> (0..below(3)).joinToString(" ") { word() }
        }
    }
    fun bytes(name: String): ByteArray {
        val n = name.lowercase()
        if (n.contains("key") && odds(2)) return keys[below(3)].point
        val old = blobs.any()
        if (old != null && !odds(5)) { if (!odds(6) || old.isEmpty()) return old; val c = old.copyOf(); when (below(3)) { 0 -> c[below(c.size)] = below(256).toByte(); 1 -> return c.copyOf(below(c.size)); else -> return c + byteArrayOf(1) }; return c }
        return ByteArray(listOf(0, 1, 16, 32, 65, 97, below(300))[below(7)]).also(r::nextBytes)
    }
}
fun <T> list(r: Cases, f: () -> T): List<T> = List(if (r.odds(12)) r.below(40) else r.below(4)) { f() }
fun <K, V> map(r: Cases, k: () -> K, v: () -> V): Map<K, V> = HashMap<K, V>().also { m -> repeat(r.below(5)) { m[k()] = v() } }
private val HOSTS = listOf("bank.example", "shop.co.uk", "co.uk", "accounts.google.com", "google.com", "github.com", "a.github.io", "münchen.de", "192.168.1.9", "localhost", "BANK.example", "x", "s3.amazonaws.com", "[::1]", "bank.example..")
private val KINDS = listOf("", "note", "card", "id", "wifi", "ssh", "secret", "file", "login", "get", "opened", "new", "edit", "delete", "webauthn.create", "webauthn.get")

/** A vault of two devices and a key, opened, with entries in it: what most calls want to have. */
private fun begin(c: Cases) {
    val s = (1..3).map { SetupSession(it.toUByte(), "made up".toByteArray()) }; val d = s.map { it.dealing() }
    val shares = s.mapIndexed { i, x -> x.finalize(d, (1..3).associate { (it.toUByte() as UByte) to s[it - 1].shareFor((i + 1).toUByte()) }) }
    val made = createVaultUnlocked(shares.first { try { createVaultUnlocked(it); true } catch (_: VultiException) { false } })
    s.forEach { c.hold("SetupSession", it) }; d.forEach(c.blobs::add); shares.forEach { c.hold("KeyShare", it); c.blobs.add(it.toBytes()); c.blobs.add(it.publicShares()) }
    keep(c, made); c.blobs.add(made.vault.toBytes()); c.blobs.add(made.vault.unlockChallenge())
    val partials = shares.take(2).map { it.partialUnlock(made.vault.unlockChallenge()) }; partials.forEach(c.blobs::add); c.hold("UnlockedVault", made.vault.unlock(shares[0].publicShares(), partials))
    val log = VaultLog(); c.hold("VaultLog", log)
    repeat(12) { i -> val e = newEntry(c).copy(id = "id-$i", deleted = false); c.record("Entry", e)
        try { val b = made.unlocked.sealEntry(made.vault, e); c.blobs.add(b); log.add(b) } catch (_: VultiException) {}   // a code that is none
    }
    keep(c, made.unlocked.reconcile(made.vault, log, 1_790_000_000uL))
}

fun main(a: Array<String>) {
    val seconds = a[0].toInt(); val seed = a[1].toLong(); val r = Random(seed); val c = Cases(r)
    progress(); repeat(2) { begin(c) }
    val end = System.nanoTime() + seconds * 1_000_000_000L; var n = 0L; var lacked = 0L; val kinds = java.util.TreeMap<String, Int>()
    while (System.nanoTime() < end) {
        // Of a few, the one that has had the least time: no slow call takes all of it.
        val row = (1..4).map { ROWS[r.nextInt(ROWS.size)] }.minBy { it.ns }; val t = System.nanoTime()
        c.lent.clear()
        try { val x = row.call(c); n++; row.n++; keep(c, x) } catch (_: Cases.Nothing) { lacked++; continue } catch (e: Exception) { n++; row.n++; row.threw++; kinds.merge(e::class.java.simpleName, 1, Int::plus) }
        row.ns += System.nanoTime() - t
        if (n % 5000 == 0L) begin(c)
    }
    println("cases: seed $seed, $n calls, ${ROWS.count { it.n > it.threw }} of ${ROWS.size} answered at least once, ${ROWS.count { it.n > 0 }} called; refusals $kinds")
    ROWS.filter { it.n == it.threw }.forEach { println("  never answered: ${it.name} (${it.n} calls)") }
    exitProcess(0)
}

/** The app draws how far a rebuild is by the memo's count, asked from inside the key's answers: each one has to be there when the next is asked. */
private fun progress() {
    val memo = QuickKeyMemo(); val seen = ArrayList<ULong>(); val key = Keys(Random(1), false)
    val telling = object : DeviceKeyProvider { override fun `ecdh`(`peerPublicKey`: ByteArray): ByteArray { seen.add(memo.count()); return key.ecdh(`peerPublicKey`) } }
    val c = Cases(Random(7)); val entries = (0..9).map { newEntry(c).copy(id = "p$it", host = "h$it.example", password = "x", quick = true, deleted = false, retiredAt = 0uL, file = null, item = null, passkey = null) }
    QuickStore.rebuildWith(telling, memo, entries, 0u); seen.add(memo.count()); val once = seen.size
    QuickStore.rebuildWith(telling, memo, entries, 0u)
    val good = seen.take(once) == (0 until once).map { it.toULong() } && seen.size == once && once > 10
    println("${if (good) "ok   " else "FAILED"} progress: the memo counts each answer as it comes ($seen)")
}
