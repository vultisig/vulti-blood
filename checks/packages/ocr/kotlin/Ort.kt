package ai.onnxruntime

import java.io.DataInputStream
import java.io.DataOutputStream
import java.nio.ByteBuffer
import java.nio.ByteOrder
import java.nio.FloatBuffer

/** The process with the real ONNX Runtime in it. */
internal object Serve {
    private val p = ProcessBuilder(System.getProperty("ort").split(" ")).redirectError(ProcessBuilder.Redirect.INHERIT).start()
    private val out = DataOutputStream(p.outputStream.buffered(1 shl 20))
    private val inp = DataInputStream(p.inputStream.buffered(1 shl 20))

    fun load(model: ByteArray): Int { out.writeInt(0); out.writeInt(model.size); out.write(model); out.flush(); return inp.readInt() }

    fun run(id: Int, x: FloatBuffer, shape: LongArray): Pair<FloatArray, LongArray> {
        out.writeInt(1); out.writeInt(id); out.writeInt(shape.size); shape.forEach { out.writeLong(it) }
        val b = ByteBuffer.allocate(4 * x.remaining()).order(ByteOrder.LITTLE_ENDIAN)
        b.asFloatBuffer().put(x.duplicate()); out.write(b.array()); out.flush()
        val dims = LongArray(inp.readInt()) { inp.readLong() }
        val bytes = ByteArray(4 * dims.fold(1L) { a, d -> a * d }.toInt()); inp.readFully(bytes)
        val f = FloatArray(bytes.size / 4); ByteBuffer.wrap(bytes).order(ByteOrder.LITTLE_ENDIAN).asFloatBuffer().get(f)
        return f to dims
    }

    fun end() { out.writeInt(2); out.flush(); p.waitFor() }
}

class TensorInfo(val shape: LongArray)

class OnnxTensor internal constructor(internal val f: FloatBuffer, internal val dims: LongArray) : AutoCloseable {
    val floatBuffer: FloatBuffer get() = f.duplicate()
    val info get() = TensorInfo(dims)
    override fun close() {}
    companion object { @JvmStatic fun createTensor(env: OrtEnvironment, f: FloatBuffer, shape: LongArray) = OnnxTensor(f, shape) }
}

class OrtSession internal constructor(private val id: Int) {
    class SessionOptions : AutoCloseable { override fun close() {} }
    class Result(private val t: OnnxTensor) : AutoCloseable { operator fun get(i: Int): Any = t; override fun close() {} }
    val inputNames = setOf("x")
    fun run(m: Map<String, OnnxTensor>): Result {
        val x = m.getValue("x")
        val (f, d) = Serve.run(id, x.f, x.dims)
        return Result(OnnxTensor(FloatBuffer.wrap(f), d))
    }
}

class OrtEnvironment {
    fun setTelemetry(on: Boolean) {}
    fun createSession(model: ByteArray, o: OrtSession.SessionOptions) = OrtSession(Serve.load(model))
    companion object { private val one = OrtEnvironment(); @JvmStatic fun getEnvironment() = one }
}

fun endServe() = Serve.end()
