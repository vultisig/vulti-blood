// A vault shared by devices on a released version and devices on the Blood core.
//   logs:   random schedules of changes and of sync messages lost, doubled and out of order, over the engine's own sessions.
//   flows:  the engine's own runs between devices (setup, unlock, key change, add, rename, restore), with connections cut.
import java.io.File
import java.util.Random
import java.util.concurrent.atomic.AtomicInteger

/** One device: the version it runs, what it is there, and its open vault. */
class Dev(var v: Version, val name: String, val net: Net) {
    lateinit var d: Any
    lateinit var s: Any
    var key: Any? = null
    fun fresh() = apply { d = v.call("device", name, net)!! }
    fun from(m: Map<String, Any?>) = apply { d = v.call("import", name, net, m, mutableListOf<String>())!! }
    /** What this device has, on another version: an upgrade, or going back. */
    fun move(to: Version) { val m = v.map("export", d); v = to; key = null; from(m) }
    fun open(code: String, vault: String) { if (key == null) key = v.call("key", code, PASS); s = v.call("openRaw", d, key, vault)!! }
    override fun toString() = "$name on ${v.name}"
}

/** Waits for a run's outcomes; what each said. Where one failed, the others are cancelled after a while, as a person would. */
@Suppress("UNCHECKED_CAST")
fun ends(vararg q: Pair<Dev, Any?>): List<Map<String, Any?>> {
    val out = arrayOfNulls<Map<String, Any?>>(q.size)
    var stop = System.currentTimeMillis() + 60_000
    var told = false
    while (out.any { it == null }) {
        for ((i, x) in q.withIndex()) if (out[i] == null) {
            out[i] = x.first.v.call("poll", x.second, 5L) as Map<String, Any?>?
            if (out[i]?.get("kind") == "Failed") stop = minOf(stop, System.currentTimeMillis() + 2_500)
        }
        if (System.currentTimeMillis() > stop) {
            if (told) { for (i in out.indices) if (out[i] == null) out[i] = mapOf("kind" to "Failed", "text" to "never ended", "of" to null); break }
            told = true; stop += 20_000
            q.forEachIndexed { i, x -> if (out[i] == null) x.first.v.call("cancel", x.first.d) }
        }
    }
    return out.map { it!! }
}
fun ok(r: List<Map<String, Any?>>) = r.none { it["kind"] == "Failed" }
fun says(r: List<Map<String, Any?>>) = r.joinToString(" / ") { "${it["kind"]} ${it["text"]}" }

/** [host] shows the codes of [op], [guests] scan them in turn. */
fun run(op: String, code: String, host: Dev, guests: List<Dev>, vararg a: Any?): List<Map<String, Any?>> {
    val h = host.v.call(op, host.d, *a)
    val g = mutableListOf<Pair<Dev, Any?>>()
    for (x in guests) { val t = host.v.call("code", host.d, code) as String? ?: break; g += x to x.v.call("scan", x.d, t) }
    return ends(host to h, *g.toTypedArray())
}

fun setup(devs: List<Dev>, vault: String): List<Map<String, Any?>> = run("hostSetup", "setup", devs[0], devs.drop(1), vault, devs.size)

fun lockAll(devs: List<Dev>) = devs.forEach { it.v.call("lock", it.d) }

/** The emergency code of a vault, made by its devices together. */
fun codeOf(devs: List<Dev>, vault: String, tries: Int = 1): String? {
    repeat(tries) {
        val r = run("hostKey", "key", devs[0], devs.drop(1), vault, PASS)
        val made = r[0]["of"]
        if (r[0]["kind"] == "EmergencyKeyMade") return made!!.javaClass.getMethod("getQr").invoke(made) as String
        println("      key: ${says(r)}")
    }
    return null
}

/** Every entry any device had, and those somebody deleted: at the end no other is missing, unless it was folded into another login: then its password is still somewhere. */
class Known {
    val had = HashMap<String, String>(); val gone = HashSet<String>(); val pw = HashMap<String, String>()
    /** By device: what it ever showed. What only a lost device had is lost with it. */
    val at = HashMap<String, HashSet<String>>()
    fun lost(d: Dev) { val had1 = at.remove(d.name).orEmpty(); gone += had1.filter { i -> at.values.none { i in it } } }
    @Suppress("UNCHECKED_CAST") fun see(d: Dev, s: Any) { for (i in d.v.call("ids", s) as List<String>) { had.putIfAbsent(i, d.toString()); at.getOrPut(d.name) { HashSet() } += i }; pw.putAll(d.v.call("logins", s) as Map<String, String>) }
    @Suppress("UNCHECKED_CAST") fun step(d: Dev, s: Any, r: Random, at: Long) { gone += d.v.call("step", s, r, at) as List<String>; see(d, s) }
    @Suppress("UNCHECKED_CAST") fun all(where: String, d: Dev, s: Any) {
        val now = (d.v.call("ids", s) as List<String>).toSet(); val left = had.keys.filter { it !in gone && it !in now }
        good += had.size - left.size
        if (left.isEmpty()) return
        val has = d.v.call("passwords", s) as Set<*>
        for (i in left) { folds++; check(pw[i] in has) { "$where: $d lost entry $i, first seen on ${had[i]}, and its password is nowhere" } }
    }
}

/** What must be the same on every device of a vault once they agree. */
val OWN = setOf("accepted", "dropped", "recent", "slot.device", "slot.names", "slot.share", "slot.addrs", "slot.tcs", "slot.tcsAt", "slot.backup", "slot.auto", "slot.prev", "slot.keyUnchecked") + PORTED

fun logs(dir: File, names: List<String>, seeds: LongRange) {
    val all = versions(dir, names)
    // Setup and the key by the devices themselves, once: the versions mixed already here.
    val net = Net(); val vault = "mixed"
    val devs = names.mapIndexed { i, n -> Dev(all.getValue(n), "D${i + 1}", net).fresh() }
    val r = setup(devs, vault)
    check(ok(r)) { "setup ${devs}: ${says(r)}" }; if (!ok(r)) return
    lockAll(devs)
    val code = codeOf(devs, vault) ?: run { check(false) { "no key" }; return }
    lockAll(devs)
    val kept = devs.map { it.v.map("export", it.d) }
    val keys = HashMap<String, Any?>()
    all.values.forEach { keys[it.name] = it.call("key", code, PASS) }
    println("set up by ${names.joinToString()}")
    var sent = 0L; var lost = 0L; var doubled = 0L; var late = 0L; var steps = 0L; var moves = 0L; var rounds = 0L; var differ = 0
    for (seed in seeds) {
        val rnd = Random(seed * 1_000_003); val was = wrong
        val three = devs.indices.map { i -> Dev(all.getValue(names[i]), "D${i + 1}", net).from(kept[i]).also { it.key = keys[it.v.name]; it.open(code, vault) } }
        class Msg(val from: Int, val to: Int, val kind: String, val b: ByteArray)
        val bag = ArrayList<Msg>()
        val known = Known()
        fun post(m: Msg) { sent++; if (rnd.nextInt(100) < 15) { lost++; return }; bag += m; if (rnd.nextInt(100) < 10) { doubled++; bag += m } }
        fun handle(m: Msg, answer: (Msg) -> Unit) {
            val t = three[m.to]
            when (m.kind) {
                "summary" -> t.v.list("bySummary", t.s, m.b).forEach { answer(Msg(m.to, m.from, "delta", it)) }
                "sketch" -> t.v.list("bySketch", t.s, m.b, "link${m.from}").forEach { answer(Msg(m.to, m.from, "delta", it)) }
                else -> { t.v.call("take", t.s, m.b); if (rnd.nextInt(3) != 0) t.v.call("settle", t.s) }
            }
        }
        try {
            repeat(30 + rnd.nextInt(50)) {
                val i = rnd.nextInt(three.size); val t = three[i]
                when (rnd.nextInt(20)) {
                    in 0..7 -> { steps++; known.step(t, t.s, rnd, rnd.nextInt(3).toLong()) }
                    in 8..11 -> { val to = (i + 1 + rnd.nextInt(three.size - 1)) % three.size; if (rnd.nextBoolean()) post(Msg(i, to, "summary", t.v.call("summary", t.s) as ByteArray)) else post(Msg(i, to, "sketch", t.v.call("sketch", t.s) as ByteArray)) }
                    in 12..18 -> if (bag.isNotEmpty()) { val at = rnd.nextInt(bag.size); if (at > 0) late++; handle(bag.removeAt(at), ::post) }
                    // Lock and unlock; now and then on the other version: an upgrade, or going back, in the middle.
                    else -> { t.v.call("settle", t.s); t.v.call("close", t.s); if (rnd.nextInt(3) == 0) { moves++; t.move(all.getValue(names.filter { it != t.v.name }.let { o -> if (o.isEmpty()) t.v.name else o[rnd.nextInt(o.size)] })); t.key = keys[t.v.name] }; t.open(code, vault) }
                }
            }
            // In the end every device hears every other, and nothing is lost any more.
            fun together(): Int {
                var n = 0
                while (n++ < 8) {
                    for (i in three.indices) for (j in three.indices) if (i != j) { val a = three[i]; val b = three[j]
                        for (p in b.v.list("bySummary", b.s, a.v.call("summary", a.s) as ByteArray)) a.v.call("take", a.s, p); a.v.call("settle", a.s) }
                    if (three.map { it.v.call("fingerprint", it.s) }.distinct().size == 1) break
                }
                return n
            }
            val n = together()
            // Two devices apart, each changes another field of one login: both changes stay, on every device. (That both agree would not show a wrong merge.)
            val (x, y) = three.indices.shuffled(rnd).map { three[it] }
            val id = (x.v.call("logins", x.s) as Map<*, *>).keys.map { it as String }.sorted().firstOrNull()
            if (id != null && n <= 8) {
                Clock.stand(600_000); Clock.run()   // Later than any change so far, and than the dates of the merges, each some seconds after the last.
                x.v.call("editPassword", x.s, id, "apart $seed"); Clock.stand(30_000); Clock.run(); y.v.call("editNotes", y.s, id, "notes apart $seed"); known.see(x, x.s)
                check(together() <= 8) { "seed $seed: $three never agree after two changes apart" }
                val has = three.map { (it.v.call("two", it.s, id) as List<*>) }
                for ((i, h) in has.withIndex()) check(h.size > 1 && h[1] == "notes apart $seed" && h.withIndex().any { (k, v) -> k != 1 && v == "apart $seed" }) { "seed $seed: ${three[i]} has $h, after the password was changed on $x and the notes on $y" }
            }
            rounds += n
            check(n <= 8) { "seed $seed: ${three} never agree" }
            for (t in three) { @Suppress("UNCHECKED_CAST") for (id in t.v.call("missing", t.s) as List<String>) three.firstNotNullOfOrNull { o -> o.v.call("blob", o.s, id) as ByteArray? }?.let { t.v.call("putBlob", t.s, id, it) } }
            for (t in three) known.all("seed $seed", t, t.s)
            val d = three.map { it.v.text("dump", it.s) }
            for (i in 1 until d.size) compared("seed $seed: ${three[i]} beside ${three[0]}", d[0], d[i], OWN)
        } catch (e: Throwable) { check(false) { "seed $seed: ${three}: $e at ${e.stackTrace.filter { it.className.startsWith("Driver") || it.className.startsWith("com.vulti") }.take(6)}" } }
        if (wrong > was) differ++
        three.forEach { it.v.call("close", it.s) }
    }
    println("$differ of ${seeds.count()} schedules did not end as they must")
    println("${names.joinToString("+")}: ${seeds.count()} schedules, $steps changes, $sent messages, $lost lost, $doubled doubled, $late out of order, $moves versions changed on the way, $rounds rounds to agree")
}

@Suppress("UNCHECKED_CAST") fun Version.list(op: String, vararg a: Any?) = call(op, *a) as List<ByteArray>

/** The engine's own runs. Each run may be cut; it is made again until it is done, at last with no cut. */
fun flows(dir: File, names: List<String>, seeds: LongRange) {
    val all = versions(dir, names.distinct())
    val tried = AtomicInteger(); val failed = AtomicInteger()
    var conn = 0; var cuts = 0
    for (seed in seeds) {
        val rnd = Random(seed * 7_919)
        val net = Net(); val before = good to wrong; val t0 = System.nanoTime()
        fun pick(k: String) = Dev(all.getValue(names[rnd.nextInt(names.size)]), k, net).fresh()
        val n = 2 + rnd.nextInt(2)
        var devs = List(n) { pick("P${it + 1}") }
        // Never all the same version, when there are two.
        if (names.size > 1 && devs.map { it.v }.distinct().size == 1) devs = devs.dropLast(1) + Dev(all.getValue(names.first { it != devs[0].v.name }), "P$n", net).fresh()
        var vault = "flow $seed"
        val known = Known()
        val road = StringBuilder(devs.joinToString("+") { it.v.name })
        /** [f] until it ends well: at first with cuts, the last three times without. */
        fun again(what: String, calm: Boolean = false, f: () -> List<Map<String, Any?>>): List<Map<String, Any?>>? {
            for (t in 0 until 6) {
                net.chaos = if (t < 3 && !calm) Random(rnd.nextLong()) else null
                tried.incrementAndGet()
                val r = f()
                if (ok(r)) { net.chaos = null; return r }
                failed.incrementAndGet(); road.append(" ($what: ${says(r).take(300)})")
            }
            check(false) { "seed $seed: $what never ends well: $road" }; return null
        }
        fun unlock(a: Dev, b: Dev, calm: Boolean = false): Boolean {
            val r = again("unlock", calm) { run("hostUnlock", "unlock", a, listOf(b), vault).also { x -> if (!ok(x)) lockAll(listOf(a, b)) } } ?: return false
            return check2(a.v.call("adopt", a.d, r[0]) == true && b.v.call("adopt", b.d, r[1]) == true) { "seed $seed: unlock by $a and $b: ${says(r)}" }
        }
        fun agree(a: Dev, b: Dev, what: String) {
            val sa = a.v.call("session", a.d)!!; val sb = b.v.call("session", b.d)!!
            val end = System.currentTimeMillis() + 20_000
            fun one() = a.v.call("fingerprint", sa).let { if (it == b.v.call("fingerprint", sb)) it else null }
            fun linked() = a.v.call("linked", a.d) == true && b.v.call("linked", b.d) == true
            fun done() = a.v.call("ready", sa) == true && b.v.call("ready", sb) == true && (a.v.call("missing", sa) as List<*>).isEmpty() && (b.v.call("missing", sb) as List<*>).isEmpty() && one() != null
            // Both have all, and nothing more is on its way: the note of the unlock itself comes a moment after the rest. Compared only if nothing moved meanwhile.
            while (true) {
                while (!done() && System.currentTimeMillis() < end && (what == "end" || linked())) Thread.sleep(30)
                if (what != "end" && !linked()) { road.append(" cut"); return }   // What a cut link did not bring comes with the next one.
                val now = one(); Thread.sleep(400)
                val da = a.v.text("dump", sa); val db = b.v.text("dump", sb)
                if (now != null && done() && one() == now || System.currentTimeMillis() > end) {
                    check(done()) { "seed $seed: $what: $a and $b do not agree after 20 s; linked ${linked()}" }
                    compared("seed $seed: $what, $b beside $a", da, db, OWN); known.see(a, sa); known.see(b, sb); return
                }
            }
        }
        fun edits(a: Dev, k: Int) { val s = a.v.call("session", a.d)!!; repeat(k) { known.step(a, s, rnd, 0L) } }
        try {
            // A setup that was cut can have been saved by some and not by others: then the name is taken there. A new name each time, as a person would.
            var t = 0
            again("setup") { if (t++ > 0) { vault = "flow $seed-$t"; devs = devs.map { Dev(it.v, it.name, net).fresh() } }; setup(devs, vault).also { if (!ok(it)) lockAll(devs) } } ?: continue
            lockAll(devs)
            repeat(2 + rnd.nextInt(3)) {
                when (rnd.nextInt(5)) {
                    // Changes on both sides of an open link, then each alone after it is gone.
                    0, 1 -> { val (a, b) = devs.shuffled(rnd); if (unlock(a, b)) { edits(a, 4); edits(b, 4); edits(a, 2); agree(a, b, "sync"); road.append(" sync") }; lockAll(devs) }
                    // An upgrade, or going back, of one device.
                    2 -> { val a = devs[rnd.nextInt(devs.size)]; a.move(all.getValue(names[rnd.nextInt(names.size)])); road.append(" ${a.name}:=${a.v.name}") }
                    // A new name, made by all of them.
                    3 -> { val to = "$vault r"; val r = again("rename") { run("hostRename", "rename", devs[0], devs.drop(1), vault, to).also { lockAll(devs) }
                        // Once the one that asked has it, it is done: a device that was cut off then has both names (APP-PROTOCOL.md "Rename").
                        .let { x -> if (x[0]["kind"] == "Renamed") x.take(1)
                            // Cut between the two: a guest has both names, the one that asked the old one, and this name is then in use. The old one holds.
                            else if (road.contains("(rename:") && x.all { it["text"] == "name in use" }) listOf(mapOf("kind" to "Old name")) else x } }; if (r != null && r[0]["kind"] == "Old name") road.append(" old name") else if (r != null) { vault = to; road.append(" rename") } }
                    // The key: every share is new. A device is lost and another takes its place: it never opens again.
                    4 -> { val c = codeOf(devs, vault, 3); lockAll(devs); if (c != null) { road.append(" key")
                        val gone = devs.last(); val stay = devs.first(); val new = pick("N$it")
                        if (devs.size == 2) {
                            val o = stay.v.map("openWithShare", stay.d, stay.v.call("key", c, PASS), vault); lockAll(devs)
                            val r = run("hostAddWithKey", "add", stay, listOf(new), vault, o["share"]); lockAll(listOf(stay, new))
                            check(ok(r)) { "seed $seed: add with the key: ${says(r)}" }
                            if (ok(r)) { known.lost(gone); devs = listOf(stay, new); road.append(" replaced:${new.v.name}")
                                val x = run("hostUnlock", "unlock", stay, listOf(gone), vault); check(!ok(x)) { "seed $seed: the lost device still unlocks: ${says(x)}" }; lockAll(listOf(stay, gone)) }
                        } } }
                }
            }
            // At the end every pair unlocks and agrees.
            for (round in 0..1) for (i in devs.indices) for (j in i + 1 until devs.size) if (unlock(devs[i], devs[j], true)) { if (round == 0) edits(devs[i], 1); agree(devs[i], devs[j], "end"); if (round == 1) for (x in listOf(devs[i], devs[j])) known.all("seed $seed", x, x.v.call("session", x.d)!!); lockAll(devs) }
        } catch (e: Throwable) { check(false) { "seed $seed: $road: $e at ${e.stackTrace.take(5)}" } }
        conn += net.connections.get(); cuts += net.cuts.get(); net.close()
        println("seed $seed: $road; ${good - before.first} compared, ${wrong - before.second} wrong; ${(System.nanoTime() - t0) / 1_000_000} ms")
    }
    println("${names.joinToString("+")}: ${seeds.count()} stories, $tried runs of which $failed were cut and made again, $conn connections, $cuts cut")
}
fun check2(ok: Boolean, what: () -> String): Boolean { check(ok, what); return ok }
