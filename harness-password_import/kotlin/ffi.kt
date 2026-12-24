// Stand-in for the UniFFI bindings (package uniffi.vulti_ffi): the few names
// PasswordImport.kt and ListModel.kt's site functions use. The functions call
// the real vulti-core at the pin, through JNA as UniFFI does, but with a
// plain C signature (../src/core_c.rs) in place of UniFFI's.
package uniffi.vulti_ffi

import com.sun.jna.Native
import java.nio.ByteBuffer
import java.nio.ByteOrder

class VultiException(message: String) : Exception(message)

/** The binding's Entry, in its order, up to the last field the import names. [file] is only null or not. */
data class Entry(
    var id: String, var host: String, var username: String, var password: String, var notes: String, var quick: Boolean,
    var createdAt: ULong, var updatedAt: ULong, var deleted: Boolean, var file: Any? = null, var totp: Totp? = null,
    var loginUrl: String? = null,
)

/** The binding's Totp without `piece`, `alone` and `fixed`, which no import sets; algorithm 0, 1, 2 for SHA-1, 256, 512. */
data class Totp(var secret: String, var issuer: String, var account: String, var digits: Int, var period: Int, var algorithm: Int)

object Core {
    @JvmStatic external fun vb_pi_normalize_host(a: ByteArray, an: Long, out: ByteArray, cap: Long): Int
    @JvmStatic external fun vb_pi_normalize_login_url(a: ByteArray, an: Long, b: ByteArray, bn: Long, out: ByteArray, cap: Long): Int
    @JvmStatic external fun vb_pi_parse_otpauth(a: ByteArray, an: Long, out: ByteArray, cap: Long): Int
    @JvmStatic external fun vb_pi_totp_from_secret(a: ByteArray, an: Long, b: ByteArray, bn: Long, c: ByteArray, cn: Long, out: ByteArray, cap: Long): Int

    init { Native.register(Core::class.java, System.getenv("VB_PI_CORE") ?: error("VB_PI_CORE: the harness's cdylib")) }

    inline fun call(what: String, f: (ByteArray) -> Int): ByteArray {
        var out = ByteArray(512)
        while (true) {
            val n = f(out)
            if (n > 0) return out.copyOf(n)
            if (n != -2) throw VultiException(what)
            out = ByteArray(out.size * 4)
        }
    }
}

fun normalizeHost(host: String): String {
    val a = host.toByteArray()
    return String(Core.call("bad host") { Core.vb_pi_normalize_host(a, a.size.toLong(), it, it.size.toLong()) }, Charsets.UTF_8)
}

/** null: nothing to store. */
fun normalizeLoginUrl(address: String, site: String): String? {
    val a = address.toByteArray(); val b = site.toByteArray()
    return try {
        String(Core.call("no page") { Core.vb_pi_normalize_login_url(a, a.size.toLong(), b, b.size.toLong(), it, it.size.toLong()) }, Charsets.UTF_8)
    } catch (e: VultiException) { null }
}

fun parseOtpauth(uri: String): Totp {
    val a = uri.toByteArray()
    return totp(Core.call("bad otpauth") { Core.vb_pi_parse_otpauth(a, a.size.toLong(), it, it.size.toLong()) })
}

fun totpFromSecret(secret: String, issuer: String, account: String): Totp {
    val a = secret.toByteArray(); val b = issuer.toByteArray(); val c = account.toByteArray()
    return totp(Core.call("bad otpauth") {
        Core.vb_pi_totp_from_secret(a, a.size.toLong(), b, b.size.toLong(), c, c.size.toLong(), it, it.size.toLong())
    })
}

private fun totp(frame: ByteArray): Totp {
    val b = ByteBuffer.wrap(frame).order(ByteOrder.LITTLE_ENDIAN)
    fun str() = ByteArray(b.getInt()).also { b.get(it) }.toString(Charsets.UTF_8)
    return Totp(str(), str(), str(), b.getInt(), b.getInt(), b.getInt())
}
