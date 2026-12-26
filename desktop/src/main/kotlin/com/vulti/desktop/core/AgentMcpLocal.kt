// The local agent's MCP server (Model Context Protocol, JSON-RPC 2.0) on
// Windows and Linux, answered by the app, as apple/Shared/Core/AgentMCP.swift
// on the Mac. `vulti-relay mcp` is only a relay: each line from the agent's
// MCP client (stdin) comes over the agent socket as one frame, and the reply
// frame goes back as one line; an empty frame means no reply (a
// notification). The tools are AgentRotations' (docs/SPEC.md 6.22).
package com.vulti.desktop.core

import com.vulti.engine.shown
import com.vulti.engine.say
import com.vulti.engine.Json
import com.vulti.engine.JsonObject

object AgentMcpLocal {
    /** How to add Vulti to an agent (Password health's "Let an agent change them"): [relay] is this copy's vulti-relay. */
    enum class Setup(private val en: String) {
        CLAUDE_CODE("Claude Code"), CODEX("Codex"), OTHER(shown("Other"));

        val title: String get() = say(en)

        fun snippet(relay: String): String = when (this) {
            CLAUDE_CODE -> "claude mcp add --scope user vulti -- " + (if (relay.contains(' ')) "\"$relay\"" else relay) + " mcp"
            CODEX -> "[mcp_servers.vulti]\ncommand = ${Json.write(relay)}\nargs = [\"mcp\"]"
            OTHER -> Json.write(mapOf("mcpServers" to mapOf("vulti" to mapOf("command" to relay, "args" to listOf("mcp")))))
        }

        /** What the user copies to the agent: install Vulti's MCP server, then do the job. */
        fun prompt(relay: String): String {
            val install = when (this) {
                CLAUDE_CODE -> "Run this in a terminal: " + snippet(relay)
                CODEX -> "Add this to ~/.codex/config.toml:\n" + snippet(relay)
                OTHER -> "Add this local (stdio) MCP server to your MCP settings:\n" + snippet(relay)
            }
            return """
                Install Vulti's MCP server, then change my weak and reused passwords.

                1. Install it (once). $install
                If the vulti tools do not show up until you restart, tell me and I will restart you.

                2. Use my browser with the Vulti extension in it (Claude in Chrome, or a browser MCP server that attaches to my Chrome, Edge or Brave, such as Chrome DevTools MCP). A new browser profile has no Vulti extension.

                3. Vulti is unlocked. Use the vulti tools to change my weak and reused passwords. Vulti asks me which logins you may change.
            """.trimIndent()
        }
    }
}

/**
 * The agent socket (Platform.agentSocket): frames from `vulti-relay mcp`,
 * one MCP message each, answered by [AgentMcpLocal]. Only the bundled relay
 * may connect where the platform can tell (PeerCheck, as the browser's).
 */
class AgentServer(private val path: java.nio.file.Path, private val check: PeerCheck, private val agent: AgentRotations) : AutoCloseable {
    @Volatile private var server: LocalServer? = null
    private val open = java.util.concurrent.CopyOnWriteArrayList<LocalConnection>()

    fun start() {
        val s = LocalSocket.listen(path)
        server = s
        kotlin.concurrent.thread(name = "vulti-agent", isDaemon = true) {
            while (true) {
                val c = s.accept() ?: break
                if (!check.allows(c.peer)) { c.close(); continue }
                open.add(c)
                kotlin.concurrent.thread(name = "vulti-agent-conn", isDaemon = true) { serve(c) }
            }
        }
    }

    private fun serve(c: LocalConnection) {
        try {
            while (true) {
                val body = NativeFrame.read(c.input) ?: break
                NativeFrame.write(c.output, agent.handleFrame(body))
            }
        } catch (_: Exception) {
        } finally {
            open.remove(c)
            c.close()
        }
    }

    override fun close() {
        server?.close()
        server = null
        open.forEach { it.close() }
    }
}
