// What a released Kotlin app stores for a typed address: a new login's site
// from the form, an edited one's, and an imported one's.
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
            put(siteToHost(s)?.let { withoutWww(it) })
            put(siteToHost(s))
            put(withoutWww(Sites.clean(s)))
        }
    }
}
