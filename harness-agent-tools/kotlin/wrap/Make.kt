package com.vulti.desktop.core

import com.vulti.engine.JsonObject

/** The wrappers of the core, the switch on. What the user is shown of a login, as AgentMcpBefore.kt has it. */
private val AgentLogin.shown: JsonObject get() = buildMap {
    put("login_id", id); put("site", site); put("username", username); put("password_age_days", ageDays)
    put("weak", weak); put("reused", reused); put("old", old)
    changeUrl?.let { put("start_url", it) }
    secondFactor?.let { put("second_factor", it.method); put("second_factor_detail", it.detail) }
    put("label", label)
    put("notes", notes)
}

fun make(w: World): AgentRotations {
    var last: AgentRotations.Grant? = null
    val a = AgentRotations({ w.session },
        approve = { ask -> w.asked += mapOf("reason" to ask.reason, "logins" to ask.logins.map { it.shown }, "suggested" to ask.suggested.sorted()); w.choice },
        confirm = { n -> w.asked += mapOf("login" to n.username, "from" to n.oldSite, "to" to n.newSite); w.yes },
        clock = { w.now }, changed = { g -> last = g })
    grants[a] = { last }
    return a
}

/** The access as the banner is told of it. */
private val grants = java.util.WeakHashMap<AgentRotations, () -> AgentRotations.Grant?>()

fun grant(a: AgentRotations): List<Any>? = grants[a]!!()?.let { listOf(it.until, it.ids.sorted()) }
fun frame(a: AgentRotations, body: ByteArray) = a.handleFrame(body)
fun locked(a: AgentRotations) = a.locked()
