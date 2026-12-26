// The agent's password rotation as it was before the core (Rust) had it: what a
// build without -Pvulti.rust=on runs, and what the core's is compared with.
// The flow is told in docs/SPEC.md 6.22.
package com.vulti.desktop.core

import com.vulti.engine.JsonObject
import com.vulti.engine.VaultSession
import uniffi.vulti_ffi.Entry
import uniffi.vulti_ffi.SaveResolution
import uniffi.vulti_ffi.SecondFactor
import java.security.SecureRandom

/** The longest line an agent may add to a login's notes. */
const val AGENT_NOTE_LINE_MAX = 500

/** The longest secret or note an agent may add. */
const val AGENT_NOTE_MAX = 20_000

/** What an agent's secret becomes: a secret key of one of its types (SPEC.md 6.16), or a secure note. */
val SECRET_TYPES: List<String> by lazy {
    com.vulti.engine.Items.kind("secret")?.types.orEmpty() + "Secure note"
}

/**
 * A login as it was when the user allowed the agent to use it, and what they said of its sites since. Its password is
 * filled on the site it had then ([sites]), and on a new one once the user has said yes to it ([confirmed]): the
 * agent, or a page it read, can move a login to any address (vulti_set_site).
 */
data class AgentAllowed(
    val site: String, val username: String, /** Where it is filled with no question. */ val sites: Set<String>,
    val confirmed: Set<String> = emptySet(), val refused: Set<String> = emptySet(),
    /** The sites it is on as the tools know it, and those the user has taken it off since: a tool asks before it goes back there. */
    val at: Set<String> = sites, val left: Set<String> = emptySet(),
    /** Questions about its sites that the user closed or said no to. */
    val asked: Int = 0,
    /** Changes of its password by an agent. */
    val changed: Int = 0,
    /** Usernames an agent tried to give it. */
    val names: Int = 0,
    /** [sites] and its alternate sites: a save made on one is its own. */
    val known: Set<String> = at,
) {
    fun mayFillOn(site: String) = site !in left && (site in sites || site in confirmed)
    /** It is on [now]: what no tool changed in that, the user did. A yes is for as long as the login is there. */
    fun look(now: Set<String>) = if (now == at) this else copy(at = now, left = left - now + (at - now), confirmed = confirmed - (at - now))
    /** The user said yes to [site]. */
    fun confirm(site: String) = copy(confirmed = confirmed + site, left = left - site)
    /** Why [on] is asked about. */
    fun why(on: String) = if (on in left) "the user has taken this login off $on since they gave you access"
        else if (on in at) "$on is only an alternate site of this login, and the user has not allowed it in this access" else "this login was on $site when the user gave you access"
    /** Whether [e] is where the user had it. */
    fun had(e: Entry) = e.host == site || com.vulti.engine.loginSite(e.host) in sites
}

class AgentFailure(message: String) : Exception(message)

private val AgentFillReport.json: JsonObject get() = buildMap {
    put("username", username); put("current_password", current); put("new_password_fields", new); put("code", code)
    reason?.let { put("reason", it) }
    after?.let { put("after_submit", it.json) }
}

private val AgentAfterSubmit.json: JsonObject get() = mapOf("left_form" to leftForm, "error_shown" to errorShown, "asks_code" to asksCode)

class AgentRotationsBefore(
    /** The unlocked vault, or null. */
    private val session: () -> VaultSession?,
    /** Shows the access sheet and blocks until the user answers (null: not allowed). */
    private val approve: (AgentAsk) -> AgentChoice?,
    /** Asks whether a login may be filled on a new site, and blocks until the user answers (null: no answer). */
    private val confirm: (AgentNewSite) -> Boolean?,
    private val clock: () -> Long = System::currentTimeMillis,
    /** Told when the grant starts or ends (the list's banner). */
    private val changed: (Grant?) -> Unit = {},
) {
    enum class State(val word: String) { STARTED("started"), ARMED("armed"), FILLED("filled"), COMMITTED("committed"), ABORTED("aborted"), DONE("done") }

    data class Rotation(
        val id: String,
        val entryId: String,
        val host: String,
        val username: String,
        val current: String,
        val new: String,
        /** The pending save's record (`PendingSave.record`). */
        val record: String,
        val state: State = State.STARTED,
        val form: String = "change",
        val armedUntil: Long? = null,
        val report: AgentFillReport? = null,
        /** Hosts of pages that asked for a fill while this was armed and were not this login's site. */
        val askedFrom: List<String> = emptyList(),
        /** Sites of the login's that asked and that the user has yet to allow. */
        val needs: List<String> = emptyList(),
        val startedAt: Long = 0,
        /** Its new password went into a site's change form: the site may have it now. Kept across later arms. */
        val changeFilled: Boolean = false,
        /** Fills given to the browser that it has not said anything of yet: the page may have the new password. */
        val unreported: Int = 0,
        /** Aborted after its change form had the new password: the pending save stays in Review (the site may have it). */
        val keptForReview: Boolean = false,
        /** A sign-in check (vulti_check_signin): one login fill with a password Vulti holds, nothing to commit. */
        val check: Boolean = false,
    ) {
        override fun toString() = "Rotation" // never what it holds in a log
        val open: Boolean get() = state == State.STARTED || state == State.ARMED || state == State.FILLED
        /** Holds the login: no other change to it while open. */
        val holds: Boolean get() = open && !check
        /** Whether the site may have the new password. */
        val siteMayHaveIt: Boolean get() = changeFilled || unreported > 0
        /** Ended for good: no form gets its passwords any more, and nothing is settled with them. */
        fun over(state: State) = copy(state = state, armedUntil = null, current = "", new = "")

        val json: JsonObject get() = buildMap {
            put("rotation_id", id); put("login_id", entryId); put("site", host); put("username", username)
            put("state", state.word); put("form", form)
            report?.let { put("filled", it.json) }
            if (check) put("kind", "sign-in check")
            if (state == State.ABORTED && !check) put("new_password", if (keptForReview) "kept in Review for the user" else "dropped")
            if (askedFrom.isNotEmpty()) put("other_sites_asked", askedFrom)
            if (needs.isNotEmpty()) put("needs_confirmation", needs)
            if (keptForReview) put("kept_for_review", "The site's change form had this new password, so the site may have it: Vulti keeps it in Review for the user to settle (Discard, or The site took it). Tell the user which login.")
            uniffi.vulti_ffi.changePasswordUrl(host)?.let { put("start_url", it) }
        }
    }

    /** [session]: the unlock it was given in; a lock (or another vault) ends it. */
    /**
     * [vault]: the vault it was given for (its name on this computer): another
     * vault unlocked ends it. [session]: the unlock it is working in; a lock
     * pauses it, and the next unlock of the same vault takes it on.
     */
    data class Grant(val logins: Map<String, AgentAllowed>, val until: Long, val vault: String, val session: VaultSession,
        /** Another number for each access given. */
        val number: Int) {
        val ids: Set<String> get() = logins.keys
    }

    companion object {
        const val ARM_MS = 120_000L
        /** An open rotation with no change form filled for this long is dropped. */
        const val ABANDON_MS = 15 * 60_000L
        const val MAX_MINUTES = 10080
        /** After this many questions about one login's sites with no yes, it is not asked about again in that access. */
        const val MOST_ASKED = 3
        /**
         * An agent changes one login's password this many times in one access: each change moves the earlier ones on in its
         * history, which is not endless.
         */
        const val MOST_CHANGES = 3
        /** An agent gives one login another username this many times in one access. */
        const val MOST_NAMES = 3
        /** How many earlier passwords a login keeps (`PASSWORD_HISTORY`, vault.rs). */
        const val HISTORY = 10
        const val CHANGED_ENOUGH = "This login's password was changed $MOST_CHANGES times in this access already, the most there can be: each change moves the earlier ones on in its history, which is not endless. A new password that waits stays in Review, where the user can settle it. Tell them which login. If it needs another change, ask for access again."
        const val HISTORY_FULL = "This login has had so many passwords since the user gave you access that one more would push one of them out of its history, and it may be the one the site has. (After a lock Vulti cannot tell them from earlier ones, and refuses too.) A new password that waits stays in Review, where the user can settle it. Tell them which login. If it needs another change, ask for access again."
        const val NAME_TAKEN = "Another login you have access to has this username on this site already. With both the same, Vulti can take one for a copy of the other and delete it, so nothing is changed. Tell the user which two."
        const val CODE_WAITS = "An edit that waits in Review holds a 2FA setup key for this login, and the site may have it. With another site or username Vulti would not know which login it is for, and of two such keys it would drop one. Keep it with vulti_settle_pending if it is the only one and the login has no code; if not, only the user can settle it, in Vulti. Tell them which login, and call this again after that."
        const val NOT_DONE = "Vulti does not make this change to the login, and nothing is changed. It does not say more: it can be one of several reasons, such as how often you have tried. Tell the user what you wanted to change, and go on without it."
        const val NEW_WAITS = "An agent's new password for this login waits in Review, and the site may have taken it. With another site or username Vulti would not know which login it is for, and would drop it. If the site showed that it took it, keep it with vulti_settle_pending; if not, only the user can settle it, in Vulti. Tell them which login, and call this again after that."
        const val HISTORY_YOURS = "You have changed this login's password so often since the user last did that one more would push theirs out of its history, and it may be the one the site has. A new password that waits stays in Review, where the user can settle it. Tell them which login: only they can change it now. Once they have, ask for access again."
        const val MEANWHILE = "The vault was changed meanwhile, so this change was not made. Call this again."
        const val LOCKED = "Vulti is locked. The user needs to unlock it (with a second device) first."
        private val random = SecureRandom()

        /**
         * Logins with a site and a password: not files, items, notes, codes alone or passkeys. A password with a word of
         * the login's own site or username in it is weaker, and the agent can change both: scored with those it chose,
         * `weak` would tell it what is in the password. So one the user allowed is scored with the names they had for it
         * ([known]).
         */
        fun logins(entries: List<Entry>, nowMs: Long, known: Map<String, AgentAllowed> = emptyMap()): List<AgentLogin> {
            val live = entries.filter { !it.deleted && it.retiredAt == 0uL && it.file == null && it.item == null && it.passkey == null &&
                it.host.isNotEmpty() && it.password.isNotEmpty() }
            val t = (nowMs / 1000).toULong()
            val scored = live.map { e -> known[e.id]?.let { e.copy(host = it.site, username = it.username) } ?: e }
            val health = uniffi.vulti_ffi.passwordHealth(scored, t, emptyMap()).logins.associateBy { it.id }
            return live.map { e ->
                val h = health[e.id]
                AgentLogin(e.id, e.host, e.username, ((if (t > e.updatedAt) t - e.updatedAt else 0uL) / 86_400uL).toInt(),
                    weak = h?.weak != null, reused = (h?.reused ?: 0u) > 1u, old = h?.old ?: false,
                    changeUrl = com.vulti.engine.agentPage(e), secondFactor = e.secondFactor,
                    label = e.label, notes = e.notes, alternateSites = e.altHosts)
            }.sortedWith(compareBy<AgentLogin> { it.site }.thenBy { it.username }.thenBy { it.id })
        }

        private fun hex(n: Int) = ByteArray(n).also(random::nextBytes).joinToString("") { "%02x".format(it) }

        private fun normalize(host: String): String? = try { uniffi.vulti_ffi.normalizeHost(host) } catch (e: Exception) { null }

        private fun alternateSites(e: Entry): Set<String> = e.altHosts.mapNotNull(::normalize).toSet()

        /** The sites a login is filled on: its own, and its alternate sites. */
        private fun sitesOf(e: Entry): Set<String> = setOfNotNull(com.vulti.engine.loginSite(e.host)) + alternateSites(e)

        /**
         * The password that leaves [e]'s history when it is given [new] (null: one it never had). Said by the passwords
         * themselves: a merge dates and sorts the history anew.
         */
        private fun pushedOut(e: Entry, new: String?): String? =
            (listOf(e.password) + e.passwordHistory.map { it.password }).filter { it.isNotEmpty() && it != new }.distinct().getOrNull(HISTORY)

        /** The new entry is there and the login is as it was: called again as if nothing had been done, the tool would make a second one. */
        private fun datesOf(e: Entry): List<ULong> = e.passwordHistory.map { it.replacedAt }

        private fun halfDone(made: String) = AgentFailure("Half done: the new entry was saved (entry_id $made), but then the login could not be changed (it was changed meanwhile, or Vulti locked) and still holds the same. Retire the new entry with vulti_retire (entry_id), then call this again.")

        private fun askedEnough(a: AgentAllowed, site: String) = "The user was asked $MOST_ASKED times whether this login may be filled on a new site, and has not allowed it: ${a.why(site)}. They are not asked about it again in this access, for $site or another. Tell them, and leave it."

        private fun notAllowedOn(a: AgentAllowed, site: String) = "The user did not allow this login to be filled on $site: ${a.why(site)}. They are not asked again in this access. Tell them, and leave it."
    }

    private val lock = Any()
    @Volatile var grant: Grant? = null; private set
    private val rotations = LinkedHashMap<String, Rotation>()
    /** Entries this grant's agent made: it may retire them (a mistake). */
    private val made = mutableSetOf<String>()
    /** Logins an agent moved to another site, as the user had them: a later access does not take the new site for one of theirs. */
    private val moved = mutableMapOf<String, AgentAllowed>()
    /** Usernames an agent gave, by login, for as long as it has them: the user's own, and the agent's. A later access goes by the user's. */
    private val named = mutableMapOf<String, Pair<String, String>>()
    /**
     * Pending saves that hold a rotation's new password, and the login each was made for. They outlive the rotation (a
     * lock, the end of the access), so that no other login can be made to look like theirs.
     */
    private val madeFor = mutableMapOf<String, String>()
    /**
     * The passwords in each allowed login's history when the user gave the access, or the first of those since they set its
     * password: an agent's change pushes out no other. Not there after a lock.
     */
    private var past = mapOf<String, Set<String>>()
    /**
     * How many passwords agents gave a login since the user last did, over several accesses, and the last of them: with
     * another one there, the user has set theirs. That one is gone after a lock or the end of the access, as a rotation's
     * passwords are; then it is the one the login has at the next look.
     */
    private val changedBy = mutableMapOf<String, ByAgents>()

    /** [dates]: those of its history when [last] was last seen there. */
    private class ByAgents(val count: Int, val last: String?, val dates: List<ULong>?) {
        /**
         * Whether [e] was given another password since, and nothing else happened to it: those dates are there under new ones.
         * Not when they are in another way, as after a merge, which can come of an agent's password too. They tell only
         * whether it is the same list as before.
         */
        fun setSince(e: Entry): Boolean {
            val was = dates ?: return false
            val now = datesOf(e)
            // With two of one second there is no telling which are new.
            return now.toSet().size == now.size && (1 until now.size).any { new -> now.size == minOf(HISTORY, was.size + new) && was.take(now.size - new) == now.drop(new) }
        }
    }
    private var grants = 0
    /** The user is being asked: one question on the screen at a time. */
    private var asking = false
    /** A tool is moving a login: where it is, is not yet what the tools know. */
    private var moving = false

    /** The logins as they are now, but while a tool moves one. Under [lock]. */
    /** Login [e] is on the site the user had it on: no agent has moved it any more. Under [lock]. */
    private fun atHome(e: Entry) { if (moved[e.id]?.site == e.host) moved.remove(e.id) }

    private fun look(s: VaultSession) {
        if (moving) return
        val now = s.contents.entries.filterNot { it.deleted }.associateBy { it.id }
        grant?.logins?.forEach { (id, a) -> now[id]?.let { e -> a.look(sitesOf(e)).takeIf { it !== a }?.let { b -> update(id) { b } } } }
        // Back where the user had it: what they do from there is theirs.
        grant?.logins?.keys?.forEach { id -> now[id]?.let { atHome(it) } }
    }

    /** [ask], unless another question is on the screen. */
    private fun <T> asked(ask: () -> T?): T? {
        synchronized(lock) { if (asking) return null; asking = true }
        try { return ask() } finally { synchronized(lock) { asking = false } }
    }

    /** Changes what is known of an allowed login, while this access holds. */
    private fun update(login: String, change: (AgentAllowed) -> AgentAllowed) = synchronized(lock) {
        val g = grant ?: return@synchronized
        val a = g.logins[login] ?: return@synchronized
        grant = g.copy(logins = g.logins + (login to change(a)))
    }

    /**
     * Whether an agent may change [e]'s password once more in this access. Its history is all there is of the password the
     * site has, if it took none of the new ones; and it may have taken any of them.
     */
    private fun mayChange(e: Entry, new: String?, seen: Int) = synchronized(lock) {
        stillUnlocked(seen)
        val a = grant?.logins?.get(e.id) ?: throw AgentFailure("That login is not one the user allowed.")
        if (a.changed >= MOST_CHANGES) throw AgentFailure(CHANGED_ENOUGH)
        if (byAgents(e) >= HISTORY) throw AgentFailure(HISTORY_YOURS)
        if (pushedOut(e, new)?.let { it in past[e.id].orEmpty() } == false) throw AgentFailure(HISTORY_FULL)
    }

    /** An agent has given login [id] the password [new]. */
    private fun changed(s: VaultSession, id: String, new: String, seen: Int) = synchronized(lock) {
        // How its history looks with that one in it.
        val e = s.contents.entries.firstOrNull { it.id == id && it.password == new }
        val kept = grant != null && locks == seen
        changedBy[id] = ByAgents((changedBy[id]?.count ?: 0) + 1, new.takeIf { kept }, e?.takeIf { kept }?.let(::datesOf))
        update(id) { it.copy(changed = it.changed + 1) }
    }

    /** How many passwords agents have given [e], as it is now, since the user last did. */
    private fun byAgents(e: Entry): Int = synchronized(lock) {
        val c = changedBy[e.id] ?: return 0
        if (if (c.last != null) c.last != e.password else c.setSince(e)) { changedBy.remove(e.id); return 0 }
        changedBy[e.id] = ByAgents(c.count, e.password, datesOf(e))
        return c.count
    }

    /** A new access to these logins, as the user saw them and as they are [now]. Under [lock]. */
    private fun keepPast(seen: List<Entry>, now: Map<String, Entry>) {
        val first = past
        past = seen.associate { e -> e.id to (first[e.id]?.takeIf { byAgents(now[e.id] ?: e) > 0 } ?: e.passwordHistory.map { it.password }.toSet().also { byAgents(now[e.id] ?: e) }) }
        changedBy.replaceAll { id, c -> if (id in past) c else ByAgents(c.count, null, c.dates) }
    }

    /** No password is kept that no page is to get. Under [lock]. */
    private fun forgetPasswords() {
        past = emptyMap()
        changedBy.replaceAll { _, c -> ByAgents(c.count, null, c.dates) }
    }

    /** The logins as the user had them, before an agent changed any. */
    private fun known(entries: List<Entry>): Map<String, AgentAllowed> = synchronized(lock) {
        entries.mapNotNull { e -> usersName(e)?.let { e.id to AgentAllowed(e.host, it, emptySet()) } }.toMap() + moved + grant?.logins.orEmpty()
    }

    /** The user's name for [e], if the one it has is an agent's. */
    private fun usersName(e: Entry): String? = named[e.id]?.takeIf { it.second == e.username }?.first

    /** An agent changed login [id]'s name from [was] to [given]. */
    private fun name(id: String, was: String, given: String) = synchronized(lock) {
        setName(id, named[id]?.takeIf { it.second == was }?.first ?: was, given)
    }

    /** Login [id] is [given] by an agent, and was the user's [users]. */
    private fun setName(id: String, users: String, given: String) = synchronized(lock) {
        named.remove(id)
        if (users != given) named[id] = users to given
    }

    /** The agent changes where the login is: how the user had it is kept. */
    private fun remember(login: String) = synchronized(lock) {
        grant?.logins?.get(login)?.let { moved.putIfAbsent(login, it) }
    }

    /** [e] as the user allows it now, [after] it as it is once they have answered: an agent can move it while they read. */
    private fun allow(e: Entry, after: Entry?): AgentAllowed {
        val users = usersName(e)
        if (users == null) named.remove(e.id)
        val before = moved[e.id]?.takeIf { m -> !m.had(e) || (after != null && !m.had(after)) }
        if (before == null) { moved.remove(e.id); 
            // Not its alternate sites: any program could add one in a released version, and the vault does not say who did.
            return AgentAllowed(e.host, users ?: e.username, setOfNotNull(com.vulti.engine.loginSite(e.host)), at = sitesOf(e))
        }
        return AgentAllowed(before.site, before.username, before.sites, at = sitesOf(e), known = before.known + alternateSites(e))
    }

    // ------------------------------------------------------------------ grant

    /** Asks the user, in the app, which logins the agent may change. */
    /** How often the vault locked. A lock wipes the passwords here, and none a call has read before it is remembered after it. Under [lock]. */
    private var locks = 0

    /** Under [lock]: no lock since there were [seen]. */
    private fun stillUnlocked(seen: Int) { if (locks != seen) throw AgentFailure(LOCKED) }

    private fun locks(): Int = synchronized(lock) { locks }

    fun requestAccess(reason: String): Pair<List<AgentLogin>, Long> {
        val s = session() ?: throw AgentFailure(LOCKED)
        val entries = s.contents.entries
        val all = logins(entries, clock(), known(entries))
        if (all.isEmpty()) throw AgentFailure("This vault has no logins with a password.")
        val suggested = all.filter { it.weak || it.reused || it.old }.map { it.id }.toSet()
        val choice = asked { approve(AgentAsk(reason.take(500), all, suggested)) }
        if (choice == null || choice.ids.isEmpty()) throw AgentFailure("The user did not allow it.")
        // The vault may have locked while the user looked.
        val seen = locks()
        if (session() !== s) throw AgentFailure(LOCKED)
        val minutes = choice.minutes.coerceIn(1, MAX_MINUTES)
        val picked = choice.ids.intersect(all.map { it.id }.toSet())
        val after = s.contents.entries.filterNot { it.deleted }.associateBy { it.id }
        val over: List<Rotation>
        val g = synchronized(lock) {
            stillUnlocked(seen)
            // As the user saw them: before the question, not after it.
            keepPast(entries.filter { it.id in picked }, after)
            val logins = entries.filter { it.id in picked }.associate { it.id to allow(it, after[it.id]) }
            // The rotations of the logins picked again go on. The others end, and so do those from before a lock.
            val sameUnlock = grant?.session === s
            over = rotations.values.filter { !sameUnlock || it.entryId !in picked }
            over.forEach { rotations.remove(it.id) }
            Grant(logins, clock() + minutes * 60_000L, s.slot.name, s, ++grants).also { grant = it; made.clear() }
        }
        over.filter { it.open && !it.siteMayHaveIt }.forEach { throwAway(s, it.record) }
        changed(g)
        return all.filter { it.id in g.ids } to g.until
    }

    /** Ends the grant. Open rotations stay pending saves. */
    fun end() {
        val s = session()
        val away = synchronized(lock) {
            if (grant == null && rotations.isEmpty()) return
            val away = endUnfilled()
            grant = null
            rotations.clear()
            made.clear()
            forgetPasswords()
            away
        }
        s?.let { away.forEach { r -> throwAway(it, r) } }
        changed(null)
    }

    /**
     * The vault locked: the rotations let go of their passwords. What has to be thrown away is, at the next unlock, which
     * ends them all.
     */
    fun locked() = synchronized(lock) { rotations.replaceAll { _, r -> r.copy(current = "", new = "") }; forgetPasswords(); locks++ }

    /** The session, while the grant holds. */
    private fun granted(): Pair<VaultSession, Grant> {
        var g = grant ?: throw AgentFailure("No access yet: call vulti_request_access first.")
        if (clock() >= g.until) { end(); throw AgentFailure("Access ended: its time ran out. Ask again.") }
        // Locked: the grant waits for the next unlock.
        val s = session() ?: throw AgentFailure(LOCKED)
        if (s !== g.session) {
            if (s.slot.name != g.vault) { end(); throw AgentFailure("Access ended: another vault is open. Ask again.") }
            // Unlocked again: rotations begun before the lock end; those that
            // filled a change form stay pending saves for the user.
            val away = synchronized(lock) {
                val now = grant ?: throw AgentFailure("No access yet: call vulti_request_access first.")
                // Another call can have taken it on since [g] was read (a page's question runs beside a tool), and begun
                // a rotation: that is not one from before the lock.
                g = if (now.session === s) now else now.copy(session = s)
                if (now.session === s) return@synchronized emptyList<String>()
                grant = g
                endUnfilled().also { rotations.clear() }
            }
            away.forEach { throwAway(s, it) }
        }
        synchronized(lock) { tidyChecks(); look(s) }
        g = grant ?: g
        // A rotation left with no change form filled (its agent stopped): its new password goes.
        synchronized(lock) { endUnfilled(clock() - ABANDON_MS) }.forEach { throwAway(s, it) }
        return s to g
    }

    private fun throwAway(s: VaultSession, record: String) {
        val p = s.contents.pending.firstOrNull { it.record == record } ?: return
        // One that cannot be now stays in Review, for the user.
        if (runCatching { s.resolve(p, SaveResolution.Reject) }.isSuccess) settled(record)
    }

    /** The login the save [record] was made for, if the app knows. */
    fun madeFor(record: String): String? = synchronized(lock) { madeFor[record] }

    private fun settled(record: String) = synchronized(lock) { madeFor.remove(record) }

    /** Ends [login]'s sign-in checks. Of those that are over, the last one alone is kept, for its status. Under [lock]. */
    private fun endChecks(login: String) {
        val checks = rotations.values.filter { it.check && it.entryId == login }
        checks.dropLast(1).forEach { rotations.remove(it.id) }
        checks.lastOrNull()?.takeIf { it.open }?.let { rotations[it.id] = it.over(State.ABORTED) }
    }

    /** The checks whose time ran out let go of their password. Under [lock]. */
    private fun tidyChecks() {
        val now = clock()
        rotations.values.filter { it.check && it.current.isNotEmpty() && (it.armedUntil ?: 0) <= now }.forEach { rotations[it.id] = it.copy(current = "") }
    }

    /**
     * Ends the open rotations (begun before [startedBefore]) whose new password no form got, and gives their pending
     * saves, to be thrown away. Call with [lock] held, and throw away after it: a page that asks meanwhile gets nothing.
     */
    private fun endUnfilled(startedBefore: Long = Long.MAX_VALUE): List<String> {
        val gone = rotations.values.filter { it.open && !it.siteMayHaveIt && it.startedAt < startedBefore }
        gone.forEach { rotations[it.id] = it.over(State.ABORTED) }
        return gone.map { it.record }
    }

    /**
     * An allowed login's site, for a site that moved (SPEC.md 6.22): the
     * address as the Edit form takes it, its host the new site and a page
     * with a path its login page. Returns the old and new site.
     */
    fun setSite(loginId: String, url: String): JsonObject {
        var (s, e) = editable(loginId)
        val host = com.vulti.engine.siteToHost(url)?.let { com.vulti.engine.withoutWww(it) }
            ?.takeIf { !it.contains(' ') && (it.contains('.') || it == "localhost") }
            ?: throw AgentFailure("url is not a site: give an address like https://login.example.com/ or example.com.")
        val to = com.vulti.engine.loginSite(host)
        if (host != e.host && (to == null || to != com.vulti.engine.loginSite(e.host))) {
            noneWaits(s, e, host, e.username)
            val now = confirmMove(e, to ?: host)
            s = now.first; e = now.second
        }
        noneWaits(s, e, host, e.username)
        try { notTaken(s, e, host, e.username) } catch (why: AgentFailure) {
            // Asked about again, and counted as a question with no yes: this tells that the user has a login there.
            val site = to ?: host
            update(loginId) { if (site in it.confirmed) it.copy(confirmed = it.confirmed - site, asked = it.asked + 1) else it }
            throw why
        }
        val page = try { uniffi.vulti_ffi.normalizeLoginUrl(url, host) } catch (x: Exception) { null }
        val old = com.vulti.engine.agentPage(e) ?: "https://${e.host}/"
        if (host != e.host || page != e.loginUrl) {
            val left = com.vulti.engine.loginSite(e.host)
            // An address with no site of its own (one with a port) is left too.
            if (left != to) {
                remember(loginId)
                // A yes is for as long as the login is there.
                if (left != null) update(loginId) { it.copy(confirmed = it.confirmed - left) }
            }
            synchronized(lock) { moving = true }
            try {
                val moved = s.edit(e, host, e.username, e.password, e.notes, e.quick, e.totp, loginUrl = page, altHosts = e.altHosts - host, asRead = true)
                update(loginId) { it.copy(at = sitesOf(moved)) }
                synchronized(lock) { atHome(moved) }
            } finally { synchronized(lock) { moving = false } }
            // Where the user allowed it to be: theirs, at the next access too.
            synchronized(lock) { if (grant?.logins?.get(loginId)?.confirmed?.contains(to ?: host) == true) moved.remove(loginId) }
        }
        return mapOf("login_id" to loginId, "old" to old, "new" to (page ?: "https://$host/"))
    }

    /** An allowed login's username: a truncated, mistyped or placeholder one fixed. Returns the old and new. */
    fun setUsername(loginId: String, username: String): JsonObject {
        val (s, e) = editable(loginId)
        val u = username.trim()
        if (u.length > 500 || '\n' in u) throw AgentFailure("A username is one line, 500 characters at most.")
        if (u != e.username) {
            mayName(s, e, u)
            s.edit(e, e.host, u, e.password, e.notes, e.quick, e.totp, asRead = true)
            name(loginId, e.username, u)
        }
        return mapOf("login_id" to loginId, "old" to e.username, "new" to u)
    }

    /** A live login the grant allows, with no rotation open (it would save the old site and username back). */
    private fun editable(loginId: String): Pair<VaultSession, Entry> {
        val (s, e) = allowed(loginId)
        if (e.item != null || e.file != null) throw AgentFailure("No such login.")
        if (synchronized(lock) { rotations.values.any { it.entryId == loginId && it.holds } }) throw AgentFailure("A rotation of this login is open: commit or abort it first.")
        return s to e
    }

    /** The sites of [e] whose pages asked while it was armed, and got nothing because the user has yet to allow them. */
    private fun newSitesAsked(e: Entry): List<String> {
        val asked = synchronized(lock) { rotations.values.filter { it.entryId == e.id }.flatMap { it.needs }.toSet() }
        return sitesOf(e).filter { it in asked }
    }

    /**
     * Asks the user whether [login] may be on [site]: the access it was asked in, and their answer. Null: they allowed it
     * already. A failure when they said no, or were asked often enough.
     */
    private fun askAbout(login: String, site: String, host: String): Pair<Grant, Boolean?>? {
        val g = grant
        val a = g?.logins?.get(login) ?: throw AgentFailure("That login is not one the user allowed.")
        if (a.mayFillOn(site)) return null
        if (site in a.refused) throw AgentFailure(notAllowedOn(a, site))
        if (a.asked >= MOST_ASKED) throw AgentFailure(askedEnough(a, site))
        var shown = false
        val answer = asked { shown = true; confirm(AgentNewSite(a.username, if (site in a.left) host else a.site, site)) }
        // Closing a question is an answer in the end: an agent that asks until it gets the one it wants, for the same
        // site or another, is not let to.
        if (shown && answer != true) synchronized(lock) { if (grant?.number == g.number) update(login) { it.copy(asked = it.asked + 1) } }
        return g to answer
    }

    /** Refuses, for a question that got no answer: in the words of the last one there is, or in [words]. */
    private fun unanswered(login: String, site: String, words: (AgentAllowed) -> String): Nothing {
        val a = grant?.logins?.get(login) ?: throw AgentFailure("That login is not one the user allowed.")
        throw AgentFailure(if (a.asked >= MOST_ASKED) askedEnough(a, site) else words(a))
    }

    /** Whether an agent may choose this username for [e]. Which others its site has is not for it to find out by trying one after the other. */
    private fun mayName(s: VaultSession, e: Entry, username: String) {
        noneWaits(s, e, e.host, username)
        if (username == e.username) return
        synchronized(lock) {
            if ((grant?.logins?.get(e.id)?.names ?: 0) >= MOST_NAMES) throw AgentFailure(NOT_DONE)
            update(e.id) { it.copy(names = it.names + 1) }
        }
        notTaken(s, e, e.host, username)
    }

    /**
     * Whether [e] may get this site and username: its new password that an agent made is found by those it has, and dropped
     * when no login has them. So is an edit with a 2FA setup key: of two with no login one key is left. [but]: not the edit
     * that is being kept.
     */
    private fun noneWaits(s: VaultSession, e: Entry, host: String, username: String, but: String? = null) {
        if (host == e.host && username == e.username) return
        val mine = synchronized(lock) { madeFor.filterValues { it == e.id }.keys.toSet() }
        if (s.contents.pending.any { it.agentChange && (e.id in it.matches || it.record in mine) }) throw AgentFailure(NEW_WAITS)
        if (s.contents.pending.any { "totp" in it.changes && it.record != but && e.id in it.matches }) throw AgentFailure(CODE_WAITS)
    }

    /**
     * Whether no other login has this site and username: of two with the same ones the engine can take one for a copy of the
     * other, and delete it. One that is not in the access is not told of.
     */
    private fun notTaken(s: VaultSession, e: Entry, host: String, username: String) {
        val site = com.vulti.engine.loginSite(host) ?: return
        fun has(x: Entry) = x.username == username && com.vulti.engine.loginSite(x.host) == site
        val same = s.contents.entries.filter { it.id != e.id && !it.deleted && it.item == null && it.file == null && it.passkey == null && has(it) }
        if (has(e) || same.isEmpty()) return
        throw AgentFailure(if (same.all { it.id in grant?.ids.orEmpty() }) NAME_TAKEN else NOT_DONE)
    }

    /**
     * Before a tool moves login [e] to [site], which it is not on: asks the user, unless it is one of its own. The user's
     * Get and AutoFill go where the login goes. The login as it is after the answer.
     */
    private fun confirmMove(e: Entry, site: String): Pair<VaultSession, Entry> {
        val (g, answer) = askAbout(e.id, site, e.host) ?: return editable(e.id)
        // The question can have taken minutes.
        val now = editable(e.id)
        val a = grant?.takeIf { it.number == g.number && now.second.host == e.host }?.logins?.get(e.id)
            ?: throw AgentFailure("The access or the login changed while the user was asked. Ask again.")
        when (answer) {
            true -> update(e.id) { it.confirm(site) }
            false -> { update(e.id) { it.copy(refused = it.refused + site) }; throw AgentFailure(notAllowedOn(a, site)) }
            null -> unanswered(e.id, site) { "Nothing is moved yet: ${it.why(site)}. Only the user can allow it on $site, in the Vulti app, and they have not. Ask them, then call this again." }
        }
        return now
    }

    /**
     * Whether the password of [login] may go to [host]'s site: asks the user about it if it is new, and about those of
     * its alternate sites that [asked]. The question can take minutes: true if there was one, and everything read
     * before it is to be read again.
     */
    private fun confirm(login: String, host: String, asked: List<String>): Boolean {
        var answered = false
        val own = com.vulti.engine.loginSite(host)
        for (site in listOfNotNull(own) + (asked - setOfNotNull(own))) {
            val (g, answer) = try { askAbout(login, site, host) } catch (e: AgentFailure) { if (site == own) throw e else null } ?: continue
            val a = g.logins.getValue(login)
            answered = true
            // The access may have ended meanwhile, and the login moved.
            val (s, now) = granted()
            val there = s.contents.entries.any { it.id == login && !it.deleted && site in sitesOf(it) }
            if (now.number != g.number || !there) throw AgentFailure("The access or the login changed while the user was asked. Ask again.")
            when (answer) {
                true -> {
                    update(login) { it.confirm(site) }
                    if (site == own) synchronized(lock) { moved.remove(login) }
                }
                false -> {
                    update(login) { it.copy(refused = it.refused + site) }
                    if (site == own) throw AgentFailure(notAllowedOn(a, site))
                }
                null -> if (site == own) unanswered(login, site) { "Nothing is filled yet: this login was on ${it.site} when the user gave you access, and is on $site now. Only the user can allow its password on a new site, in the Vulti app, and they have not. Ask them, then call this again." }
            }
        }
        return answered
    }

    private fun allowed(loginId: String): Pair<VaultSession, Entry> {
        val (s, g) = granted()
        if (loginId !in g.ids) throw AgentFailure("That login is not one the user allowed.")
        val e = s.contents.entries.firstOrNull { it.id == loginId && !it.deleted } ?: throw AgentFailure("No such login.")
        return s to e
    }

    fun logins(): List<AgentLogin> {
        val (s, g) = granted()
        val entries = s.contents.entries
        return logins(entries, clock(), known(entries)).filter { it.id in g.ids }
    }

    /** The 2FA a site uses when it is not a code Vulti holds (SPEC.md 6.28); an empty method clears it. */
    fun setSecondFactor(loginId: String, method: String, detail: String): JsonObject {
        val (s, e) = allowed(loginId)
        val f = if (method.isEmpty()) null else {
            if (method !in uniffi.vulti_ffi.secondFactorMethods()) throw AgentFailure("second_factor is one of " + uniffi.vulti_ffi.secondFactorMethods().joinToString(", "))
            SecondFactor(method, detail.trim())
        }
        val saved = s.setSecondFactor(e, f, asRead = true)
        return buildMap {
            put("login_id", loginId)
            saved.secondFactor?.let { put("second_factor", it.method); put("second_factor_detail", it.detail) }
        }
    }

    /** Label an allowed login (SPEC.md 6.29), or "" to clear it. */
    fun setLabel(loginId: String, label: String): JsonObject {
        val (s, e) = allowed(loginId)
        val clean = uniffi.vulti_ffi.cleanLabel(label) ?: throw AgentFailure("label is one of " + uniffi.vulti_ffi.loginLabels().joinToString(", ") +
            ", one of the user's own (24 characters at most), or empty to clear it")
        if (e.label != clean) s.setLabel(e, clean, asRead = true)
        return mapOf("login_id" to loginId, "label" to clean)
    }

    /**
     * A note on an allowed login. [add]: one line under its notes. [replace]:
     * all of the notes, only with [was] the notes as vulti_list_logins gave them.
     */
    fun note(loginId: String, add: String?, replace: String?, was: String?): JsonObject {
        val (s, e) = allowed(loginId)
        if ((add == null) == (replace == null)) throw AgentFailure("Give add (a line to append) or replace, not both.")
        val notes = if (add != null) {
            val line = add.split(Regex("\\s+")).filter { it.isNotEmpty() }.joinToString(" ")
            if (line.isEmpty()) throw AgentFailure("Empty note.")
            if (line.length > AGENT_NOTE_LINE_MAX) throw AgentFailure("A note line is $AGENT_NOTE_LINE_MAX characters at most.")
            uniffi.vulti_ffi.withNoteLine(e.notes, line)
        } else {
            if (was == null || was != e.notes) throw AgentFailure("Read the notes with vulti_list_logins first and pass them, unchanged, as was: replace is only for notes you have read.")
            replace ?: ""
        }
        if (notes != e.notes) s.edit(e, e.host, e.username, e.password, notes, e.quick, e.totp, asRead = true)
        return mapOf("login_id" to loginId, "notes" to notes)
    }

    /** A new secret key (Private key, API key) or Secure note; not part of the grant. */
    fun addSecret(type: String, title: String, text: String): JsonObject {
        val (s, _) = granted()
        val t = title.trim()
        if (t.isEmpty()) throw AgentFailure("It needs a title.")
        if (t.length > 200) throw AgentFailure("A title is 200 characters at most.")
        if (text.isBlank()) throw AgentFailure("Empty note.")
        if (text.length > AGENT_NOTE_MAX) throw AgentFailure("It is $AGENT_NOTE_MAX characters at most.")
        val e = addSecretEntry(s, type, t, text)
        synchronized(lock) { made += e.id }
        return mapOf("entry_id" to e.id, "title" to t, "type" to type)
    }

    /**
     * Moves what an allowed login holds in its notes (or its username) into a
     * new secret key or secure note, all of it or [part], then takes it out of
     * the login's notes, or retires the login. Inside the app: the agent
     * passes no value ([part] is text it already read).
     */
    fun moveSecret(loginId: String, type: String, from: String, part: String?, title: String?, retire: Boolean): JsonObject {
        if (type !in SECRET_TYPES && type != "Code") throw AgentFailure("type is one of: ${(SECRET_TYPES + "Code").joinToString(", ")}.")
        val (s, e) = allowed(loginId)
        if (e.item != null || e.file != null) throw AgentFailure("That is not a login.")
        if (from != "notes" && from != "username") throw AgentFailure("from is notes or username.")
        if (synchronized(lock) { rotations.values.any { it.entryId == loginId && it.holds } }) throw AgentFailure("A rotation of this login is open: commit or abort it first.")
        val field = if (from == "notes") e.notes else e.username
        val moved = if (!part.isNullOrEmpty()) {
            if (part !in field) throw AgentFailure("part is not in the login's $from: pass text exactly as vulti_list_logins gave it.")
            part
        } else field
        if (moved.isBlank()) throw AgentFailure("Nothing to move: the $from is empty.")
        // A 2FA setup key in the notes becomes the login's own code, which Vulti then fills.
        if (type == "Code") {
            if (from != "notes") throw AgentFailure("A code is moved from the notes.")
            if (retire) throw AgentFailure("A code stays with its login: retire is not taken with Code.")
            if (e.totp != null) throw AgentFailure("The login has a code already: nothing was moved.")
            val code = setupKey(moved, e.host, e.username)
                ?: throw AgentFailure("That is not a 2FA setup key (base32, 16 characters or more, or an otpauth:// address): nothing was moved.")
            val login = s.edit(e, e.host, e.username, e.password, notesWithout(e.notes, moved), e.quick, code, asRead = true)
            return mapOf("login_id" to loginId, "type" to type, "moved_characters" to moved.length, "notes_left" to login.notes.isNotEmpty())
        }
        // A password saved as the username: it leaves it, empty until the user puts the real one in.
        val username = if (from == "notes" || retire) e.username else if (moved == field) "" else field.replace(moved, "").trim()
        mayName(s, e, username)
        val fallback = listOf(e.host, if (from == "notes") e.username else "").filter { it.isNotEmpty() }.joinToString(" · ")
        val name = title?.trim().orEmpty()
        val noteTitle = if (name.isNotEmpty()) name.take(200) else fallback.ifEmpty { "Moved from a login" }
        val made = addSecretEntry(s, type, noteTitle, moved)
        synchronized(lock) { this.made += made.id }
        // Taken out of the login, and the login retired, in one change: it is all done, or none of it.
        val t = maxOf((clock() / 1000).toULong(), e.updatedAt + 1u)
        var login = e
        if (from == "notes") login = login.copy(notes = notesWithout(field, moved))
        login = login.copy(username = username)
        if (retire && e.retiredAt == 0uL) login = login.copy(retiredAt = t)
        // The user's own name is not remembered: a secret was in it.
        val users = usersName(e).orEmpty()
        if (login != e) try { s.save(login.copy(updatedAt = t), e) } catch (x: Exception) { throw halfDone(made.id) }
        if (login.username != e.username) setName(loginId, users, login.username)
        return mapOf("entry_id" to made.id, "title" to noteTitle, "type" to type, "moved_characters" to moved.length,
            "notes_left" to login.notes.isNotEmpty(), "retired" to (retire || login.retiredAt != 0uL),
            "username_cleared" to (from == "username" && !retire && login.username.isEmpty()))
    }

    private fun notesWithout(notes: String, moved: String): String {
        var left = if (moved == notes) "" else notes.replace(moved, "")
        while ("\n\n\n" in left) left = left.replace("\n\n\n", "\n\n")
        return left.trim()
    }

    /** A 2FA setup key: an otpauth:// address, or base32 of 16 characters or more. Null for anything else. */
    private fun setupKey(text: String, issuer: String, account: String): uniffi.vulti_ffi.Totp? {
        val t = text.trim()
        if (t.lowercase().startsWith("otpauth://")) return runCatching { uniffi.vulti_ffi.parseOtpauth(t) }.getOrNull()
        val key = t.uppercase().filter { it != ' ' && it != '-' }.trimEnd('=')
        if (key.length < 16 || !key.all { it in 'A'..'Z' || it in '2'..'7' }) return null
        return runCatching { uniffi.vulti_ffi.totpFromSecret(key, issuer, account) }.getOrNull()
    }

    /**
     * A login that is not a web account (a wallet's or a network's password)
     * as a secret key or secure note (SPEC.md 6.22): its password, username,
     * site and notes go into the new entry, and the login is retired.
     */
    fun convert(loginId: String, type: String, title: String?): JsonObject {
        if (type !in SECRET_TYPES) throw AgentFailure("type is one of: ${SECRET_TYPES.joinToString(", ")}.")
        val (s, e) = editable(loginId)
        if (e.password.isEmpty()) throw AgentFailure("The login has no password to convert.")
        val name = title?.trim().orEmpty()
        val fallback = e.label.ifEmpty { listOf(e.host, e.username).filter { it.isNotEmpty() }.joinToString(" · ") }
        val entryTitle = if (name.isNotEmpty()) name.take(200) else fallback.ifEmpty { "Converted login" }
        val about = listOfNotNull(e.username.takeIf { it.isNotEmpty() }?.let { "Username: $it" }, e.host.takeIf { it.isNotEmpty() }?.let { "Site: $it" })
            .joinToString("\n")
        val rest = listOf(about, e.notes).filter { it.isNotEmpty() }.joinToString("\n\n")
        val made = if (type == "Secure note") s.addItem("note", entryTitle, emptyMap(), listOf("Password: ${e.password}", rest).filter { it.isNotEmpty() }.joinToString("\n\n"))
            else s.addItem("secret", entryTitle, mapOf("type" to type, "secret" to e.password), rest)
        synchronized(lock) { this.made += made.id }
        try { s.setRetired(e, true, asRead = true) } catch (x: Exception) { throw halfDone(made.id) }
        return mapOf("entry_id" to made.id, "title" to entryTitle, "type" to type, "login_id" to loginId, "retired" to true)
    }

    private fun addSecretEntry(s: VaultSession, type: String, title: String, text: String): Entry {
        if (type !in SECRET_TYPES) throw AgentFailure("type is one of: ${SECRET_TYPES.joinToString(", ")}.")
        return if (type == "Secure note") s.addItem("note", title, emptyMap(), text)
        else s.addItem("secret", title, mapOf("type" to type, "secret" to text), "")
    }

    /** Retire an allowed login that is no longer used (SPEC.md 6.28). */
    fun retire(loginId: String): JsonObject {
        val (s, e) = allowed(loginId)
        if (e.retiredAt != 0uL) return mapOf("login_id" to loginId, "retired" to true)
        if (synchronized(lock) { rotations.values.any { it.entryId == loginId && it.holds } }) throw AgentFailure("A rotation of this login is open: commit or abort it first.")
        s.setRetired(e, true, asRead = true)
        return mapOf("login_id" to loginId, "retired" to true)
    }

    // --------------------------------------------------------------- rotation

    /**
     * [index]: which password the site still has, 0 the login's, 1 the one before it (as when a new one was kept in
     * Vulti but never reached the site), up to 4. The fills use that one as the current password.
     */
    fun start(loginId: String, style: AgentPasswordStyle, index: Int = 0): Rotation {
        if (index !in 0..4) throw AgentFailure("password_index is 0 to 4.")
        val seen = locks()
        val (s, entry) = allowed(loginId)
        val access = grant?.number
        if (entry.host.isEmpty() || entry.password.isEmpty()) throw AgentFailure("No such login.")
        val current = (listOf(entry.password) + entry.passwordHistory.map { it.password }).getOrNull(index)
        if (current.isNullOrEmpty()) throw AgentFailure("This login has no password at that index in its history.")
        mayChange(entry, null, seen)
        val earlier = synchronized(lock) {
            endChecks(loginId)
            rotations.values.filter { it.entryId == loginId && it.holds }
        }
        for (r in earlier) {
            synchronized(lock) {
                val now = rotations[r.id] ?: return@synchronized
                // A form was filled: the site may have the new password already.
                if (now.state == State.FILLED || now.siteMayHaveIt) throw AgentFailure("Rotation ${r.id} for this login has filled a form: commit or abort it first.")
                rotations[r.id] = now.copy(state = State.ABORTED, armedUntil = null)
            }
            settle(r.id, commit = false, s)
        }
        val password = style.generate()
        val t = (clock() / 1000).toULong()
        // A locked Add for the same site and username: its Update changes only the password.
        // Flagged on every device: the site has not taken it yet.
        val proposal = Entry(com.vulti.engine.newEntryId(), entry.host, entry.username, password, "", entry.quick, t, t, false, agentChange = true)
        val contents = s.propose(proposal)
        val pending = contents.pending.firstOrNull { it.password == password && entry.id in it.matches }
            ?: throw AgentFailure("Vulti could not hold the new password; nothing was changed.")
        val r = Rotation(hex(8), entry.id, entry.host, entry.username, current, password, pending.record, startedAt = clock())
        // Meanwhile the access may have ended, or another call begun one.
        val still = synchronized(lock) {
            val still = locks == seen && session() === s && grant?.number == access && loginId in grant?.ids.orEmpty() &&
                rotations.values.none { it.entryId == loginId && it.holds }
            if (still) { rotations[r.id] = r; madeFor[r.record] = loginId }
            still
        }
        if (!still) {
            throwAway(s, r.record)
            throw AgentFailure("The access or the login changed meanwhile; nothing was started. Ask again.")
        }
        // Review learns the save is held (no Update for it).
        changed(grant)
        return r
    }

    // ---------------------------------------------- sign-in checks and pending saves

    /** The login and the password a sign-in check fills. */
    private fun passwordFor(loginId: String, index: Int, pending: Boolean): Pair<Entry, String> {
        val (s, entry) = allowed(loginId)
        if (entry.host.isEmpty() || entry.item != null || entry.file != null) throw AgentFailure("No such login.")
        if (synchronized(lock) { rotations.values.any { it.entryId == loginId && it.holds } }) throw AgentFailure("A rotation of this login is open: use its own vulti_arm_fill.")
        val password = if (pending) {
            s.contents.pending.filter { loginOf(s, it) == loginId && !it.retire && it.password.isNotEmpty() }.maxByOrNull { it.savedAt }?.password
                ?: throw AgentFailure("This login has no pending new password.")
        } else {
            (listOf(entry.password) + entry.passwordHistory.map { it.password }).getOrNull(index)?.takeIf { it.isNotEmpty() }
                ?: throw AgentFailure("This login has no password at that index in its history.")
        }
        return entry to password
    }

    /**
     * One sign-in fill on the login's site in the next two minutes, with a password Vulti holds: [index] 0 the
     * login's, 1 the one before it, up to 4; or [pending], the newest pending save's for it. No new password,
     * nothing to commit: it tells which one the site takes.
     */
    fun checkSignin(loginId: String, index: Int, pending: Boolean): Rotation {
        if (index !in 0..4) throw AgentFailure("password_index is 0 to 4.")
        var seen = locks()
        var (entry, password) = passwordFor(loginId, index, pending)
        if (confirm(loginId, entry.host, newSitesAsked(entry))) {
            seen = locks()
            val again = passwordFor(loginId, index, pending)
            entry = again.first; password = again.second
        }
        val r = Rotation(hex(8), entry.id, entry.host, entry.username, password, "", "", state = State.ARMED, form = "login",
            armedUntil = clock() + ARM_MS, startedAt = clock(), check = true)
        synchronized(lock) {
            stillUnlocked(seen)
            endChecks(loginId)
            rotations[r.id] = r
        }
        return r
    }

    /**
     * The login a pending save is for, if the user allowed it: an agent can make a login look like another one
     * (vulti_set_site, vulti_set_username).
     */
    private fun loginOf(s: VaultSession, p: uniffi.vulti_ffi.PendingSave): String? {
        val g = grant ?: return null
        // A rotation's is its login's, whatever either looks like now.
        synchronized(lock) { madeFor[p.record] }?.let { return it.takeIf { id -> id in g.ids } }
        // One that is for another login too is not the agent's to settle.
        if (p.matches.isEmpty() || !p.matches.all { it in g.ids }) return null
        val login = p.matches.first()
        val a = g.logins[login] ?: return null
        val e = s.contents.entries.firstOrNull { it.id == login && !it.deleted } ?: return null
        // Nor is one made for the name or the site the login has only since the user gave the access: a browser's, or an
        // agent's that the app no longer knows the login of (it was started again since, or another device's agent made it).
        val asItWas = e.username == a.username && com.vulti.engine.loginSite(e.host) == com.vulti.engine.loginSite(a.site)
        val asKnown = p.username == a.username && com.vulti.engine.loginSite(p.host) in a.known
        return login.takeIf { asItWas || asKnown }
    }

    /** The pending saves for logins the user allowed (no passwords). */
    fun pendingList(): List<JsonObject> {
        val (s, _) = granted()
        val rots = synchronized(lock) { rotations.values.toList() }
        return s.contents.pending.mapNotNull { p ->
            val login = loginOf(s, p) ?: return@mapNotNull null
            val rot = rots.firstOrNull { it.record == p.record }
            val source = when {
                rot != null -> "rotation ${rot.id} (${rot.state.word})"
                p.agentChange -> "an agent's rotation (ended)"
                p.retire -> "a retire"
                p.editOf != null -> "an edit"
                else -> "a sign-in or sign-up in the browser"
            }
            mapOf("pending_id" to p.record, "login_id" to login, "site" to p.host, "username" to p.username,
                "agent_change" to p.agentChange, "source" to source, "saved_at" to p.savedAt.toLong(),
                "kind" to (if (p.retire) "retire" else if (p.editOf != null) "edit" else "password"))
        }
    }

    /**
     * Keeps or discards a pending save for a login the user allowed. An agent's new password is kept only with
     * [siteTookIt] (the site showed it took it); an open rotation's is settled by commit or abort.
     */
    fun settlePending(pendingId: String, keep: Boolean, siteTookIt: Boolean): JsonObject {
        val seen = locks()
        val (s, _) = granted()
        val p = s.contents.pending.firstOrNull { it.record == pendingId } ?: throw AgentFailure("No such pending save.")
        val login = loginOf(s, p) ?: throw AgentFailure("That pending save is not for a login the user allowed.")
        synchronized(lock) { rotations.values.firstOrNull { it.record == pendingId && it.open } }?.let {
            throw AgentFailure("That is rotation ${it.id}'s new password: commit or abort the rotation.")
        }
        // Discarded, it would be nowhere: an agent does not do that to one a page had. The browser's were typed into one, and
        // an edit's goes from the extension into the page's form; an agent's was in none only if its rotation is known
        // still and says so. Nor to an edit that leaves the password as it is: a 2FA setup key saved while locked is one.
        if (!keep && p.editOf != null && p.keepsPassword && !p.retire)
            throw AgentFailure("The user made this edit, and what it holds may be nowhere else, such as a 2FA setup key a site has by now: only the user may discard it, in Vulti's Review, where it stays. Tell the user which login.")
        if (!keep && !p.retire && synchronized(lock) { rotations.values.firstOrNull { it.record == pendingId } }?.siteMayHaveIt != false)
            throw AgentFailure("A page may have had this password, and the site may have taken it: only the user may discard it, in Vulti's Review, where it stays. Tell the user which login.")
        if (keep && p.agentChange && !siteTookIt) throw AgentFailure("An agent's new password: keep it only once the site showed it took it (site_took_it: true); otherwise discard it.")
        val e = s.contents.entries.firstOrNull { it.id == login && !it.deleted }
        // A code has no history: the one written over would be nowhere.
        if (keep && !p.retire && e != null && "totp" in p.changes &&
            (e.totp != null || s.contents.pending.any { it.record != p.record && login in it.matches && "totp" in it.changes }))
            throw AgentFailure("This edit holds a 2FA setup key, and the login has one already or another waits. Only one of them works on the site, and Vulti does not know which: only the user may choose, in Vulti's Review, where it stays. Tell the user which login.")
        if (keep && p.editOf != null && !p.retire && e != null) { noneWaits(s, e, p.host, p.username, but = p.record); notTaken(s, e, p.host, p.username) }
        val changes = keep && !p.retire && !p.keepsPassword && e != null && e.password != p.password
        if (changes) mayChange(e!!, p.password, seen)
        // An edit may name another site.
        if (keep && p.editOf != null) remember(login)
        s.resolve(p, if (keep) SaveResolution.Update(login) else SaveResolution.Reject)
        if (changes) changed(s, login, p.password, seen)
        settled(pendingId)
        return mapOf("pending_id" to pendingId, "login_id" to login, "settled" to (if (keep) "kept" else "discarded"))
    }

    /** Retires an entry this grant's agent made (a secret key or note made by mistake). Nothing is deleted. */
    fun retireMade(entryId: String): JsonObject {
        val (s, _) = granted()
        if (synchronized(lock) { entryId !in made }) throw AgentFailure("Only an entry you made in this access (vulti_move_secret, vulti_convert) can be retired this way.")
        val e = s.contents.entries.firstOrNull { it.id == entryId && !it.deleted } ?: throw AgentFailure("No such entry.")
        if (e.retiredAt == 0uL) s.setRetired(e, true, asRead = true)
        return mapOf("entry_id" to entryId, "retired" to true)
    }

    private fun rotation(id: String): Rotation = synchronized(lock) { rotations[id] } ?: throw AgentFailure("No such rotation.")

    /** The next form on the login's site gets filled, once, within two minutes. */
    fun arm(id: String, form: String): Rotation {
        fun ready(): Rotation {
            val r = rotation(id)
            if (!r.open) throw AgentFailure("That rotation is ${r.state.word}.")
            if (r.check) throw AgentFailure("That is a sign-in check: call vulti_check_signin again.")
            if (form != "login" && form != "change") throw AgentFailure("form is \"login\" or \"change\".")
            return r
        }
        val (s, _) = granted()
        val asks = ready()
        val entry = s.contents.entries.firstOrNull { it.id == asks.entryId && !it.deleted }
        confirm(asks.entryId, asks.host, entry?.let(::newSitesAsked).orEmpty())
        val until = clock() + ARM_MS
        // Looked at and written in one step: a page's question runs beside this, and that it got the passwords is kept.
        return synchronized(lock) {
            ready().copy(form = form, state = State.ARMED, armedUntil = until, report = null, askedFrom = emptyList(), needs = emptyList())
                .also { rotations[id] = it }
        }
    }

    /**
     * From the extension: a page on [host] has a password form. The armed
     * rotation for that site, if any; it is disarmed by this. The login's
     * alternate sites count as its site (SPEC.md 6.32: a vendor's sign-in
     * or account pages on another domain): the user's list, read now, which
     * no agent tool can change. One the login did not have when the user
     * gave the access is theirs to allow first ([confirm]).
     */
    fun fill(host: String): AgentFill? {
        val (s, g) = try { granted() } catch (e: AgentFailure) { return null }
        val site = normalize(host) ?: return null
        val now = clock()
        val entries = s.contents.entries
        fun onSite(r: Rotation) = com.vulti.engine.loginSite(r.host) == site ||
            entries.firstOrNull { it.id == r.entryId && !it.deleted }?.altHosts.orEmpty().any { normalize(it) == site }
        val r = synchronized(lock) {
            val r = rotations.values.firstOrNull { it.state == State.ARMED && (it.armedUntil ?: 0) > now && onSite(it) && g.logins[it.entryId]?.mayFillOn(site) == true }
            if (r == null) {
                // Armed, and a page of another site asked: told in the status (the sign-in is kept on a site not on the login's list).
                fun more(list: List<String>, one: String) = if (one !in list && list.size < 3) list + one else list
                rotations.values.filter { it.state == State.ARMED && (it.armedUntil ?: 0) > now }.forEach {
                    val needs = onSite(it) && site !in g.logins[it.entryId]?.refused.orEmpty()
                    rotations[it.id] = it.copy(askedFrom = more(it.askedFrom, host), needs = if (needs) more(it.needs, site) else it.needs)
                }
                return null
            }
            // The arm stays until the extension says a password went in
            // ([filled]): a step with no usable password field yet does not spend it.
            r.copy(state = State.FILLED, unreported = r.unreported + if (r.check) 0 else 1).also { rotations[it.id] = it }
        }
        val code = if (r.form == "login") s.contents.entries.firstOrNull { it.id == r.entryId }?.totp?.let {
            try { uniffi.vulti_ffi.totpCode(it, (now / 1000).toULong()).code } catch (e: Exception) { null }
        } else null
        return AgentFill(r.id, r.form, r.username, r.current, r.new, code)
    }

    /** From the extension: what it filled. */
    fun filled(id: String, report: AgentFillReport) = synchronized(lock) {
        val r0 = rotations[id] ?: return
        // A sign-in check is done once a password went in; what the page did after it was sent comes later, and is kept.
        if (r0.check && r0.state == State.DONE && report.after != null) { rotations[id] = r0.copy(report = report); return }
        // Of a fill it gave. What the page did after the form was sent comes once more, after the report of its fill.
        val gave = r0.check || r0.unreported > 0 || (report.after != null && r0.report != null)
        if (!r0.open || !gave) return
        // A new password went into a box (a change form, or a reset page's new-password boxes),
        // whenever the report comes: the site may have it.
        val r = r0.copy(changeFilled = r0.changeFilled || (report.new > 0 && !r0.check),
            unreported = if (report.after == null) maxOf(0, r0.unreported - 1) else r0.unreported)
        if (r.state != State.FILLED) { rotations[id] = r; return }
        if (r.check && report.current) { rotations[id] = r.copy(report = report).over(State.DONE); return }
        // No password went in: armed again for the rest of its two minutes, for the sign-in's next step.
        val again = !report.current && report.new == 0 && (r.armedUntil ?: 0) > clock()
        val changed = r.changeFilled
        rotations[id] = if (again) r.copy(report = report, state = State.ARMED, changeFilled = changed)
            else r.copy(report = report, armedUntil = null, changeFilled = changed)
    }

    fun status(id: String): Rotation {
        granted()
        val now = clock()
        return synchronized(lock) {
            val r = rotation(id)
            if (r.state != State.ARMED || (r.armedUntil ?: 0) > now) r
            else r.copy(state = State.STARTED, armedUntil = null).also { rotations[id] = it }
        }
    }

    fun commit(id: String): Rotation {
        val seen = locks()
        val (s, _) = granted()
        val r = rotation(id)
        if (!r.open) throw AgentFailure("That rotation is ${r.state.word}.")
        if (r.check) throw AgentFailure("A sign-in check has nothing to commit.")
        // Kept only once the site's change form had it, unless the user kept it already.
        val kept = s.contents.entries.firstOrNull { it.id == r.entryId }?.password == r.new
        if (!r.changeFilled && !kept && r.unreported > 0) throw AgentFailure("Vulti has no word from the browser that a form took this new password. If the site confirmed the change, abort this rotation: the new password then stays in Review, and is kept with vulti_settle_pending or by the user. If not, arm a \"change\" fill and reload the change form.")
        if (!r.changeFilled && !kept) throw AgentFailure("The site's change form was never filled with this new password, so the site still has the old one. Arm a \"change\" fill and fill the change form first, or abort.")
        if (s.contents.pending.any { it.record == r.record }) s.contents.entries.firstOrNull { it.id == r.entryId && !it.deleted }?.let { mayChange(it, r.new, seen) }
        settle(id, commit = true, s, seen)
        return rotation(id)
    }

    fun abort(id: String): Rotation {
        val (s, _) = granted()
        val waiting = s.contents.pending
        synchronized(lock) {
            val r = rotation(id)
            if (!r.open) throw AgentFailure("That rotation is ${r.state.word}.")
            // The change form had it: the site may have it, so it is not dropped.
            val kept = !r.check && r.siteMayHaveIt && waiting.any { it.record == r.record }
            // Ended before its save is thrown away: a page that asks meanwhile gets nothing.
            val ended = r.copy(state = State.ABORTED, armedUntil = null, keptForReview = kept)
            rotations[id] = if (r.check || kept) ended.over(State.ABORTED) else ended
            if (r.check || kept) return ended
        }
        settle(id, commit = false, s)
        return rotation(id)
    }

    /**
     * Resolves the rotation's pending save. Already settled (by the user, or
     * on another device): commit holds if the login now has the new
     * password, abort if it does not. One to abort is ended already, and is
     * as it was started when its save could not be thrown away.
     */
    private fun settle(id: String, commit: Boolean, s: VaultSession, seen: Int = locks()) {
        val r = synchronized(lock) { rotations[id] } ?: return
        val p = s.contents.pending.firstOrNull { it.record == r.record }
        if (p != null) {
            try {
                s.resolve(p, if (commit) SaveResolution.Update(r.entryId) else SaveResolution.Reject)
            } catch (e: Exception) {
                if (!commit) synchronized(lock) { rotations[id]?.let { rotations[id] = it.copy(state = State.STARTED) } }
                throw e
            }
            if (commit) changed(s, r.entryId, r.new, seen)
            settled(r.record)
        } else {
            val now = s.contents.entries.firstOrNull { it.id == r.entryId }?.password
            if (commit && now != r.new) throw AgentFailure("The new password was already settled in Vulti, and not kept. Nothing changed.")
            if (!commit && now == r.new) {
                // The user kept it in Review: ended, and said plainly.
                synchronized(lock) { rotations[id] = r.over(State.ABORTED) }
                throw AgentFailure("Not aborted cleanly: the user kept this new password in Vulti before you finished, so Vulti now holds it while the site may still have the old one. Tell the user which login, so they can sign in with the old password and set this one, or put the old one back in Vulti.")
            }
        }
        synchronized(lock) { rotations[id] = r.over(if (commit) State.COMMITTED else State.ABORTED) }
    }
}
