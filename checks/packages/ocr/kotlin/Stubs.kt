// What the app's PaddleOcr.kt needs of Android and of ONNX Runtime's Java
// classes, so that the file itself runs here unchanged. Photos are raw
// pixels; a bitmap made smaller is made so by this file, for Android's own
// (Skia) is not on this machine. The networks are run by the real ONNX
// Runtime, in a Python process (ortserve.py).
package android.content

import java.io.File
import java.io.InputStream

class AssetManager(private val root: File) {
    fun open(name: String): InputStream = File(root, name).inputStream()
}

class Context(root: File) {
    val assets = AssetManager(root)
    val applicationContext: Context get() = this
}
