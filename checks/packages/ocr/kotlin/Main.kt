// Reads cases (little-endian) and writes what the app's own code answers.
//   lines ASSETS FILE...      the lines of each photo (w, h, then RGBA)
//   parts FILE OUT            random cases for the parts between the networks
package com.vulti.app

import android.content.Context
import android.graphics.Bitmap
import java.io.DataOutputStream
import java.io.File
import java.nio.ByteBuffer
import java.nio.ByteOrder

/** The app's decodes a JPEG and turns it, both Android's work: here the pixels come as they are. */
object CardOcr {
    fun decode(raw: ByteArray, side: Int): Bitmap? {
        val b = ByteBuffer.wrap(raw).order(ByteOrder.LITTLE_ENDIAN)
        val w = b.int; val h = b.int
        require(maxOf(w, h) <= side)
        val px = IntArray(w * h) { val r = b.get().toInt() and 255; val g = b.get().toInt() and 255; val u = b.get().toInt() and 255; b.get(); (255 shl 24) or (r shl 16) or (g shl 8) or u }
        return Bitmap(w, h, px)
    }
    fun upright(b: Bitmap, rotation: Int): Bitmap { require(rotation == 0); return b }
}

fun main(a: Array<String>) {
    if (a[0] == "lines") {
        val context = Context(File(a[1]))
        for (f in a.drop(2)) {
            val lines = PaddleOcr.lines(context, File(f).readBytes(), 0)
            File("$f.kotlin").writeText(lines.joinToString("\n"))
        }
        ai.onnxruntime.endServe()
        return
    }
    val b = ByteBuffer.wrap(File(a[1]).readBytes()).order(ByteOrder.LITTLE_ENDIAN)
    fun floats(n: Int) = FloatArray(n) { b.float }
    fun text() = ByteArray(b.int).also { b.get(it) }.toString(Charsets.UTF_8)
    DataOutputStream(File(a[2]).outputStream().buffered()).use { o ->
        fun put(s: String) { val x = s.toByteArray(); o.writeInt(x.size); o.write(x) }
        while (b.hasRemaining()) when (b.int) {
            0 -> { val w = b.int; val h = b.int; val r = PaddleOcr.textBoxes(floats(w * h), w, h); o.writeInt(r.size); r.forEach { o.writeFloat(it.x1); o.writeFloat(it.y1); o.writeFloat(it.x2); o.writeFloat(it.y2) } }
            1 -> { val t = b.int; val c = b.int; val p = floats(t * c); val chars = text().split("\n"); val (s, f) = PaddleOcr.ctcDecode(p, t, c, chars); put(s); o.writeFloat(f) }
            2 -> { val n = b.int; val ws = List(n) { PaddleOcr.Word(b.float, b.float, b.float, text()) }; put(PaddleOcr.groupLines(ws).joinToString("\n")) }
        }
    }
}
