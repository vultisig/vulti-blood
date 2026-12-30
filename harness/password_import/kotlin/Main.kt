// The Kotlin reference runner: PasswordImport.kt over a file of framed cases
// (the formats: ../src/lib.rs).
//   run CASES ANSWERS     every case's answer
//   bench CASES WARM RUNS the first case's plan() timed, then 5,000 new ids
//                         alone: median and fastest of each, ns
import com.vulti.engine.ImportException
import com.vulti.engine.PasswordImport
import java.io.ByteArrayOutputStream
import java.io.File
import java.nio.ByteBuffer
import java.nio.ByteOrder
import uniffi.vulti_ffi.Entry
import uniffi.vulti_ffi.Totp

class In(bytes: ByteArray) {
    private val b = ByteBuffer.wrap(bytes).order(ByteOrder.LITTLE_ENDIAN)
    fun u8() = b.get().toInt()
    fun u32() = b.getInt()
    fun bytes() = ByteArray(u32()).also { b.get(it) }
    fun str() = bytes().toString(Charsets.UTF_8)
    fun entries() = List(u32()) { i ->
        val (host, username, password, notes) = List(4) { str() }
        val secret = if (u8() == 1) str() else null
        val file = u8() == 1
        val deleted = u8() == 1
        Entry("e$i", host, username, password, notes, true, 1uL, 1uL, deleted, file = if (file) "file" else null,
            totp = secret?.let { Totp(it, "", "", 6, 30, 0) })
    }
}

class Out {
    val o = ByteArrayOutputStream()
    fun u8(v: Int) { o.write(v) }
    fun u32(v: Int) { for (s in 0..24 step 8) o.write(v ushr s) }
    fun bytes(v: ByteArray) { u32(v.size); o.write(v) }
    fun str(v: String) = bytes(v.toByteArray(Charsets.UTF_8))
}

class Case(val data: ByteArray, val existing: List<Entry>, val later: List<Entry>)

const val NOW = 1000L

fun answer(c: Case): Pair<ByteArray, List<String?>> {
    val o = Out()
    val p = try {
        PasswordImport.plan(c.data, c.existing, NOW)
    } catch (e: ImportException) {
        o.u8(when (e) {
            ImportException.notText -> 2
            ImportException.noColumns -> 3
            ImportException.empty -> 4
            ImportException.tooLarge -> 5
            else -> error("another ImportException")
        })
        return Pair(o.o.toByteArray(), emptyList())
    }
    o.u8(1); o.u32(p.duplicates); o.u32(p.unusable); o.u32(p.repeated); o.u8(if (p.noPasswords) 1 else 0)
    o.u32(p.entries.size)
    for (e in p.entries) {
        check(e.createdAt == NOW.toULong() && e.updatedAt == NOW.toULong() && !e.deleted && e.file == null && e.id.length == 32)
        o.str(e.host); o.str(e.username); o.str(e.password); o.str(e.notes)
        o.u8(if (e.quick) 1 else 0)
        val t = e.totp
        o.u8(if (t == null) 0 else 1)
        if (t != null) { o.str(t.secret); o.str(t.issuer); o.str(t.account); o.u32(t.digits); o.u32(t.period); o.u32(t.algorithm) }
    }
    val fresh = PasswordImport.notIn(c.later, p.entries)
    val at = p.entries.withIndex().associate { it.value.id to it.index }
    o.u32(fresh.size)
    for (e in fresh) o.u32(at.getValue(e.id))
    return Pair(o.o.toByteArray(), p.entries.map { it.loginUrl })
}

fun main(args: Array<String>) {
    val f = In(File(args[1]).readBytes())
    val cases = List(f.u32()) { Case(f.bytes(), f.entries(), f.entries()) }
    when (args[0]) {
        "run" -> {
            val o = Out()
            o.u32(cases.size)
            for (c in cases) {
                val (a, pages) = answer(c)
                o.bytes(a)
                o.u32(pages.size)
                for (p in pages) { o.u8(if (p == null) 0 else 1); if (p != null) o.str(p) }
            }
            File(args[2]).writeBytes(o.o.toByteArray())
        }
        "bench" -> {
            val c = cases[0]
            var sink = 0
            repeat(args[2].toInt()) { sink += PasswordImport.plan(c.data, c.existing, NOW).entries.size }
            val t = LongArray(args[3].toInt()) {
                val a = System.nanoTime()
                sink += PasswordImport.plan(c.data, c.existing, NOW).entries.size
                System.nanoTime() - a
            }
            t.sort()
            val ids = LongArray(args[3].toInt()) {
                val a = System.nanoTime()
                repeat(5000) { sink += com.vulti.engine.newEntryId().length }
                System.nanoTime() - a
            }
            ids.sort()
            println("${t[t.size / 2]} ${t[0]} ${ids[ids.size / 2]} ${ids[0]} $sink")
        }
        else -> error("run or bench")
    }
}
