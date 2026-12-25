// The Kotlin tool layer as a process: one JSON op a line in, one answer a line out (README in src/lib.rs).
package com.vulti.desktop.core

import com.vulti.engine.*
import uniffi.vulti_ffi.*

class World {
    var now = 0L
    var session: VaultSession? = null
    val vaults = mutableMapOf<String, Pair<List<Entry>, VaultSession?>>()
    /** What the user answers when asked: ids and minutes, or null. */
    var choice: AgentChoice? = null
    /** Yes, no or no answer to a new site. */
    var yes: Boolean? = null
    val asked = mutableListOf<Any?>()
}

private fun hexed(b: String) = ByteArray(b.length / 2) { b.substring(2 * it, 2 * it + 2).toInt(16).toByte() }

@Suppress("UNCHECKED_CAST")
private fun entry(o: JsonObject): Entry {
    fun s(k: String) = o[k] as? String ?: ""
    fun n(k: String) = ((o[k] as? Number)?.toLong() ?: 0L).toULong()
    val second = o["second"] as? List<String>
    return Entry(s("id"), s("host"), s("username"), s("password"), s("notes"), o["quick"] == true, n("created"), n("updated"), o["deleted"] == true,
        totp = s("totp").ifEmpty { null }?.let { totpFromSecret(it, "i", "a") },
        passkey = if (o["passkey"] == true) Passkey("x.example", ByteArray(1), ByteArray(1), "u", "", ByteArray(1)) else null,
        passwordHistory = (o["history"] as? List<String>).orEmpty().mapIndexed { i, p -> PastPassword(p, (100 - i).toULong()) },
        item = s("item").ifEmpty { null }?.let { Item(it, "t", emptyMap()) },
        loginUrl = o["page"] as? String, retiredAt = n("retired"), secondFactor = second?.let { SecondFactor(it[0], it[1]) },
        label = s("label"), altHosts = cleanAltHosts(s("host"), (o["alts"] as? List<String>).orEmpty()),
        editOf = o["edit"] as? String, keepsPassword = o["keeps"] == true, agentChange = o["agent"] == true)
}

private fun shown(e: Entry): JsonObject = mapOf("id" to e.id, "host" to e.host, "username" to e.username, "password" to e.password, "notes" to e.notes,
    "quick" to e.quick, "updated" to e.updatedAt.toLong(), "retired" to e.retiredAt.toLong(), "totp" to e.totp?.let { listOf(it.secret, it.issuer, it.account) },
    "history" to e.passwordHistory.map { it.password }, "page" to e.loginUrl, "second" to e.secondFactor?.let { listOf(it.method, it.detail) },
    "label" to e.label, "alts" to e.altHosts, "item" to e.item?.let { mapOf("kind" to it.kind, "title" to it.title, "fields" to it.fields.toSortedMap()) })

private fun shown(p: PendingSave): JsonObject = mapOf("record" to p.record, "host" to p.host, "username" to p.username, "password" to p.password,
    "saved" to p.savedAt.toLong(), "agent" to p.agentChange, "keeps" to p.keepsPassword, "matches" to p.matches)

@Suppress("UNCHECKED_CAST")
fun main() {
    var w = World()
    var agent = make(w)
    val out = java.io.PrintStream(java.io.FileOutputStream(java.io.FileDescriptor.out).buffered(1 shl 16), false, "UTF-8")
    generateSequence(::readLine).forEach { line ->
        val op = Json.parseObject(line)
        var answer: Any? = null
        when (op["op"]) {
            "new" -> { w = World(); w.now = (op["now"] as Number).toLong(); agent = make(w) }
            // A vault unlocked: "again" makes a new session over what the last one held.
            "unlock" -> {
                val name = op["vault"] as String
                (op["entries"] as? List<JsonObject>)?.let { w.vaults[name] = it.map(::entry) to null }
                val world = w
                val (first, last) = w.vaults[name]!!
                val s = VaultSession(Slot(name), last?.contents?.entries ?: first, { world.now / 1000 })
                last?.let(s::carryOn)
                w.vaults[name] = first to s
                w.session = s
            }
            "lock" -> { w.session = null; locked(agent) }
            "clock" -> w.now += (op["add"] as Number).toLong()
            "frame" -> answer = String(frame(agent, hexed(op["body"] as String)), Charsets.UTF_8)
            "fill" -> answer = agent.fill(op["host"] as String)?.json
            "filled" -> {
                val r = op["report"] as JsonObject
                val a = r["after"] as? List<Boolean>
                agent.filled(op["rotation"] as String, AgentFillReport(r["username"] == true, r["current"] == true, (r["new"] as? Number)?.toInt() ?: 0,
                    r["code"] == true, r["reason"] as? String, a?.let { AgentAfterSubmit(it[0], it[1], it[2]) }))
            }
            "end" -> agent.end()
            "choice" -> w.choice = (op["ids"] as? List<String>)?.let { AgentChoice(it.toSet(), (op["minutes"] as Number).toInt()) }
            "yes" -> w.yes = op["yes"] as? Boolean
            "save" -> w.session?.save(entry(op["entry"] as JsonObject))
            "propose" -> w.session?.propose(entry(op["entry"] as JsonObject))
            "typed" -> w.session?.let { s -> s.entry(op["id"] as String)?.takeIf { it.password.isNotEmpty() }?.let {
                val t = (w.now / 1000).toULong()
                s.save(withPasswordHistory(it, it.copy(password = op["password"] as String, updatedAt = maxOf(t, it.updatedAt + 1u)), t)) } }
            "put" -> w.session?.let { s -> s.entry(op["id"] as String)?.takeIf { it.host.isNotEmpty() }?.let {
                s.save(it.copy(host = op["host"] as? String ?: it.host, username = op["username"] as? String ?: it.username,
                    updatedAt = maxOf((w.now / 1000).toULong(), it.updatedAt + 1u))) } }
            "alts" -> w.session?.let { s -> s.entry(op["id"] as String)?.let { s.save(it.copy(altHosts = cleanAltHosts(it.host, op["alts"] as List<String>))) } }
            "resolve" -> w.session?.let { s ->
                s.contents.pending.firstOrNull { it.record == op["record"] }?.let { p ->
                    s.resolve(p, (op["keep"] as? String)?.let { SaveResolution.Update(it) } ?: SaveResolution.Reject) }
            }
            else -> error("op ${op["op"]}")
        }
        val asked = w.asked.toList(); w.asked.clear()
        out.println(Json.write(mapOf("a" to answer, "v" to w.session?.contents?.entries?.map(::shown), "p" to w.session?.contents?.pending?.map(::shown),
            "g" to grant(agent), "asked" to asked)))
        out.flush()
    }
}
