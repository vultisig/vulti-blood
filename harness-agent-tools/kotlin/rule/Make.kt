package com.vulti.desktop.core

/** The tool layer with the rule on new sites: a question of its own. */
fun make(w: World) = AgentRotations({ w.session },
    approve = { ask -> w.asked += mapOf("reason" to ask.reason, "logins" to ask.logins.map { it.json }, "suggested" to ask.suggested.sorted()); w.choice },
    confirm = { n -> w.asked += mapOf("login" to n.username, "from" to n.oldSite, "to" to n.newSite); w.yes },
    clock = { w.now })

/** The wrappers of the core have these in the class, and are told of a lock. */
fun frame(a: AgentRotations, body: ByteArray) = AgentMcpLocal.handleFrame(body, a)
fun locked(a: AgentRotations) {}
fun grant(a: AgentRotations): List<Any>? = a.grant?.let { listOf(it.until, it.ids.sorted()) }
