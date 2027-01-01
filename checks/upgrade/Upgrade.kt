// The controller: released versions and the Blood core in one process, each version in a class loader of its own.
//   upgrade <folder of jars and cores> <versions, comma> <seeds from-to> <logins>
//   mixed ...                          (Mixed.kt)
import java.io.File
import java.net.URLClassLoader
import java.util.Random

/** [jar]: the engine of that version. [core]: the library under it. */
class Version(val name: String, jar: File, core: File) {
    val side: Side
    init {
        // UniFFI's Kotlin reads this once, as its class is loaded; the library's file name differs, so JNA opens each on its own.
        System.setProperty("uniffi.component.vulti_ffi.libraryOverride", core.absolutePath)
        val l = object : URLClassLoader(arrayOf(File(jar.path.removeSuffix(".jar") + "-driver.jar").toURI().toURL(), jar.toURI().toURL(), File(jar.path.removeSuffix(".jar") + "-desk.jar").toURI().toURL()), Version::class.java.classLoader) {}
        side = Class.forName("Driver", true, l).getDeclaredConstructor().newInstance() as Side
        Class.forName("uniffi.vulti_ffi.UniffiLib", true, l)
    }
    fun call(op: String, vararg a: Any?): Any? = try { side.call(op, *a) } catch (e: java.lang.reflect.InvocationTargetException) { throw e.targetException }
    @Suppress("UNCHECKED_CAST") fun map(op: String, vararg a: Any?) = call(op, *a) as Map<String, Any?>
    @Suppress("UNCHECKED_CAST") fun text(op: String, vararg a: Any?) = call(op, *a) as Map<String, String>
}

/** The jars and cores by name: `v26.9` its own Rust core, `blood` the engine of 3f6bfc16 over the Blood core, `pin` the same over its Rust. */
fun versions(dir: File, names: List<String>): Map<String, Version> = names.associateWith { n ->
    Version(n, File(dir, "jars/${if (n == "blood") "pin" else n}.jar"), File(dir, "cores/$n/lib$n.so")) }

var good = 0L
var wrong = 0
/** Logins a released version folded into another after going back. */
var folds = 0
fun check(ok: Boolean, what: () -> String) { if (ok) good++ else { wrong++; if (wrong <= 60) println("WRONG " + what()) } }

/** The values of [want] that [got] has otherwise, by name. */
fun differ(want: Map<String, String>, got: Map<String, String>, but: Set<String> = emptySet()): List<String> =
    (want.keys + got.keys).filter { it !in but && want[it] != got[it] }.sorted()

/** Both from a little before the first letter in which they differ. */
fun apart(a: String?, b: String?): String {
    if (a == null || b == null) return "   want ${short(a)}\n   got  ${short(b)}"
    val i = a.indices.firstOrNull { it >= b.length || a[it] != b[it] } ?: a.length
    return "   want at $i of ${a.length}: ${short(a.substring(maxOf(0, i - 60)))}\n   got  at $i of ${b.length}: ${short(b.substring(maxOf(0, i - 60)))}"
}
fun short(s: String?) = s?.let { if (it.length > 160) it.take(160) + "..." else it } ?: "(none)"
fun compared(where: String, want: Map<String, String>, got: Map<String, String>, but: Set<String> = emptySet()) {
    val bad = differ(want, got, but)
    good += (want.keys + got.keys).size - bad.size
    for (k in bad) { wrong++; if (wrong <= 60) println("WRONG $where $k\n" + apart(want[k], got[k])) }
}

/** The time of day of this program (clock.c): it runs, or stands still. It never goes back. */
object Clock {
    private val m = java.io.RandomAccessFile(System.getProperty("vulti.clock"), "rw").channel.map(java.nio.channels.FileChannel.MapMode.READ_WRITE, 0, 16).order(java.nio.ByteOrder.nativeOrder())
    /** Stands from now on, [ms] later than it is. */
    fun stand(ms: Long = 3_000) { m.putLong(0, System.currentTimeMillis() + ms) }
    /** Runs on from where it stands. */
    fun run() { val at = m.getLong(0); if (at == 0L) return; m.putLong(0, 0); m.putLong(8, m.getLong(8) + at - System.currentTimeMillis()) }
    fun test() { stand(); val a = System.currentTimeMillis(); Thread.sleep(20); check(System.currentTimeMillis() == a) { "the clock does not stand" }; run(); Thread.sleep(20); check(System.currentTimeMillis() > a) { "the clock does not run" } }
}

/** A login's site, user name and password, as a dump has them. */
fun who(e: String): Triple<String, String, String> {
    fun f(n: String): String { val a = e.indexOf(n + "=\""); if (a < 0) return ""; var i = a + n.length + 2; while (i < e.length && e[i] != '"') i += if (e[i] == '\\') 2 else 1; return e.substring(a + n.length + 1, minOf(i + 1, e.length)) }
    return Triple(f("host"), f("username"), f(",password").ifEmpty { f("password") })
}

const val PASS = "copper lantern 42"

/** A text as a dump has it. */
fun quoted(s: String): String { val o = StringBuilder("\""); for (c in s) when { c == '"' -> o.append("\\\""); c == '\\' -> o.append("\\\\"); c == '\n' -> o.append("\\n"); c == '\r' -> o.append("\\r"); c == '\t' -> o.append("\\t"); c == '\b' -> o.append("\\b"); c == '\u000c' -> o.append("\\f"); c < ' ' -> o.append("\\u%04x".format(c.code)); else -> o.append(c) }; return o.append('"').toString() }

fun upgrade(dir: File, names: List<String>, seeds: LongRange, logins: Int) {
    val all = versions(dir, names + "blood" + "pin")
    val new = all.getValue("blood"); val rust = all.getValue("pin")
    for (n in names) for (seed in seeds) {
        val old = all.getValue(n); val net = Net(); val name = "vault $seed ü"; val at = "$n seed $seed"
        val before = good to wrong
        val t0 = System.nanoTime()
        val d = old.call("device", "Old", net)!!
        val code = old.map("solo", d, name, PASS)["code"] as String
        val keys = listOf(old, new, rust).associateWith { it.call("key", code, PASS) }
        old.call("fill", d, seed, logins)
        old.call("quick", d)
        old.call("lock", d)
        // Saves made while locked, which the next unlock takes in: by the released version.
        old.call("saveLocked", d, "locked$seed.example", "late", "typed while locked"); old.call("saveLockedItem", d, "Locked card")
        val kept = old.map("export", d)
        val waiting = old.call("unsynced", d)
        val lost = mutableListOf<String>()
        val sites = List(8) { "site$it.example" } + "locked$seed.example"
        fun copy(v: Version, m: Map<String, Any?>) = v.call("import", "Copy", net, m, lost)!!
        fun shown(v: Version, d: Any, vault: String): Map<String, String> = v.text("dump", v.call("open", d, keys[v], vault)!!).also { v.call("lock", d) }
        fun gets(v: Version, d: Any) = sites.map { v.call("get", d, it) }

        // UPGRADE: the released version opens its own copy again (the control), then the Blood core and, beside it, the Rust it was ported from.
        Clock.stand()
        val copies = listOf(old, new, rust).associateWith { copy(it, kept) }
        for (v in listOf(new, rust)) {
            check(v.call("unsynced", copies[v]) == waiting) { "$at: the saves waiting while locked, ${v.name}" }
        }
        val get = gets(old, copies[old]!!)
        for (v in listOf(new, rust)) for ((i, g) in gets(v, copies[v]!!).withIndex()) check(g == get[i]) { "$at: Get ${sites[i]} while locked, ${v.name}: $g for ${get[i]}" }
        var kept0 = emptyMap<String, String>()
        for (vault in listOf(name, "no such name")) {
            val say = if (vault == name) "opened" else "its decoy opened"
            val want = shown(old, copies[old]!!, vault); if (vault == name) kept0 = want; val got = shown(new, copies[new]!!, vault); val port = shown(rust, copies[rust]!!, vault)
            compared("$at: $say by Blood", want, got, VOLATILE + PORTED)
            compared("$at: $say by Blood beside 3f6bfc16's Rust", port, got, setOf("log"))
        }

        // Blood writes: changes of every kind.
        Clock.run()
        val b = copies[new]!!
        val s = new.call("open", b, keys[new], name)!!
        val r = Random(seed * 77)
        repeat(60) { new.call("step", s, r, it.toLong()) }
        val (changed, retired, card) = new.call("known", s) as List<*>
        new.call("quick", b)
        new.call("lock", b)
        val back = new.map("export", b)

        // GOING BACK: the released version opens what Blood wrote, and shows what Blood shows.
        Clock.stand()
        val e = copy(old, back)
        val beside = copy(rust, back)
        for ((i, g) in gets(old, e).withIndex()) { val w = new.call("get", b, sites[i]); check(g == w) { "$at: Get ${sites[i]} after going back: $g for $w" } }
        var written = emptyMap<String, String>(); var foldedReal = emptySet<String>()
        for (vault in listOf(name, "no such name")) {
            val w = shown(new, b, vault); if (vault == name) written = w
            compared("$at: what Blood wrote, opened by 3f6bfc16's Rust ($vault)", shown(rust, beside, vault), w, setOf("log"))
            val went = shown(old, e, vault)
            // By what they must be, not by what Blood shows: what it wrote down wrongly it would read the same way.
            if (vault == name) {
                val c = went["entries/$changed"] ?: ""; val past = Regex("password=\"(p\\d+)\"").findAll(c).map { it.groupValues[1] }.toList()
                check(past.toSet() == (2..12).map { "p$it" }.toSet() && past.size == 11) { "$at: a password changed twelve times has ${past.size}: $past" }
                check(Regex("retiredAt=[1-9]").containsMatchIn(went["entries/$retired"] ?: "")) { "$at: a login retired in Blood is not: ${short(went["entries/$retired"])}" }
                val ids = Regex("photos\":\"([^\"]*)\"").find(went["entries/$card"] ?: "")?.groupValues?.get(1)?.split(",").orEmpty()
                check(ids.size == 3 && ids.all { (went["bytes/$it"] ?: "missing").startsWith("3 ") }) { "$at: a card with three photos has $ids: ${short(went["entries/$card"])}" }
            }
            // Two logins of one site and user name, one of them taken in early: the released versions fold it into the other and keep what it had as a
            // change that waits, seen at the next unlock. 3f6bfc16 leaves both where the other was made later (reconcile, `fold_early_logins`).
            val folded = w.keys.filter { it.startsWith("entries/") && it !in went }.map { it.substring(8) }
            // In the decoy a login folded in the real vault is gone too; what it had waits in the real one.
            if (vault != name) for (x in folded) check(x in foldedReal) { "$at: $x is gone from the decoy alone" }
            else foldedReal = folded.toSet()
            if (vault == name && folded.isNotEmpty()) {
                val again = old.call("open", e, keys[old], vault)!!; val has = old.call("passwords", again) as Set<*>; old.call("lock", e)
               
                for (x in folded) { folds++; val (h, u) = who(w.getValue("entries/$x")); val p = who(w.getValue("entries/$x")).third
                    check(went.any { (k, v) -> k.startsWith("entries/") && who(v).let { it.first == h && it.second == u } }) { "$at: $x is gone and no login of $h $u is there" }
                    check(p in has.map { quoted(it as String) }) { "$at: the password of $x is nowhere" } }
            }
            val byFold = if (folded.isEmpty()) emptySet() else setOf("entries.count", "lastUsed.count", "recent", "recent.count", "decoy", "pending.count") +
                (w.keys + went.keys).filter { k -> k.startsWith("recent/") || k.startsWith("pending/") || folded.any { k.endsWith(it) } }
            compared("$at: ${if (vault == name) "what Blood wrote" else "the decoy Blood wrote"}, opened by the released version", w, went, VOLATILE + PORTED + byFold)
        }
        // And a save that Blood kept while locked.
        new.call("saveLocked", b, "blood$seed.example", "late", "typed while locked, in Blood"); new.call("saveLockedItem", b, "Locked in Blood")
        val f = copy(old, new.map("export", b))
        val after = shown(old, f, name)
        val late = after.keys.filter { it.startsWith("entries/") && it !in written }
        check(late.size == 2 && late.any { after.getValue(it).contains("typed while locked, in Blood") } && late.any { after.getValue(it).contains("Locked in Blood") }) { "$at: the saves Blood kept while locked: $late" }
        // In quick access or not, as those that the released version kept while locked.
        fun quick(text: String, m: Map<String, String>) = m.values.firstOrNull { it.contains(text) }?.let { Regex("quick=(true|false)").find(it)?.value }
        for ((own, blood) in listOf("\"locked$seed.example\"" to "\"blood$seed.example\"", "Locked card" to "Locked in Blood")) if (quick(own, kept0) != null)
            check(quick(own, kept0) == quick(blood, after)) { "$at: $blood is ${quick(blood, after)}, $own ${quick(own, kept0)}" }
        Clock.run()
        // The released version writes in it again, and Blood opens that.
        val g = old.call("open", f, keys[old], name)!!
        repeat(20) { old.call("step", g, r, it.toLong()) }; old.call("quick", f); old.call("lock", f)
        Clock.stand()
        val h = copy(new, old.map("export", f))
        compared("$at: written by Blood, then by the released version, opened by Blood", shown(old, f, name), shown(new, h, name), VOLATILE + PORTED)
        Clock.run()
        if (lost.isNotEmpty()) println("note $at: 3f6bfc16 has no place for ${lost.distinct()}")
        net.close()
        println("$at: ${kept.size} kept things, ${written.keys.count { it.startsWith("entries/") }} entries; ${good - before.first} compared, ${wrong - before.second} wrong; ${(System.nanoTime() - t0) / 1_000_000} ms")
    }
}

/** Counts what one unlock did, not what the vault holds; the hash of the records' ids, new at each unlock that takes something in. */
val VOLATILE = setOf("accepted", "dropped", "log")
/** What 3f6bfc16's Rust itself says otherwise than the released versions: the CSV's quotes and its NUL, and a deletion counted as the vault's newest change. There Blood must be as that Rust. */
val PORTED = setOf("csv", "watermark")

fun main(a: Array<String>) {
    val dir = File(a[1])
    Clock.test()
    fun range(s: String) = s.split("-").let { it[0].toLong()..it.last().toLong() }
    when (a[0]) {
        "upgrade" -> upgrade(dir, a[2].split(","), range(a[3]), a[4].toInt())
        "folders" -> folders(dir, File(a[2]), a[3].split(","), a[4].toLong(), a[5].toInt())
        "desk" -> desk(dir, File(a[2]), a[3].split(","), a[4].toLong(), a[5].toInt())
        "deskback" -> deskback(dir, a[2], File(a[3]), File(a[4]), a[5], a.getOrNull(6)?.toInt() ?: 1)
        "older" -> older(dir, a[2], File(a[3]), File(a[4]), File(a[5]), a[6], a.size > 7)
        "kinds" -> kinds(dir, a[2].split(","), range(a[3]))
        "large" -> large(dir, a[2], a[3].toInt())
        "reach" -> reach(dir, a[2], File(a[3]))
        "serve" -> serve(dir, a[2], File(a[3]))
        "hosted" -> hosted(dir, a[2], File(a[3]))
        "back" -> back(dir, a[2], File(a[3]), File(a[4]), a.getOrNull(5)?.toInt() ?: 1)
        "logs" -> logs(dir, a[2].split(","), range(a[3]))
        "flows" -> flows(dir, a[2].split(","), range(a[3]))
        else -> error("what is ${a[0]}?")
    }
    println("$good compared, $wrong wrong" + if (folds > 0) "; $folds logins folded by the released version, their passwords looked for" else "")
    System.exit(if (wrong == 0) 0 else 1)
}
