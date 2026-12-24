// Runs the app's own list model (engine/ListModel.kt and what it uses,
// unmodified, with the real core) over a file of cases. Nothing of the
// model is written here: each answer is what the app's functions give, in
// the order its screens call them (VaultList.kt `listView`).
import com.vulti.engine.*
import java.io.File
import java.nio.ByteBuffer
import java.nio.ByteOrder
import uniffi.vulti_ffi.*

class In(b: ByteArray) {
    val b: ByteBuffer = ByteBuffer.wrap(b).order(ByteOrder.LITTLE_ENDIAN)
    fun u8() = b.get().toInt() and 0xff
    fun u32() = b.int
    fun u64() = b.long
    fun bytes(): ByteArray = ByteArray(u32()).also { b.get(it) }
    fun str() = String(bytes(), Charsets.UTF_8)
    fun <T> list(f: () -> T): List<T> = List(u32()) { f() }
}

class Out {
    var b: ByteBuffer = ByteBuffer.allocate(1 shl 16).order(ByteOrder.LITTLE_ENDIAN)
    fun room(n: Int) { if (b.remaining() < n) { val c = ByteBuffer.allocate((b.capacity() + n) * 2).order(ByteOrder.LITTLE_ENDIAN); b.flip(); c.put(b); b = c } }
    fun u8(v: Int) { room(1); b.put(v.toByte()) }
    fun u32(v: Int) { room(4); b.putInt(v) }
    fun u64(v: Long) { room(8); b.putLong(v) }
    fun bytes(v: ByteArray) { u32(v.size); room(v.size); b.put(v) }
    fun str(v: String) = bytes(v.toByteArray(Charsets.UTF_8))
    fun <T> list(v: Collection<T>, f: (T) -> Unit) { u32(v.size); v.forEach(f) }
    fun done(): ByteArray = b.array().copyOf(b.position())
}

val CODE = parseOtpauth("otpauth://totp/Shop:bob?secret=JBSWY3DPEHPK3PXP&issuer=Shop")
val SORTS = listOf(Sort.NAME, Sort.NEWEST, Sort.RECENT, Sort.LABEL, Sort.USERNAME, Sort.RETIRED)
val KINDS = listOf(Kind.PASSWORDS, Kind.FILES, Kind.CODES, Kind.CARDS, Kind.IDS, Kind.WIFI, Kind.NOTES, Kind.SECRETS, Kind.ALL)

fun entry(i: In): Entry {
    val id = i.str(); val host = i.str(); val user = i.str(); val pass = i.str(); val notes = i.str(); val label = i.str()
    val c = i.u64().toULong(); val u = i.u64().toULong(); val r = i.u64().toULong()
    val deleted = i.u8() == 1; val totp = i.u8() == 1
    val second = if (i.u8() == 1) SecondFactor(i.str(), i.str()) else null
    val file = if (i.u8() == 1) { val l = i.str(); val n = i.str(); FileRef(l, n, "", 1u, "", "", i.str()) } else null
    val item = if (i.u8() == 1) { val k = i.str(); val t = i.str(); val f = i.str(); Item(k, t, i.list { i.str() to i.str() }.toMap(), f) } else null
    return Entry(id, host, user, pass, notes, false, c, u, deleted, file = file, totp = if (totp) CODE else null, item = item,
        retiredAt = r, secondFactor = second, label = label)
}

class Shown(val visible: List<Entry>, val groups: List<LabelGroup>?, val recent: List<Entry>, val flat: List<Entry>, val long: Boolean,
    val sections: List<ListSection>, val rows: Int, val sorts: List<Sort>, val kinds: List<Kind>, val filtered: Boolean)

fun view(v: List<Entry>, q: String, sort: Sort, kind: Kind, only: Set<String>?, used: Map<String, Long>): Shown {
    val visible = visibleEntries(v, q, sort, kind, only)
    val long = isLongList(sort, q, only == null)
    val secs = if (long) sections(visible) else emptyList()
    val recent = recentOf(visible, used)
    return Shown(visible, groupsFor(sort, visible), recent, recentFirst(visible, recent), long, secs, rowCount(secs),
        shownSorts(v, sort), shownKinds(v, kind), hasFiles(v))
}

/** The question, read once; asking it is what is timed. */
fun question(op: Int, v: List<Entry>, at: Map<Entry, Int>, i: In): Pair<() -> Any, (Any, Out) -> Unit> {
    fun Out.ids(l: List<Entry>) = list(l) { u32(at.getValue(it)) }
    fun used() = i.list { i.str() to i.u64() }.toMap()
    fun Out.used(m: Map<String, Long>) = list(m.entries.sortedWith { a, b -> java.util.Arrays.compareUnsigned(a.key.toByteArray(), b.key.toByteArray()) }) { str(it.key); u64(it.value) }
    when (op) {
        0 -> {
            val q = i.str(); val sort = SORTS[i.u8()]; val kind = KINDS[i.u8()]; i.u8(); i.str()
            val some = i.u8() == 1; val ids = i.list { i.str() }.toSet(); val u = used()
            return Pair({ view(v, q, sort, kind, if (some) ids else null, u) }) { r, o ->
                r as Shown
                o.ids(r.visible)
                o.u8(when (sort) { Sort.LABEL -> 1; Sort.USERNAME -> 2; else -> 0 })
                o.list(r.groups ?: emptyList()) { g ->
                    o.str(g.label)
                    o.str(if (sort == Sort.LABEL) g.label else if (g.label == "user:") "" else g.name)
                    o.ids(g.entries)
                }
                o.ids(r.recent); o.ids(r.flat)
                o.u8(if (r.long) 1 else 0)
                o.list(r.sections) { s ->
                    o.u8(s.letter.single().code)
                    o.list(s.rows) { w -> when (w) { is ListRow.One -> { o.u8(0); o.u32(at.getValue(w.entry)) }; is ListRow.Site -> { o.u8(1); o.str(w.host); o.ids(w.logins) } } }
                }
                o.u32(r.rows)
                o.bytes(r.sorts.map { SORTS.indexOf(it).toByte() }.toByteArray())
                o.bytes(r.kinds.map { KINDS.indexOf(it).toByte() }.toByteArray())
                o.u8(if (r.filtered) 1 else 0)
                o.u32(-1) // 2FA by kind: Mac and iPhone only
            }
        }
        1 -> {
            val host = i.str(); i.str(); val u = used()
            @Suppress("UNCHECKED_CAST")
            return Pair({ siteLogins(v, host, u) }) { r, o -> o.ids(r as List<Entry>) }
        }
        2 -> {
            val folder = i.str(); val q = i.str(); val extra = i.list { i.str() }.toSet()
            val from = i.str(); val to = i.str(); val parent = i.str(); val name = i.str()
            val some = i.u8() == 1; val same = i.str()
            return Pair({
                val all = FileTree.folders(v, extra)
                listOf(all, FileTree.subfolders(folder, all), FileTree.filesIn(folder, v), FileTree.count(folder, v), FileTree.search(v, q),
                    FileTree.moveTargets(all), FileTree.movedFiles(v, from, to), FileTree.named(parent, name, all, if (some) same else null))
            }) { x, o ->
                @Suppress("UNCHECKED_CAST")
                val r = x as List<Any?>
                @Suppress("UNCHECKED_CAST")
                run {
                    o.list((r[0] as Set<String>).sortedWith { a, b -> java.util.Arrays.compareUnsigned(a.toByteArray(), b.toByteArray()) }) { o.str(it) }
                    o.list(r[1] as List<String>) { o.str(it) }
                    o.ids(r[2] as List<Entry>); o.u32(r[3] as Int); o.ids(r[4] as List<Entry>)
                    o.list(r[5] as List<String>) { o.str(it) }
                    val byId = v.associateBy { it.id }
                    o.list(r[6] as List<Entry>) { o.u32(at.getValue(byId.getValue(it.id))); o.str(FileTree.folder(it)!!) }
                    o.u8(if (r[7] != null) 1 else 0); o.str(r[7] as String? ?: "")
                }
            }
        }
        3 -> {
            val u = used(); val id = i.str(); val t = i.u64(); val other = used()
            return Pair({ Triple(noting(u, id, t), mergeRecent(u, other), byRecent(v, u)) }) { r, o ->
                @Suppress("UNCHECKED_CAST")
                r as Triple<Map<String, Long>, Map<String, Long>, List<Entry>>
                o.used(r.first); o.used(r.second); o.ids(r.third)
            }
        }
        else -> {
            val title = i.str(); val file = i.str(); val size = i.u64(); i.str() // the decimal mark: the app asks its language
            return Pair({ listOf(letterOf(title), fileType(file), fileSize(size), Sites.fold(title), Sites.trim(title)) }) { x, o ->
                @Suppress("UNCHECKED_CAST")
                val r = x as List<String>
                o.u8(r[0].single().code); r.drop(1).forEach(o::str)
            }
        }
    }
}

fun main() {
    val i = In(File(System.getenv("VB_IN")).readBytes())
    val time = System.getenv("VB_TIME").orEmpty().split(' ').filter { it.isNotEmpty() }.map { it.toInt() }
    val all = Out()
    var v = emptyList<Entry>()
    var at: Map<Entry, Int> = emptyMap()
    repeat(i.u32()) {
        val op = i.u8()
        if (i.u8() == 1) {
            val vi = In(i.bytes())
            v = vi.list { entry(vi) }
            at = java.util.IdentityHashMap<Entry, Int>().also { m -> v.forEachIndexed { n, e -> m[e] = n } }
        }
        val (ask, write) = question(op, v, at, In(i.bytes()))
        val o = Out()
        if (time.isEmpty()) { o.u8(1); write(ask(), o) }
        else {
            repeat(time[0]) { ask() }
            val ns = LongArray(time[1]) { val t = System.nanoTime(); val r = ask(); val d = System.nanoTime() - t; if (r.hashCode() == 42) print(""); d }
            ns.sort()
            o.u64(ns[ns.size / 2]); o.u64(ns[0])
        }
        all.bytes(o.done())
    }
    File(System.getenv("VB_OUT")).writeBytes(all.done())
}
