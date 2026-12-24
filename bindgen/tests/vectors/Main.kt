// The twin of main.swift: the golden vectors through the generated Kotlin.
// `vbAnswer` (vbgen answers --lang kotlin) is every function of the schemas.
// MainKt <cases.tsv> [symbol=known ...]; see check-vectors.sh.
package com.vulti.blood

import kotlin.system.exitProcess

class NotExpressible : Exception()

fun hex(s: String) = ByteArray(s.length / 2) { (Character.digit(s[it * 2], 16) shl 4 or Character.digit(s[it * 2 + 1], 16)).toByte() }

internal fun <T> parse(b: ByteArray, read: (VbReader) -> T): T {
    val d = vbAllocate(b.size)
    d.put(b)
    d.clear()
    try {
        val r = VbReader(d, b.size)
        return read(r).also { r.finish() }
    } catch (e: VbMalformed) {
        throw NotExpressible()
    }
}

fun text(b: ByteArray): String = parse(b) { it.restString() }

fun scalarU64(s: String): ULong = s.toULongOrNull() ?: throw NotExpressible()
fun scalarU8(s: String): UByte = scalarU64(s).let { if (it > 255u) throw NotExpressible() else it.toUByte() }
fun scalarU32(s: String): UInt = scalarU64(s).let { if (it > UInt.MAX_VALUE) throw NotExpressible() else it.toUInt() }
fun scalarF64(s: String): Double = Double.fromBits(scalarU64(s).toLong())
fun scalarF32(s: String): Float = Float.fromBits(scalarU32(s).toInt())
fun scalarBool(s: String): Boolean = when (s) { "0" -> false; "1" -> true; else -> throw NotExpressible() }

class Count { var right = 0; var wrong = 0; var none = 0; var lost = 0; var skipped = 0 }

fun main(args: Array<String>) {
    // Cases that have a result though the types cannot say their input, and
    // why. Exactly this many: one more is a schema that has fallen behind.
    val unsaid = args.drop(1).associate { it.substringBefore('=') to it.substringAfter('=').toInt() }
    val counts = sortedMapOf<String, Count>()
    var said = 0
    fun wrong(symbol: String, line: Int, what: String) {
        counts.getOrPut(symbol, ::Count).wrong++
        // Never the bytes: a case may look like a secret.
        if (++said <= 20) println("FAIL $symbol, case $line: $what")
    }
    java.io.File(args[0]).useLines { lines ->
        lines.forEachIndexed { i, line ->
            val f = line.split("\t")
            val want = if (f.last() == "-") null else hex(f.last())
            val c = counts.getOrPut(f[0], ::Count)
            try {
                val got = try { vbAnswer(f[0], f.subList(1, f.size - 1)) } catch (e: VbNoResult) { null }
                if (got contentEquals want) {
                    c.right++
                    if (want == null) c.none++
                } else if (got != null && want != null) {
                    val at = got.indices.firstOrNull { it >= want.size || got[it] != want[it] } ?: got.size
                    wrong(f[0], i + 1, "${got.size} bytes, not ${want.size}, apart from byte $at")
                } else wrong(f[0], i + 1, if (got == null) "no result, where there is one" else "a result, where there is none")
            } catch (e: NotExpressible) {
                if (want == null) c.skipped++ else c.lost++
            } catch (e: Exception) {
                wrong(f[0], i + 1, "$e")
            }
        }
    }
    var bad = counts.values.sumOf { it.wrong }
    for (s in vbSymbols.sorted()) {
        val known = unsaid[s] ?: 0
        val c = counts[s] ?: Count()
        if (known < 0) {
            print("  $s: no vectors")
            if (s in counts) { print("; FAIL but it has some"); bad++ }
            println()
            continue
        }
        var line = "  $s: ${c.right} right (${c.none} with no result), ${c.skipped} bad inputs the types refuse"
        if (c.wrong > 0) line += ", ${c.wrong} WRONG"
        if (c.lost != known) {
            line += "; FAIL ${c.lost} with a result ($known known) whose input the schema does not take"
            bad++
        } else if (known > 0) line += ", $known known ones with a result"
        if (c.right == 0) { line += "; FAIL no case ran"; bad++ }
        println(line)
    }
    for (s in counts.keys) if (s !in vbSymbols) { println("  $s: FAIL not in a schema"); bad++ }
    println(if (bad == 0) "kotlin vectors: ${counts.values.sumOf { it.right }} cases of ${counts.size} functions, all right" else "kotlin vectors: FAILED")
    exitProcess(if (bad == 0) 0 else 1)
}
