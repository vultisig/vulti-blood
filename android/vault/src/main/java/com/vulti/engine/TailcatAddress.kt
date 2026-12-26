// What a tailcat address must be before it is given to tailcat
// (APP-PROTOCOL.md "Over tailcat", **What is dialed**). An address comes from
// a scanned code or another device and names, in full, the relay to connect
// to; tailcat takes it at its word. Here it is read as tailcat reads it (its
// wire.go, v0.8.0) and refused unless it is one a device's server could have
// made: nothing in it may loosen the check of the relay's certificate, and
// every relay must be one the app itself would use.
//
// Only a dial asks. An address is kept and passed on as it came
// ([Tailcat.parse]), so nothing stored is ever dropped for this.
package com.vulti.engine

import java.util.Base64

internal object TailcatAddress {
    private const val MAX_CHARS = 600
    private const val MAX_DEPTH = 4

    private class Refused : Exception() {
        override fun fillInStackTrace(): Throwable = this
    }

    /** Whether [address] may be dialed; [known] says of a relay's host name (lower case) whether the app would use it. */
    fun allowed(address: String, known: (String) -> Boolean): Boolean = hosts(address)?.all(known) ?: false

    /** The host names (lower case) of the relays in [address]; null when it is not one a device's server makes. */
    fun hosts(address: String): List<String>? {
        if (address.length !in 3..MAX_CHARS || !address.startsWith("tc")) return null
        val text = address.substring(2)
        val bytes = try { Base64.getUrlDecoder().decode(text) } catch (_: IllegalArgumentException) { return null }
        try {
            // One way to write the same bytes: no padding, no bits left over.
            if (Base64.getUrlEncoder().withoutPadding().encodeToString(bytes) != text) return null
            val r = Reader(bytes)
            val hosts = r.address()
            return hosts.takeIf { r.at == bytes.size }
        } catch (_: Refused) {
            return null
        } finally {
            bytes.fill(0) // it holds the pre-shared key
        }
    }

    /** Reads the CBOR: definite lengths and no tags, as tailcat writes it. */
    private class Reader(private val b: ByteArray) {
        var at = 0

        private fun byte(): Int = if (at < b.size) b[at++].toInt() and 0xff else throw Refused()

        /** An item's kind (the major type) and its number. */
        private fun head(): Pair<Int, Long> {
            val first = byte()
            val low = first and 0x1f
            if (low < 24) return (first shr 5) to low.toLong()
            if (low > 27) throw Refused()
            var n = 0L
            repeat(1 shl (low - 24)) { n = (n shl 8) or byte().toLong() }
            if (n < 0) throw Refused()
            return (first shr 5) to n
        }

        private fun count(kind: Int): Int {
            val (k, n) = head()
            // Every item takes a byte at least.
            if (k != kind || n > b.size - at) throw Refused()
            return n.toInt()
        }

        private fun text(): String {
            val n = count(3)
            val s = try {
                Charsets.UTF_8.newDecoder().decode(java.nio.ByteBuffer.wrap(b, at, n)).toString()
            } catch (_: java.nio.charset.CharacterCodingException) { throw Refused() }
            at += n
            return s
        }

        /** A key: 32 bytes, not all zero. */
        private fun key() {
            if (count(2) != 32) throw Refused()
            var any = 0
            repeat(32) { any = any or byte() }
            if (any == 0) throw Refused()
        }

        private fun int(range: IntRange) {
            val (k, n) = head()
            val v = when (k) { 0 -> n; 1 -> -1 - n; else -> throw Refused() }
            if (v < range.first || v > range.last) throw Refused()
        }

        /**
         * A map with text keys, none twice. [field] reads the value of a key
         * it knows, else gives false. tailcat passes over a key it does not
         * know (the iroh address is under one), but takes one that differs
         * from its own only in case; all of its own are one character, so any
         * other such key is refused.
         */
        private fun map(field: (String) -> Boolean): Set<String> {
            val seen = HashSet<String>()
            repeat(count(5)) {
                val key = text()
                if (!seen.add(key)) throw Refused()
                if (!field(key)) {
                    if (key.length < 2 || key.any { it !in ' '..'~' }) throw Refused()
                    skip(0)
                }
            }
            return seen
        }

        private fun skip(depth: Int) {
            if (depth > MAX_DEPTH) throw Refused()
            val start = at
            val (k, n) = head()
            when (k) {
                0, 1 -> Unit
                2 -> { at = start; val size = count(2); at += size }
                3 -> { at = start; text() }
                4 -> { at = start; repeat(count(4)) { skip(depth + 1) } }
                5 -> { at = start; repeat(count(5)) { text(); skip(depth + 1) } }
                7 -> if (n !in 20..22) throw Refused() // false, true, null
                else -> throw Refused()
            }
        }

        /**
         * The server's two public keys, the pre-shared key and one relay
         * region. Not taken: the other handshake (`y`) and a region by its
         * number alone (`i`), which no app's server gives out.
         */
        fun address(): List<String> {
            val hosts = ArrayList<String>()
            val keys = map { key ->
                when (key) {
                    "p", "k", "q" -> { key(); true }
                    "r" -> { if (count(4) != 1) throw Refused(); region(hosts); true }
                    else -> false
                }
            }
            if (!keys.containsAll(listOf("p", "k", "q", "r"))) throw Refused()
            return hosts
        }

        private fun region(hosts: MutableList<String>) {
            map { key ->
                if (key == "N") { val n = count(4); repeat(n) { hosts.add(node()) }; true } else false
            }
            if (hosts.isEmpty()) throw Refused()
        }

        /**
         * A relay; its host name. Not taken: `x`, which turns the check of the
         * relay's certificate off, and `t`, which has another certificate
         * than the host's accepted.
         */
        private fun node(): String {
            var host: String? = null
            map { key ->
                when (key) {
                    "h" -> { host = text().also { if (!HOST.matches(it) || it.length > 253) throw Refused() }.lowercase(java.util.Locale.ROOT); true }
                    "4" -> { if (!V4.matches(text())) throw Refused(); true }
                    "6" -> { if (!V6.matches(text())) throw Refused(); true }
                    "s" -> { int(-1..65_535); true }
                    "d" -> { int(0..65_535); true }
                    else -> false
                }
            }
            return host ?: throw Refused()
        }
    }

    private val HOST = Regex("[A-Za-z0-9-]{1,63}(\\.[A-Za-z0-9-]{1,63})+")
    /** An address as text, or `none` (tailcat then leaves that kind out). */
    private val V4 = Regex("none|[0-9]{1,3}(\\.[0-9]{1,3}){3}")
    private val V6 = Regex("none|[0-9A-Fa-f:.]{2,45}")
}
