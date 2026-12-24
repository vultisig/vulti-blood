// The runtime every generated Vb<Module>.kt shares (bindgen/README.md).
// Written by hand; `vbgen kotlin` copies it.
package com.vulti.blood

import java.nio.ByteBuffer
import java.nio.ByteOrder
import java.util.concurrent.atomic.AtomicInteger

/** Every way a call fails that is not the module's own error. */
sealed class VbException(message: String) : Exception(message)

/**
 * A call that trapped inside a Blood library: a failure of the port, never
 * an answer. [code] is `blood_last_trap_code()`; 0 when the call returned 0
 * and the library keeps no trap record (the Rust reference).
 */
class VbTrap(val function: String, val code: Int, val detail: String) :
    VbException("$function: trap $code ($detail)")

/** The seam's "none" where the schema does not allow for one: invalid input. */
class VbNoResult(val function: String) : VbException("$function: no result")

/** The result is not framed as the schema says. */
class VbMalformedResult(val function: String) : VbException("$function: malformed result")

/** The result is past [VbLibrary.MAX_CAPACITY]. */
class VbResultTooLarge(val function: String) : VbException("$function: result too large")

/** The reader ran off the frame, or met a value the schema does not have. */
internal class VbMalformed : Exception()

/**
 * How a module's C functions are reached. Each module has an interface of its
 * own on top of this, with its functions exactly as in C, and two backings:
 * JNA (Vb<Module>Jna.kt) and JNI (Vb<Module>Jni.kt with its C shim).
 */
internal interface VbNative {
    /** Whether the library keeps a trap record (it is a Blood library). */
    val reportsTraps: Boolean
    fun threadEnter(): Int
    fun trapCode(): Int
    fun trapMessage(): String?
}

/** One thread's output buffer, and the libraries whose runtime it entered. */
internal class VbThread {
    var buffer: ByteBuffer = allocate(VbLibrary.FIRST_CAPACITY)
    var entered = BooleanArray(8)

    fun resize(n: Int) {
        buffer = allocate(n)
    }

    companion object {
        private val local = object : ThreadLocal<VbThread>() {
            override fun initialValue() = VbThread()
        }
        val current: VbThread get() = local.get()!!

        private fun allocate(n: Int) = ByteBuffer.allocateDirect(n).order(ByteOrder.LITTLE_ENDIAN)
    }
}

private val ZEROS = ByteArray(4096)

internal fun vbWipe(b: ByteBuffer, n: Int) {
    b.clear()
    var left = n
    while (left > 0) {
        val k = minOf(left, ZEROS.size)
        b.put(ZEROS, 0, k)
        left -= k
    }
    b.clear()
}

/** The library behind one module's C functions. */
internal class VbLibrary<N : VbNative>(val module: String, private val default: () -> N) {
    val index = count.getAndIncrement()

    @Volatile private var chosen: N? = null

    /** The backing in use: the generated default unless one was set first. */
    var native: N
        get() = chosen ?: synchronized(this) { chosen ?: default().also { chosen = it } }
        set(v) {
            chosen = v
        }

    fun enter(t: VbThread, function: String, n: N) {
        if (t.entered.size <= index) t.entered = t.entered.copyOf(index * 2 + 1)
        if (n.reportsTraps) {
            val r = n.threadEnter()
            if (r != 0) throw VbTrap(function, r, "blood_thread_enter failed")
        }
        t.entered[index] = true
    }

    /**
     * One seam call: [body] with this thread's buffer, again with a bigger
     * one while it says VB_TOO_SMALL, then [read] on what it wrote. `null`
     * for VB_NONE. The buffer is wiped of the result. [body] and [read] must
     * not make a seam call themselves.
     */
    inline fun <R> call(function: String, body: (N, ByteBuffer, Long) -> Int, read: (VbReader) -> R): R? {
        val native = this.native
        val t = VbThread.current
        if (t.entered.size <= index || !t.entered[index]) enter(t, function, native)
        while (true) {
            val out = t.buffer
            val cap = out.capacity()
            val n = body(native, out, cap.toLong())
            val code = if (native.reportsTraps) native.trapCode() else 0
            if (n == 0 || code != 0) {
                vbWipe(out, cap)
                throw VbTrap(function, code, if (code == 0) "the call returned 0" else native.trapMessage() ?: "")
            }
            if (n > 0) {
                if (n > cap) throw VbMalformedResult(function)
                try {
                    val r = VbReader(out, n)
                    val v = read(r)
                    r.finish()
                    return v
                } catch (e: VbMalformed) {
                    throw VbMalformedResult(function)
                } finally {
                    vbWipe(out, n)
                    if (cap > KEPT_CAPACITY) t.resize(FIRST_CAPACITY)
                }
            }
            if (n == -1) return null
            if (n != -2) throw VbMalformedResult(function)
            if (cap >= MAX_CAPACITY) throw VbResultTooLarge(function)
            t.resize(cap * 2)
        }
    }

    /** [call] where VB_NONE is an error. */
    inline fun <R : Any> require(function: String, body: (N, ByteBuffer, Long) -> Int, read: (VbReader) -> R): R =
        call(function, body, read) ?: throw VbNoResult(function)

    /** [require] for a result that can itself be null. */
    inline fun <R> requireNullable(function: String, body: (N, ByteBuffer, Long) -> Int, read: (VbReader) -> R): R {
        var some = false
        val r = call(function, body) { read(it).also { some = true } }
        if (!some) throw VbNoResult(function)
        @Suppress("UNCHECKED_CAST")
        return r as R
    }

    companion object {
        /** A thread's output buffer at first; it doubles on VB_TOO_SMALL. */
        const val FIRST_CAPACITY = 64 * 1024
        /** Past this a callee that keeps asking for more is wrong. */
        const val MAX_CAPACITY = 1 shl 30
        /** A buffer that grew past this is given back after the call. */
        const val KEPT_CAPACITY = 4 shl 20
        private val count = AtomicInteger()
    }
}

/**
 * Writes the seam's framing: the twin of vb-kit's `Frame`. The bytes are the
 * first [size] of [array]. [wipe] it after the call.
 */
internal class VbFrame(capacity: Int = 256) {
    var array = ByteArray(capacity)
        private set
    var size = 0
        private set
    val len: Long get() = size.toLong()

    fun wipe() = array.fill(0)

    fun toByteArray(): ByteArray = array.copyOf(size)

    private fun room(n: Int): Int {
        if (array.size - size < n) {
            val bigger = array.copyOf(maxOf(array.size * 2, Math.addExact(size, n)))
            array.fill(0)
            array = bigger
        }
        return size.also { size += n }
    }

    private fun raw(v: ByteArray) {
        val at = room(v.size)
        v.copyInto(array, at)
    }

    private fun int(v: Int) {
        val at = room(4)
        for (i in 0 until 4) array[at + i] = (v ushr (8 * i)).toByte()
    }

    private fun long(v: Long) {
        val at = room(8)
        for (i in 0 until 8) array[at + i] = (v ushr (8 * i)).toByte()
    }

    fun u8(v: UByte) {
        val at = room(1)
        array[at] = v.toByte()
    }

    fun u32(v: UInt) = int(v.toInt())
    fun u64(v: ULong) = long(v.toLong())
    fun bool(v: Boolean) = u8(if (v) 1u else 0u)
    fun f32(v: Float) = int(v.toRawBits())
    fun f64(v: Double) = long(v.toRawBits())

    fun bytes(v: ByteArray) {
        int(v.size)
        raw(v)
    }

    fun string(v: String) {
        val b = vbUtf8(v)
        bytes(b)
        b.fill(0)
    }

    fun restBytes(v: ByteArray) = raw(v)

    fun restString(v: String) {
        val b = vbUtf8(v)
        raw(b)
        b.fill(0)
    }

    inline fun <T> list(v: List<T>, item: (T) -> Unit) {
        u32(v.size.toUInt())
        for (x in v) item(x)
    }

    inline fun <T : Any> optional(v: T?, item: (T) -> Unit) {
        bool(v != null)
        if (v != null) item(v)
    }
}

/** A string's UTF-8; one that has none (a lone surrogate) throws. */
internal fun vbUtf8(s: String): ByteArray = s.encodeToByteArray(throwOnInvalidSequence = true)

/** Reads what [VbFrame] wrote: the twin of vb-kit's `Reader`. */
internal class VbReader(private val src: ByteBuffer, private val end: Int) {
    private var at = 0

    val remaining: Int get() = end - at

    fun finish() {
        if (remaining != 0) throw VbMalformed()
    }

    private fun take(n: Int): Int {
        if (n < 0 || n > remaining) throw VbMalformed()
        return at.also { at += n }
    }

    private fun raw(n: Int): ByteArray {
        val from = take(n)
        val b = ByteArray(n)
        src.position(from)
        src.get(b)
        src.clear()
        return b
    }

    fun u8(): UByte = src.get(take(1)).toUByte()
    fun u32(): UInt = src.getInt(take(4)).toUInt()
    fun u64(): ULong = src.getLong(take(8)).toULong()
    fun f32(): Float = Float.fromBits(src.getInt(take(4)))
    fun f64(): Double = Double.fromBits(src.getLong(take(8)))

    fun bool(): Boolean = when (u8().toInt()) {
        0 -> false
        1 -> true
        else -> throw VbMalformed()
    }

    private fun text(b: ByteArray): String =
        try {
            b.decodeToString(throwOnInvalidSequence = true)
        } catch (e: java.nio.charset.CharacterCodingException) {
            throw VbMalformed()
        } finally {
            b.fill(0)
        }

    // A length past Int.MAX_VALUE is negative here, and `take` refuses it.
    fun bytes(): ByteArray = raw(u32().toInt())
    fun string(): String = text(bytes())
    fun restBytes(): ByteArray = raw(remaining)
    fun restString(): String = text(restBytes())

    inline fun <T> list(item: () -> T): List<T> {
        val n = u32()
        // An item is at least one byte: a wrong count must not allocate.
        if (n > remaining.toUInt()) throw VbMalformed()
        val v = ArrayList<T>(n.toInt())
        repeat(n.toInt()) { v.add(item()) }
        return v
    }

    inline fun <T : Any> optional(item: () -> T): T? = if (bool()) item() else null

    /** An optional whose value is there (as zero) even for none. */
    inline fun <T : Any> optionalFixed(item: () -> T): T? {
        val some = bool()
        val v = item()
        return if (some) v else null
    }
}
