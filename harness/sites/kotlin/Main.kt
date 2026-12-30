// The Kotlin runner: the engine's site functions, as shipped, over a file of
// texts. Formats: ../src/lib.rs.
import com.vulti.engine.*
import java.io.BufferedOutputStream
import java.io.File
import java.nio.ByteBuffer
import java.nio.ByteOrder

fun main(args: Array<String>) {
    val b = ByteBuffer.wrap(File(args[0]).readBytes()).order(ByteOrder.LITTLE_ENDIAN)
    BufferedOutputStream(File(args[1]).outputStream(), 1 shl 20).use { o ->
        fun u32(v: Int) { for (s in 0..24 step 8) o.write(v ushr s) }
        fun put(v: String?) { if (v == null) u32(-1) else { val x = v.toByteArray(); u32(x.size); o.write(x) } }
        while (b.hasRemaining()) {
            val s = ByteArray(b.getInt()).also { b.get(it) }.toString(Charsets.UTF_8)
            put(Sites.clean(s))
            put(siteToHost(s))
            put(siteToHost(s)?.let { siteKey(it) })
            put(withoutWww(Sites.clean(s)))
            put(siteToHost(s)?.let { withoutWww(it) })
            put(siteKey(s))
            put(shownSite(s))
            put(rootName(s))
            put(rootSiteKey(s))
            put(getQuery(s))
            put(sharedAddress(s))
            put(fullSite(s))
            put(Sites.trim(s))
            put(Sites.lower(s))
            put(Sites.fold(s))
        }
    }
}
