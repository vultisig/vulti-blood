// The agent's password rotation (docs/SPEC.md 6.22) on Windows and Linux, as
// apple/Shared/Core/AgentRotation.swift on the Mac: an AI agent with a
// browser, through `vulti-relay mcp` (an MCP server the app answers),
// changes passwords on sites while the vault is unlocked, and Vulti keeps
// the new ones.
//
// The tools, the access and the rotations are the core's (`agent_tools.rs`):
// it holds them, with their passwords, and says a step at a time what it needs
// of the app. Here is only that: the vault read and changed, the user asked, a
// password made. What the agent never gets is a password.
package com.vulti.desktop.core

import com.vulti.engine.ChangedException
import com.vulti.engine.JsonObject
import com.vulti.engine.LockedException
import com.vulti.engine.RustCore
import com.vulti.engine.VaultSession
import uniffi.vulti_ffi.AgentAnswer
import uniffi.vulti_ffi.AgentCall
import uniffi.vulti_ffi.AgentStep
import uniffi.vulti_ffi.AgentToolAfter
import uniffi.vulti_ffi.AgentToolLogin
import uniffi.vulti_ffi.AgentToolReport
import uniffi.vulti_ffi.AgentTools
import uniffi.vulti_ffi.SaveResolution
import uniffi.vulti_ffi.SecondFactor
import java.security.SecureRandom
import kotlin.concurrent.withLock

/** A login as the agent sees it: no password. */
data class AgentLogin(
    val id: String,
    val site: String,
    val username: String,
    /** Days since the password last changed. */
    val ageDays: Int,
    val weak: Boolean,
    val reused: Boolean,
    val old: Boolean,
    val changeUrl: String?,
    /** Its 2FA when not a code Vulti holds (SPEC.md 6.28). */
    val secondFactor: SecondFactor? = null,
    /** Its label (SPEC.md 6.29), "" when not labelled. */
    val label: String = "",
    /** Its notes, for the agent to read before it adds to them. */
    val notes: String = "",
    /** The other sites it signs in on (SPEC.md 6.32), for the user to see. */
    val alternateSites: List<String> = emptyList(),
)

/** What the app shows the user when the agent asks for access. Two that ask the same are two. */
class AgentAsk(val reason: String, val logins: List<AgentLogin>, val suggested: Set<String>)

/** The user's answer: these logins, for this long. */
data class AgentChoice(val ids: Set<String>, val minutes: Int)

/**
 * The question before the first fill of a login on a site it did not have when the user gave the access. It has the
 * names the user knew then: the agent can change a login's. Only the user answers it, in the app. Two that ask the same
 * are two: an answer is for one of them.
 */
class AgentNewSite(val username: String, val oldSite: String, val newSite: String)

/** The password the agent asks for. Words: the app's own style. Characters: for sites that limit length. */
data class AgentPasswordStyle(val kind: Kind = Kind.WORDS, val length: Int? = null, val symbols: Boolean = true) {
    enum class Kind { WORDS, CHARACTERS }

    fun generate(): String = when (kind) {
        Kind.WORDS -> {
            val base = uniffi.vulti_ffi.defaultPasswordStyle()
            uniffi.vulti_ffi.generatePassword(base.copy(words = (length?.coerceIn(3, 10) ?: base.words.toInt()).toUByte(), special = symbols))
        }
        Kind.CHARACTERS -> characters((length ?: 20).coerceIn(12, 64), symbols)
    }

    companion object {
        private const val LOWER = "abcdefghijkmnopqrstuvwxyz"
        private const val UPPER = "ABCDEFGHJKLMNPQRSTUVWXYZ"
        private const val DIGITS = "23456789"
        private const val SPECIAL = "!@#$%^&*-_=+?"
        private val random = SecureRandom()

        /** The longest word of the core's list (genpass.rs). */
        private const val LONGEST_WORD = 8

        /**
         * A password in [style] no longer than [max] (a site's limit): in that style when every password it can make
         * fits, else that many random characters. Never "make another until one is short enough": that would pick
         * the short words more often, and the password would be weaker than its style says.
         */
        fun fitted(style: uniffi.vulti_ffi.PasswordStyle, max: Int?): String {
            if (max == null) return uniffi.vulti_ffi.generatePassword(style)
            val limit = max.coerceIn(8, 64)
            val longest = style.words.toInt() * LONGEST_WORD + (if (style.digits) 3 else 0) + (if (style.special) 1 else 0)
            return if (longest <= limit) uniffi.vulti_ffi.generatePassword(style) else characters(limit, style.special, style.digits)
        }

        /** Random characters, at least one of each kind asked for. */
        fun characters(n: Int, symbols: Boolean, digits: Boolean = true): String =
            drawn(n, listOfNotNull(LOWER, UPPER, DIGITS.takeIf { digits }, SPECIAL.takeIf { symbols }))

        /** [n] characters of [sets], at least one of each: every such string equally likely. */
        internal fun drawn(n: Int, sets: List<String>): String {
            val all = sets.joinToString("")
            while (true) {
                val chars = String(CharArray(n) { all[random.nextInt(all.length)] })
                if (sets.all { set -> chars.any { it in set } }) return chars
            }
        }
    }
}

/** What the extension gets for a page on the login's site. */
data class AgentFill(val rotation: String, val form: String, val username: String, val current: String, val new: String, val code: String?) {
    override fun toString() = "AgentFill" // never what it holds in a log
    val json: JsonObject get() = buildMap {
        put("rotation", rotation); put("form", form); put("username", username); put("current", current); put("new", new)
        code?.let { put("code", it) }
    }
}

/** What the extension says it filled (counts of fields, nothing typed). */
data class AgentFillReport(
    val username: Boolean = false, val current: Boolean = false, val new: Int = 0, val code: Boolean = false,
    /** Why nothing was filled, one of [REASONS]; null when something was. */
    val reason: String? = null,
    /** What the page did after the filled form was sent, as the extension saw it. */
    val after: AgentAfterSubmit? = null,
) {
    companion object {
        /**
         * no_fields: no sign-in or password box to type in. sign_up_form: the form makes an account. page_moved: the page
         * left the site before the fill. other_site_frame: the form is in a frame from another site. box_refused: the box
         * would not keep the value.
         */
        val REASONS = setOf("no_fields", "sign_up_form", "page_moved", "other_site_frame", "box_refused")
    }
}

/** The page after the filled form was sent: structure only, no text. */
data class AgentAfterSubmit(val leftForm: Boolean = false, val errorShown: Boolean = false, val asksCode: Boolean = false)

/**
 * How often the user closed the access sheet with no yes, one after the other: an agent, or a program that plays one,
 * chooses when it comes up, and takes the window forward with it. After [MOST] it is not shown until they open the window
 * themselves, or [QUIET_MS] have passed. Counted for all programs together: one can start another to ask for it. In
 * memory only.
 */
internal class AgentAsks(private val clock: () -> Long) {
    private var closed = 0
    private var at = 0L
    /** Questions on the screen: a window that comes forward meanwhile does so for them. */
    private var up = 0

    @Synchronized fun shows(): Boolean {
        if (closed >= MOST && clock() - at !in 0 until QUIET_MS) closed = 0
        return closed < MOST
    }

    @Synchronized fun answered(yes: Boolean) { closed = if (yes) 0 else closed + 1; at = clock() }

    @Synchronized fun opened() { if (up == 0) closed = 0 }

    @Synchronized private fun count(by: Int) { up += by }

    fun <T> question(ask: () -> T): T { count(1); try { return ask() } finally { count(-1) } }

    companion object {
        const val MOST = 3
        const val QUIET_MS = 10 * 60_000L
    }
}

class AgentRotations(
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
    data class Grant(val ids: Set<String>, val until: Long)

    /**
     * One call of the agents' at a time: each connection has a thread, and an
     * edit saves the whole login as it read it. A question on the screen
     * holds up nobody: what was read before it is read again after it.
     */
    private val turn = java.util.concurrent.locks.ReentrantLock(true)

    private fun <T> aside(ask: () -> T): T {
        turn.unlock()
        try { return ask() } finally { turn.lock() }
    }

    private val asks = AgentAsks(clock)

    private fun <T> question(ask: () -> T): T = aside { asks.question(ask) }

    /** The access sheet, and the user's answer. An [AgentFailure] when it is not shown. */
    private fun access(ask: AgentAsk): AgentChoice? {
        if (!asks.shows()) throw AgentFailure(AgentRotationsBefore.ASKED_ENOUGH)
        return question { approve(ask) }.also { asks.answered(it?.ids.orEmpty().isNotEmpty()) }
    }

    /** The user opened the app's own window. */
    fun opened() = asks.opened()

    private val before = if (RustCore.agent) null
        else AgentRotationsBefore(session, { access(it) }, { question { confirm(it) } }, clock) { g -> changed(g?.let { Grant(it.ids, it.until) }) }
    private val tools by lazy { AgentTools(com.vulti.desktop.agent.agentVersion) }
    private val telling = Any()

    /** The reply to one frame from the agent; empty for a notification (no reply). */
    fun handleFrame(body: ByteArray): ByteArray = turn.withLock {
        before?.let { return AgentMcpBefore.handleFrame(body, it) }
        (run(tools.frame(body)) as AgentStep.Reply).frame
    }

    /** The login each new password that waits was made for, by record, as the core's replies say. No password. For as long as the app runs. */
    private val made = java.util.concurrent.ConcurrentHashMap<String, String>()

    /** The login the save [record] was made for, if the app knows: of two alike, Review gives the password to that one. */
    fun madeFor(record: String): String? = if (before != null) before.madeFor(record) else made[record]

    /** From the extension: a page on [host] has a password form. What to fill in it, if anything. */
    fun fill(host: String): AgentFill? {
        before?.let { return it.fill(host) }
        val f = run(tools.fill(host)) as? AgentStep.Fill ?: return null
        return AgentFill(f.rotation, if (f.change) "change" else "login", f.username, f.current, f.new, f.code)
    }

    /** From the extension: what it filled. */
    fun filled(id: String, report: AgentFillReport) {
        before?.let { it.filled(id, report); return }
        tools.filled(id, AgentToolReport(report.username, report.current, report.new.coerceAtLeast(0).toUInt(), report.code, report.reason,
            report.after?.let { AgentToolAfter(it.leftForm, it.errorShown, it.asksCode) }), clock().toULong())
    }

    /** The user, or the end of its time, ends the access. */
    fun end() {
        before?.let { it.end(); return }
        run(tools.end())
    }

    /** The vault locked: the rotations' passwords go from memory. The access waits for the next unlock. */
    fun locked() {
        if (before == null) tools.locked() else before.locked()
    }

    /** Takes the core's steps until the call's end, which it returns. */
    private fun run(call: AgentCall): AgentStep = call.use(::steps)

    private fun steps(call: AgentCall): AgentStep {
        var s: VaultSession? = null
        // The logins as the core was given them: an edit is saved only over what it was made from.
        var read: List<uniffi.vulti_ffi.Entry> = emptyList()
        var answer: AgentAnswer = AgentAnswer.Done
        // The record of a new password this call has the vault hold.
        var waits: String? = null
        while (true) {
            val step = call.next(answer, clock().toULong())
            if (step is AgentStep.Reply) waits?.let { record -> loginOf(step.frame)?.let { made[record] = it } }
            tell()
            (answer as? AgentAnswer.Vault)?.let { read = it.entries }
            answer = when (step) {
                is AgentStep.Read -> { s = session(); s?.let(::read) ?: AgentAnswer.Locked }
                is AgentStep.Ask -> try { access(AgentAsk(step.reason, step.logins.map { l -> login(l).copy(alternateSites = read.firstOrNull { it.id == l.id }?.altHosts.orEmpty()) }, step.suggested.toSet()))
                    .let { AgentAnswer.Choice(it?.ids.orEmpty().toList(), (it?.minutes ?: 0).coerceAtLeast(0).toUInt()) } } catch (e: AgentFailure) { AgentAnswer.Failed }
                is AgentStep.Confirm -> AgentAnswer.Confirmed(question { confirm(AgentNewSite(step.username, step.oldSite, step.newSite)) })
                is AgentStep.NewPassword -> AgentAnswer.Password(AgentPasswordStyle(
                    if (step.characters) AgentPasswordStyle.Kind.CHARACTERS else AgentPasswordStyle.Kind.WORDS, step.length?.toInt(), step.symbols).generate())
                is AgentStep.Propose -> changing(s) { v ->
                    v.propose(step.entry)
                    waits = v.contents.pending.firstOrNull { it.agentChange && it.password == step.entry.password }?.record
                    read(v)
                }
                is AgentStep.Save -> changing(s) { v -> v.save(step.entry, read.firstOrNull { it.id == step.entry.id }); AgentAnswer.Done }
                is AgentStep.Resolve -> changing(s) { v ->
                    v.contents.pending.firstOrNull { it.record == step.record }
                        ?.let { p -> v.resolve(p, step.keepFor?.let { SaveResolution.Update(it) } ?: SaveResolution.Reject,
                            read.firstOrNull { it.id == step.keepFor }) }
                    AgentAnswer.Done
                }
                is AgentStep.Reply, is AgentStep.Fill, is AgentStep.NoFill, is AgentStep.Done -> return step
            }
        }
    }

    /** The login a tool's reply is about; null when it refused. */
    private fun loginOf(reply: ByteArray): String? = runCatching {
        val r = com.vulti.engine.Json.parseObject(String(reply))["result"] as? Map<*, *>
        ((r?.get("structuredContent") as? Map<*, *>)?.get("login_id") as? String).takeIf { r?.get("isError") == false }
    }.getOrNull()

    private fun changing(s: VaultSession?, change: (VaultSession) -> AgentAnswer): AgentAnswer = try {
        s?.let(change) ?: AgentAnswer.Locked
    } catch (e: LockedException) {
        AgentAnswer.Locked
    } catch (e: ChangedException) {
        s?.let(::read) ?: AgentAnswer.Locked // as it is now: the core tells the agent that nothing was saved
    } catch (e: Exception) {
        AgentAnswer.Failed
    }

    private fun read(s: VaultSession): AgentAnswer {
        val c = s.contents
        return if (s.isLocked) AgentAnswer.Locked else AgentAnswer.Vault(s.unlock.toULong(), s.slot.name.toByteArray(), c.entries, c.pending)
    }

    private fun login(l: AgentToolLogin) = AgentLogin(l.id, l.site, l.username, l.ageDays.toInt(), l.weak, l.reused, l.old, l.startUrl,
        l.secondFactor, l.label, l.notes)

    /** The banner, when the access changed. */
    private fun tell() = synchronized(telling) {
        if (tools.takeChanged()) changed(tools.access()?.let { Grant(it.ids.toSet(), it.until.toLong()) })
    }
}
