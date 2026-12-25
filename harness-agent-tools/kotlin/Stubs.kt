// The desktop's names AgentMcpLocal.kt mentions for its socket, which nothing here opens.
package com.vulti.desktop.core

import java.io.InputStream
import java.io.OutputStream

class LocalConnection(val peer: Int, val input: InputStream, val output: OutputStream) : AutoCloseable { override fun close() {} }
class LocalServer : AutoCloseable { fun accept(): LocalConnection? = null; override fun close() {} }
object LocalSocket { fun listen(@Suppress("UNUSED_PARAMETER") path: java.nio.file.Path) = LocalServer() }
class PeerCheck { fun allows(@Suppress("UNUSED_PARAMETER") peer: Int) = false }
object NativeFrame { fun read(@Suppress("UNUSED_PARAMETER") i: InputStream): ByteArray? = null; fun write(@Suppress("UNUSED_PARAMETER") o: OutputStream, @Suppress("UNUSED_PARAMETER") b: ByteArray) {} }
