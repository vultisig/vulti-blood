// Runs the unmodified agent for the harness:
//   steps CORE   commands on stdin, answers on stdout, each u32 and bytes:
//                "O" dir   a new agent in a folder (the one before is closed)
//                "L" line  one line; "R" reply or "-" for none
//   serve CORE DIR   its own stdio loop
// `System` and `Thread` are this package's own, before java.lang's: time is the
// fake core's, so that a wait of 45 seconds takes none.
package com.vulti.desktop.agent

import com.vulti.engine.Core
import java.io.DataInputStream
import java.io.DataOutputStream
import java.nio.file.Path

const val agentVersion = "9.8.7"
private const val NAME = "Bot \"7\""

object System { fun currentTimeMillis(): Long = Core("now")[0].toLong() }
object Thread {
    @Volatile var real = false
    fun sleep(ms: Long) { if (real) java.lang.Thread.sleep(ms); Core("sleep", ms) }
    operator fun invoke(r: Runnable, name: String) = java.lang.Thread(r, name)
}

fun main(a: Array<String>) {
    Core.open(a[1])
    if (a[0] == "serve") {
        Thread.real = true
        val agent = RemoteAgent(Path.of(a[2]), NAME)
        agent.startSync()
        AgentMcp(agent, agentVersion).serve(java.lang.System.`in`.bufferedReader(Charsets.UTF_8), java.lang.System.out)
        return
    }
    val input = DataInputStream(java.lang.System.`in`.buffered())
    val output = DataOutputStream(java.lang.System.out.buffered())
    var agent: RemoteAgent? = null
    var mcp: AgentMcp? = null
    while (true) {
        val n = try { input.readInt() } catch (_: java.io.EOFException) { return }
        val b = input.readNBytes(n)
        val text = b.copyOfRange(1, b.size).toString(Charsets.UTF_8)
        val reply = if (b[0].toInt().toChar() == 'O') {
            agent?.close()
            Core.auto = null
            agent = if (text.isEmpty()) null else RemoteAgent(Path.of(text), NAME)
            mcp = agent?.let { AgentMcp(it, agentVersion) }
            "-"
        } else mcp!!.handleLine(text)?.let { "R$it" } ?: "-"
        val o = reply.toByteArray(Charsets.UTF_8)
        output.writeInt(o.size)
        output.write(o)
        output.flush()
    }
}
