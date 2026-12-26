// A vault in memory under the name of the engine's: what AgentRotations asks of it, by the same rules
// (VaultSession.kt's edit, setRetired, setSecondFactor, setLabel, addItem; the core's rule for which logins a
// pending save matches), with nothing sealed.
package com.vulti.engine

import uniffi.vulti_ffi.*

class Slot(val name: String)

class VaultSession(val slot: Slot, start: List<Entry>, private val clock: () -> Long) {
    class Contents(val entries: List<Entry>, val pending: List<PendingSave>)

    private val all = start.toMutableList()
    private val waiting = mutableListOf<PendingSave>()
    // As in the engine, no two vaults have a record of one name.
    private var records = if (slot.name == "B") 1000 else 0
    /** Every call that writes throws, as a session closed in the middle does. */
    var closed = false
    val isLocked: Boolean get() = closed
    /** Another number for each unlock. */
    val unlock: Long = ++unlocks
    private companion object { var unlocks = 0L }
    val contents: Contents get() = Contents(all.toList(), waiting.map { it.copy(matches = matching(it)) })

    private fun now() = clock().toULong()

    private fun matching(p: PendingSave): List<String> = all.filter {
        !it.deleted && it.item == null && it.file == null && it.passkey == null &&
            siteOfLogin(it.host).let { s -> s != null && s == siteOfLogin(p.host) } && it.username == (p.editOf ?: p.username)
    }.map { it.id }

    /** [read]: only over what the vault still has (from 5bd88c5 on; the commits before it never give one). */
    private fun put(e: Entry, read: Entry? = null): Entry {
        if (closed) throw LockedException()
        if (read != null && entry(read.id) != read) throw ChangedException()
        val i = all.indexOfFirst { it.id == e.id }
        if (i >= 0) all[i] = e else all += e
        settle()
        return e
    }

    /** An agent's save for a login that is not there is dropped, as the engine does. */
    private fun settle() {
        waiting.removeAll { it.agentChange && matching(it).isEmpty() }
    }

    fun edit(old: Entry, host: String, username: String, password: String, notes: String, quick: Boolean,
             totp: Totp? = null, loginUrl: String? = old.loginUrl, secondFactor: SecondFactor? = old.secondFactor,
             label: String = old.label, altHosts: List<String> = old.altHosts, asRead: Boolean = false): Entry =
        put(old.copy(host = host, username = username, password = password, notes = notes, quick = quick, totp = totp,
            loginUrl = loginUrl, secondFactor = secondFactor, label = label, altHosts = cleanAltHosts(host, altHosts),
            updatedAt = maxOf(now(), old.updatedAt + 1u), deleted = false), old.takeIf { asRead })

    fun setRetired(old: Entry, retired: Boolean, asRead: Boolean = false): Entry =
        put(old.copy(retiredAt = if (retired) now() else 0u, updatedAt = maxOf(now(), old.updatedAt + 1u)), old.takeIf { asRead })

    fun setSecondFactor(old: Entry, f: SecondFactor?, asRead: Boolean = false): Entry =
        put(old.copy(secondFactor = f, updatedAt = maxOf(now(), old.updatedAt + 1u)), old.takeIf { asRead })

    fun setLabel(old: Entry, label: String, asRead: Boolean = false): Entry =
        put(old.copy(label = cleanLabel(label)!!, updatedAt = maxOf(now(), old.updatedAt + 1u)), old.takeIf { asRead })

    fun addItem(kind: String, title: String, fields: Map<String, String>, notes: String, folder: String = ""): Entry =
        put(Items.newEntry(kind, title, fields, notes, now(), folder))

    fun save(e: Entry, read: Entry? = null): Entry = put(e, read)

    fun propose(e: Entry): Contents {
        if (closed) throw LockedException()
        waiting += PendingSave("record-${++records}", e.host, e.username, e.password, e.notes, e.editOf, null, e.keepsPassword, e.updatedAt,
            emptyList(), agentChange = e.agentChange)
        settle()
        return contents
    }

    fun resolve(pending: PendingSave, resolution: SaveResolution) {
        if (closed) throw LockedException()
        waiting.removeAll { it.record == pending.record }
        if (resolution is SaveResolution.Update) {
            val e = all.firstOrNull { it.id == resolution.entryId } ?: return
            put(withPasswordHistory(e, e.copy(password = if (pending.keepsPassword) e.password else pending.password,
                host = if (pending.editOf != null) pending.host else e.host, username = if (pending.editOf != null) pending.username else e.username, updatedAt = maxOf(now(), e.updatedAt + 1u)), now()))
        }
    }

    /** The same vault unlocked again: what waited still does, each under its own record. */
    fun carryOn(last: VaultSession) { waiting += last.waiting; records = last.records }

    // ---- what the user and other devices do

    fun entry(id: String): Entry? = all.firstOrNull { it.id == id }
    fun pending(record: String): PendingSave? = waiting.firstOrNull { it.record == record }
}
