// Stand-in for the UniFFI bindings: `normalizeHost` alone, which is all the
// site functions call. It is vulti-core's own at the apps' commit, by a plain
// C call (../src/core_c.rs).
package uniffi.vulti_ffi

import com.sun.jna.Native

class VultiException(message: String) : Exception(message)

object Core {
    @JvmStatic external fun vb_sites_normalize_host(a: ByteArray, an: Long, out: ByteArray, cap: Long): Int
    init { Native.register(Core::class.java, System.getenv("VB_SITES_CORE") ?: error("VB_SITES_CORE: the harness's cdylib")) }
}

fun normalizeHost(host: String): String {
    val a = host.toByteArray()
    val out = ByteArray(256) // a host is 253 bytes at most
    val n = Core.vb_sites_normalize_host(a, a.size.toLong(), out, out.size.toLong())
    if (n < 0) throw VultiException("bad host")
    return String(out, 0, n, Charsets.UTF_8)
}
