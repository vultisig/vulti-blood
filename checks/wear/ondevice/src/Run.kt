// Runs the engine's tests as `am start -n org.vulti.blood.ondevice/com.vulti.ondevice.Run --es part cosign`: what they print goes to the log
// under "ondevice", and the last line is "END". --es library NAME: another library than vulti_ffi.
package com.vulti.ondevice

import android.app.Activity
import android.os.Bundle
import android.util.Log
import java.io.ByteArrayOutputStream
import java.io.OutputStream
import java.io.PrintStream
import kotlin.concurrent.thread

class Run : Activity() {
    override fun onCreate(state: Bundle?) {
        super.onCreate(state)
        val part = intent.getStringExtra("part") ?: "cosign"
        intent.getStringExtra("library")?.let { System.setProperty("uniffi.component.vulti_ffi.libraryOverride", it) }
        System.setProperty("java.io.tmpdir", cacheDir.path)
        val out = PrintStream(object : OutputStream() {
            val line = ByteArrayOutputStream()
            @Synchronized override fun write(b: Int) { if (b == 10) { Log.i("ondevice", line.toString()); line.reset() } else line.write(b) }
        }, true)
        System.setOut(out); System.setErr(out)
        Log.i("ondevice", "START ${android.os.Build.VERSION.RELEASE} ${android.os.Build.SUPPORTED_ABIS.toList()} runs ${System.getProperty("os.arch")}, 64 bits: ${android.os.Process.is64Bit()}")
        Thread(null, {
            val t = System.currentTimeMillis()
            try { Class.forName("LoopbackTestKt").getMethod("main", Array<String>::class.java).invoke(null, arrayOf(part)) } catch (e: Throwable) { e.printStackTrace(out) }
            Log.i("ondevice", "END ${System.currentTimeMillis() - t} ms")
        }, "tests", 8L shl 20).start()
    }
}
