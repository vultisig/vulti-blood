// The original's answers: the app's own Pdf417.kt and QrCodes.kt over
// ZXing's jar, and the three short calls of QrScanner.kt, Gallery.kt and
// PictureCodec.kt, whose files need Android.
//   make SEED COUNT OUT     codes to draw: modules by ZXing's own writers
//   read LIST OUT           what each picture says, by each of the six calls
//   time LIST               nanoseconds of the same, after warming up
//   draw FILE OUT           the codes for some texts; drawtime: nanoseconds
//   data FILE OUT           random data for the readers behind the pictures
package com.vulti.checks

import com.google.zxing.*
import com.google.zxing.common.*
import com.google.zxing.common.reedsolomon.*
import com.google.zxing.qrcode.QRCodeWriter
import com.google.zxing.qrcode.decoder.ErrorCorrectionLevel
import com.google.zxing.pdf417.PDF417Writer
import com.google.zxing.pdf417.encoder.Compaction
import com.google.zxing.pdf417.encoder.Dimensions
import com.google.zxing.pdf417.decoder.pdfText
import com.google.zxing.qrcode.decoder.qrText
import com.vulti.app.Pdf417
import com.vulti.desktop.core.QrCodes
import java.awt.image.BufferedImage
import java.io.DataOutputStream
import java.io.File
import java.nio.ByteBuffer
import java.nio.ByteOrder
import java.util.Random

class Pic(val w: Int, val h: Int, val grey: ByteArray, val argb: IntArray)

fun load(f: String): Pic {
    val b = ByteBuffer.wrap(File(f).readBytes()).order(ByteOrder.LITTLE_ENDIAN)
    val w = b.int; val h = b.int; val n = w * h
    val px = IntArray(n) { val r = b.get().toInt() and 255; val g = b.get().toInt() and 255; val u = b.get().toInt() and 255; b.get(); (255 shl 24) or (r shl 16) or (g shl 8) or u }
    return Pic(w, h, ByteArray(n) { (px[it] shr 8).toByte() }, px)
}

val harder = mapOf(DecodeHintType.POSSIBLE_FORMATS to listOf(BarcodeFormat.QR_CODE), DecodeHintType.TRY_HARDER to true)
val camera = MultiFormatReader().apply { setHints(harder) }

/** The last picture's code was of a kind the port does not read. */
var other = false

fun read(kind: Int, p: Pic): String? = when (kind) {
    0 -> try { camera.decodeWithState(BinaryBitmap(HybridBinarizer(PlanarYUVLuminanceSource(p.grey, p.w, p.h, 0, 0, p.w, p.h, false)))).text } catch (e: Exception) { null } finally { camera.reset() }
    1 -> try {
        val source = RGBLuminanceSource(p.w, p.h, p.argb)
        val reader = MultiFormatReader().apply { setHints(harder) }
        val got = try { reader.decode(BinaryBitmap(HybridBinarizer(source))) } catch (e: Exception) { reader.decode(BinaryBitmap(GlobalHistogramBinarizer(source))) }
        other = got.barcodeFormat != BarcodeFormat.QR_CODE && got.barcodeFormat != BarcodeFormat.PDF_417
        got.text
    } catch (e: Exception) { null }
    2 -> try { QrCodes.decode(image(p)) } catch (e: Exception) { null }
    3 -> try { QrCodes.decodeAll(image(p)).joinToString("") { it + "\n" } } catch (e: Exception) { "" }
    5 -> try { MultiFormatReader().decode(BinaryBitmap(HybridBinarizer(RGBLuminanceSource(p.w, p.h, p.argb))), harder).text } catch (e: Exception) { null }
    else -> try { Pdf417.decode(p.argb, p.w, p.h) } catch (e: Exception) { null }
}

fun image(p: Pic) = BufferedImage(p.w, p.h, BufferedImage.TYPE_INT_RGB).also { it.setRGB(0, 0, p.w, p.h, p.argb, 0, p.w) }

fun text(r: Random): String {
    fun some(n: Int, of: String) = String(CharArray(n) { of[r.nextInt(of.length)] })
    val n = 1 + when (r.nextInt(4)) { 0 -> r.nextInt(12); 1 -> r.nextInt(60); 2 -> r.nextInt(200); else -> r.nextInt(500) }
    return when (r.nextInt(9)) {
        0 -> some(n, "0123456789"); 1 -> "HTTPS://VULTI.ORG/C#" + some(n, "0123456789ABCDEF"); 2 -> "otpauth://totp/Made:up?secret=" + some(32, "ABCDEFGHIJKLMNOPQRSTUVWXYZ234567")
        3 -> "WIFI:T:WPA;S:" + some(8, "abcdeéüñ漢字カナ ") + ";P:" + some(12, "abc123!%&") + ";;"; 4 -> some(n / 3 + 1, "日本語漢字かなカナ、。"); 5 -> some(n, "éàüöñçßÀ¡¿ abc")
        6 -> some(n, "0123456789ABCDEFGHIJKLMNOPQRSTUVWXYZ \$%*+-./:"); 7 -> some(n, "абвгд ελ😀x€"); else -> some(n, "abcdefghijklmnopqrstuvwxyz ,.;0123456789AZ\n")
    }
}

fun licence(r: Random): String {
    fun w(n: Int) = String(CharArray(n) { 'A' + r.nextInt(26) })
    fun d(n: Int) = String(CharArray(n) { '0' + r.nextInt(10) })
    return "@\n\u001e\rANSI 636${d(3)}080002DL00410278ZC03190008DLDAQ${w(1)}${d(8)}\nDCS${w(3 + r.nextInt(9))}\nDAC${w(3 + r.nextInt(7))}\nDBB${d(8)}\nDBA${d(8)}\nDAG${d(3)} ${w(6)} ST\nDAI${w(7)}\nDAJ${w(2)}\nDAK${d(9)}\r"
}

fun main(a: Array<String>) {
    when (a[0]) {
        "make" -> DataOutputStream(File(a[3]).outputStream().buffered()).use { o ->
            val r = Random(a[1].toLong())
            var left = a[2].toInt()
            while (left > 0) {
                val pdf = r.nextInt(5) < 2
                val m = try {
                    if (pdf) PDF417Writer().encode(if (r.nextInt(3) < 2) licence(r) else text(r), BarcodeFormat.PDF_417, 0, 0, buildMap {
                        put(EncodeHintType.MARGIN, 0); put(EncodeHintType.ERROR_CORRECTION, r.nextInt(7)); put(EncodeHintType.PDF417_COMPACTION, Compaction.values()[r.nextInt(2)])
                        if (r.nextBoolean()) put(EncodeHintType.PDF417_AUTO_ECI, true)
                        if (r.nextBoolean()) { val c = 2 + r.nextInt(18); put(EncodeHintType.PDF417_DIMENSIONS, Dimensions(1, c + 10, 3, 90)) }
                    }) else QRCodeWriter().encode(text(r), BarcodeFormat.QR_CODE, 0, 0, buildMap {
                        put(EncodeHintType.MARGIN, 0); put(EncodeHintType.ERROR_CORRECTION, ErrorCorrectionLevel.values()[r.nextInt(4)])
                        when (r.nextInt(6)) { 0 -> put(EncodeHintType.CHARACTER_SET, "Shift_JIS"); 1 -> put(EncodeHintType.CHARACTER_SET, listOf("ISO-8859-2", "windows-1251", "UTF-16BE", "ISO-8859-7", "windows-1252")[r.nextInt(5)]); 2 -> {}; else -> put(EncodeHintType.CHARACTER_SET, "UTF-8") }
                        if (r.nextInt(3) == 0) put(EncodeHintType.QR_COMPACT, true)
                        if (r.nextInt(8) == 0) put(EncodeHintType.GS1_FORMAT, true)
                    })
                } catch (e: Exception) { continue }
                o.writeInt(if (pdf) 1 else 0); o.writeInt(m.width); o.writeInt(m.height)
                for (y in 0 until m.height) for (x in 0 until m.width) o.writeByte(if (m.get(x, y)) 1 else 0)
                left--
            }
        }
        "read" -> DataOutputStream(File(a[2]).outputStream().buffered()).use { o ->
            for (f in File(a[1]).readLines()) { val p = load(f); for (k in 0..5) { other = false; val s = read(k, p)?.toByteArray(); if (other) o.writeInt(-9) else { o.writeInt(s?.size ?: -1); if (s != null) o.write(s) } } }
        }
        "time" -> {
            val ps = File(a[1]).readLines().map { load(it) }
            // The port reads two kinds of code in Android's picture: so the original here too.
            val two = mapOf(DecodeHintType.POSSIBLE_FORMATS to listOf(BarcodeFormat.QR_CODE, BarcodeFormat.PDF_417))
            fun read(k: Int, p: Pic) = if (k != 1) com.vulti.checks.read(k, p) else try {
                val source = RGBLuminanceSource(p.w, p.h, p.argb); val reader = MultiFormatReader()
                try { reader.decode(BinaryBitmap(HybridBinarizer(source)), two).text } catch (e: Exception) { reader.decode(BinaryBitmap(GlobalHistogramBinarizer(source)), two).text }
            } catch (e: Exception) { null }
            for (k in 0..5) {
                for (n in 0 until 4) for (p in ps) read(k, p)
                val t = ps.map { p -> LongArray(7) { val s = System.nanoTime(); read(k, p); System.nanoTime() - s }.sorted()[3] }
                println("$k " + t.joinToString(" "))
            }
        }
        "draw", "drawtime" -> DataOutputStream(File(a[2]).outputStream().buffered()).use { o ->
            val b = ByteBuffer.wrap(File(a[1]).readBytes()).order(ByteOrder.LITTLE_ENDIAN); val all = ArrayList<Triple<ErrorCorrectionLevel, Int, String>>()
            while (b.hasRemaining()) { val l = ErrorCorrectionLevel.forBits(b.int); val way = b.int; val d = ByteArray(b.int).also { b.get(it) }; all.add(Triple(l, way, String(d))) }
            // The app's own two ways: QrCodes.matrix, whole; and qrBitmap's call (NsdAdvertiser.kt), its size and margin aside.
            fun draw(t: Triple<ErrorCorrectionLevel, Int, String>): Pair<Int, (Int, Int) -> Boolean>? = try {
                if (t.second == 0) QrCodes.matrix(t.third, t.first).let { m -> Pair(m.size, { x: Int, y: Int -> m[x, y] }) }
                else QRCodeWriter().encode(t.third, BarcodeFormat.QR_CODE, 0, 0, mapOf(EncodeHintType.MARGIN to 0, EncodeHintType.ERROR_CORRECTION to t.first)).let { m -> Pair(m.width, { x: Int, y: Int -> m[x, y] }) }
            } catch (e: Exception) { null }
            if (a[0] == "drawtime") { for (n in 0 until 6) all.forEach { draw(it) }; println(all.map { t -> LongArray(9) { val s = System.nanoTime(); draw(t); System.nanoTime() - s }.sorted()[4] }.joinToString(" ")) }
            else for (t in all) { val m = draw(t); o.writeInt(m?.first ?: 0); if (m != null) for (y in 0 until m.first) for (x in 0 until m.first) o.writeByte(if (m.second(x, y)) 1 else 0) }
        }
        "data" -> DataOutputStream(File(a[2]).outputStream().buffered()).use { o ->
            val b = ByteBuffer.wrap(File(a[1]).readBytes()).order(ByteOrder.LITTLE_ENDIAN)
            fun out(f: () -> String) { try { val s = f().toByteArray(); o.writeInt(s.size); o.write(s) } catch (e: ChecksumException) { o.writeInt(-4) } catch (e: ReaderException) { o.writeInt(-1) } catch (e: ReedSolomonException) { o.writeInt(-4) } catch (e: RuntimeException) { o.writeInt(-3) } }
            while (b.hasRemaining()) when (b.int) {
                0 -> { val v = b.int; val d = ByteArray(b.int).also { b.get(it) }; out { qrText(d, v) } }
                1 -> { val c = b.int; val w = IntArray(b.int) { b.int }; val m = IntArray(b.int) { b.int }; out { pdfText(w, c, m) } }
                2 -> { val c = b.int; val w = IntArray(b.int) { b.int }; out { val n = ReedSolomonDecoder(GenericGF.QR_CODE_FIELD_256).decodeWithECCount(w, c); "$n " + w.joinToString(" ") } }
            }
        }
    }
}
