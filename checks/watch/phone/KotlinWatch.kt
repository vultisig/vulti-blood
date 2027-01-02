// The released Android watch's engine (CosignWatch.kt and what it needs, as they are) as a program: its link's messages go over stdin and stdout, each with its
// length before it (4 bytes, big endian). What a test wants to know besides is a message of kind 200: "asked", "joined", "store ID EPOCH".
import com.vulti.engine.*
import java.io.DataInputStream
import java.io.DataOutputStream

fun main() {
    val to = DataOutputStream(java.io.FileOutputStream(java.io.FileDescriptor.out).buffered()); val from = DataInputStream(System.`in`.buffered())
    fun put(m: ByteArray) = synchronized(to) { to.writeInt(m.size); to.write(m); to.flush() }
    fun say(t: String) = put(byteArrayOf(200.toByte()) + t.toByteArray())
    val link = WatchLink(object : MessageLink { override val maxMessage = 1500; override fun send(message: ByteArray) = put(message) })
    val me = SoftwareIdentity(); val store = CosignerStore(Kept())
    val near = object : NearRadio { override fun ranging(): NearRanging? = null; override fun hears(token: ByteArray, ms: Long) = true }
    val watch = CosignWatch(link, { me }, store, near, object : CosignWatch.Hooks {
        override fun ask(host: String): String { say("asked"); return "Al's watch" }
        override fun joined(error: Throwable?) { say("joined " + (error?.message ?: "")) }
        override fun changed() { store.all().firstOrNull()?.let { say("store ${it.id} ${it.epoch}") } }
        override fun event(e: CosignerServe.Event) { say("event " + if (e is CosignerServe.Event.Refused) e.reason else "ok") }
        override val foreground get() = true
    })
    link.here()
    while (true) {
        val m = try { ByteArray(from.readInt()).also { from.readFully(it) } } catch (e: java.io.EOFException) { break }
        if (m[0] == 201.toByte()) { store.all().firstOrNull()?.let { watch.stop(it.vaultKey) }; say("stopped") } else if (m[0] == 200.toByte()) { store.all().firstOrNull()?.let { say("store ${it.id} ${it.epoch}") } ?: say("store none") } else link.received(m)
    }
    watch.close()
}

/// As the tests of 26.9 keep them.
private class Kept : CosignerSecrets {
    val kept = java.util.concurrent.ConcurrentHashMap<String, ByteArray>()
    @Volatile var locked = false
    override fun accounts() = kept.keys.toList()
    override fun get(account: String) = if (locked) null else kept[account]
    override fun set(account: String, bytes: ByteArray) { if (locked) error("locked"); kept[account] = bytes }
    override fun delete(account: String) { kept.remove(account) }
}
