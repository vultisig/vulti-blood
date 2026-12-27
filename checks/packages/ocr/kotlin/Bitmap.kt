package android.graphics

import kotlin.math.min

class Bitmap(val width: Int, val height: Int, private val px: IntArray) {
    fun getPixels(out: IntArray, offset: Int, stride: Int, x: Int, y: Int, w: Int, h: Int) {
        for (r in 0 until h) System.arraycopy(px, (y + r) * width + x, out, offset + r * stride, w)
    }

    companion object {
        @JvmStatic fun createBitmap(b: Bitmap, x: Int, y: Int, w: Int, h: Int): Bitmap =
            Bitmap(w, h, IntArray(w * h).also { b.getPixels(it, 0, w, x, y, w, h) })

        /** Bilinear between pixel squares, the edge going on; [filter] is always true in the app. */
        @JvmStatic fun createScaledBitmap(b: Bitmap, w: Int, h: Int, filter: Boolean): Bitmap {
            require(filter)
            fun place(x: Int, new: Int, old: Int): Triple<Int, Int, Float> {
                val at = (x.toFloat() + 0.5f) * (old.toFloat() / new.toFloat()) - 0.5f
                if (at <= 0f) return Triple(0, 0, 0f)
                val a = min(at.toInt(), old - 1)
                return Triple(a, min(a + 1, old - 1), at - a.toFloat())
            }
            val out = IntArray(w * h)
            val xs = Array(w) { place(it, w, b.width) }
            for (y in 0 until h) {
                val (y0, y1, v) = place(y, h, b.height)
                for (x in 0 until w) {
                    val (x0, x1, u) = xs[x]
                    var p = 0xFF
                    for (s in intArrayOf(16, 8, 0)) {
                        fun c(xx: Int, yy: Int) = ((b.px[yy * b.width + xx] shr s) and 0xFF).toFloat()
                        val up = c(x0, y0) + (c(x1, y0) - c(x0, y0)) * u
                        val low = c(x0, y1) + (c(x1, y1) - c(x0, y1)) * u
                        p = (p shl 8) or (up + (low - up) * v + 0.5f).toInt()
                    }
                    out[y * w + x] = p
                }
            }
            return Bitmap(w, h, out)
        }
    }
}
