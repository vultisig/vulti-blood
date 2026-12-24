// What the unmodified agent sources (RemoteAgent.kt, AgentMcp.kt, AgentSaves.kt,
// SealedGrants.kt) use of the app's engine, core and platform, each passed on
// to the harness's fake core (../src/core.rs) and nothing else.
@file:Suppress("UNUSED_PARAMETER", "unused")

package com.vulti.engine

import java.io.ByteArrayOutputStream
import java.io.DataInputStream
import java.io.DataOutputStream
import java.net.StandardProtocolFamily
import java.net.UnixDomainSocketAddress
import java.nio.channels.Channels
import java.nio.channels.SocketChannel
import uniffi.vulti_ffi.*

/** The fake core at the other end of a Unix socket. */
object Core {
    private lateinit var input: DataInputStream
    private lateinit var output: DataOutputStream
    @Volatile var auto: AutoSync? = null

    fun open(path: String) {
        val c = SocketChannel.open(StandardProtocolFamily.UNIX)
        c.connect(UnixDomainSocketAddress.of(path))
        input = DataInputStream(Channels.newInputStream(c))
        output = DataOutputStream(Channels.newOutputStream(c))
    }

    fun raw(name: String, vararg args: ByteArray): List<ByteArray> {
        val f = synchronized(this) {
            val b = ByteArrayOutputStream()
            val d = DataOutputStream(b)
            for (a in listOf(name.toByteArray()) + args) { d.writeInt(a.size); d.write(a) }
            output.writeInt(b.size())
            output.write(b.toByteArray())
            output.flush()
            val left = DataInputStream(input.readNBytes(input.readInt()).inputStream())
            val all = ArrayList<ByteArray>()
            while (left.available() > 0) all += left.readNBytes(left.readInt())
            all
        }
        val events = f[1].toString(Charsets.UTF_8).toInt()
        auto?.events(f.subList(2, 2 + events))
        val rest = f.subList(2 + events, f.size)
        if (f[0].toString(Charsets.UTF_8) == "ok") return rest
        val (kind, why) = rest.map { it.toString(Charsets.UTF_8) }
        throw if (kind == "refused") ProtocolException(why) else IllegalStateException(why)
    }

    operator fun invoke(name: String, vararg args: Any): List<String> =
        raw(name, *args.map { (if (it is Boolean) (if (it) "1" else "0") else it.toString()).toByteArray(Charsets.UTF_8) }.toTypedArray())
            .map { it.toString(Charsets.UTF_8) }
}

fun siteToHost(input: String): String? = Core("host", input).firstOrNull()

interface HubFinder
interface Advertiser
interface SyncAdvertiser
interface SyncBrowser
class EngineConfig
interface EngineListener { fun onShareApproval() }
class Outcome
class Key { val publicKey = ByteArray(0); fun authorize(ms: Long) { Core("authorize", ms) } }

/** Joining needs the network and the owner's device: not run. */
class Engine(vararg all: Any?, quick: QuickTier, deviceKey: () -> ByteArray) {
    fun approveShare(yes: Boolean) {}
    fun joinShare(code: String, agent: Boolean): Outcome = throw IllegalStateException("not in this test")
}

class Membership(val from: String)

class Vaults(store: Any, key: Any) {
    fun ensureSlots() { Core("ensure_slots") }
    fun isMember() = Core("member")[0] == "1"
    fun membership() = Core("from").firstOrNull()?.let(::Membership)
    fun sharedSaves(): List<Unit> = List(Core("unsynced")[0].toInt()) { }
    fun sharedPackage(): ByteArray? = Core.raw("package").firstOrNull()
    fun removeInbox(ids: List<String>) = ids.forEach { Core("remove_inbox", it) }
}

class FoundLogin(val site: String, val username: String, val password: String, val notes: String, val shared: Boolean, val file: String?)

class QuickTier(vaults: Vaults, key: Any, ms: Long, publicKey: () -> ByteArray) {
    fun approved() { Core("approved") }
    fun useWaiting() { Core("waiting") }
    fun settled() { Core("settled") }
    fun sharedSites(): List<String>? = Core("sites")
    fun find(site: String) = Core("find", site).chunked(6).map { FoundLogin(it[0], it[1], it[2], it[3], it[4] == "1", if (it[5] == "1") "file" else null) }
    fun saveLocked(site: String, username: String, password: String, notes: String = "", editOf: String? = null, toShared: Boolean,
                   secondFactor: SecondFactor? = null, keepsPassword: Boolean = false, retire: Boolean = false, label: String = "",
                   changes: List<String> = emptyList(), noteLine: String = "", quickStore: Boolean = true) {
        check(toShared)
        Core("save", site, username, password, notes, editOf.orEmpty(), secondFactor?.method.orEmpty(), secondFactor?.detail.orEmpty(),
            keepsPassword, retire, label, changes.joinToString(","), noteLine, quickStore)
    }
    fun restoreShared(host: String, editOf: String, c: Credential) { Core("restore", host, editOf, c.username, c.password, c.notes) }
    fun sharedPackageOpened(): SharePackage? {
        val f = Core("opened")
        val n = f[0].toInt()
        return SharePackage(
            f.subList(1, 1 + 9 * n).chunked(9).map { Entry(it[0], it[1], it[2], it[3], it[4], it[5] == "1", if (it[6] == "1") 7uL else 0uL, if (it[7] == "1") "file" else null, it[8] == "1") },
            f.subList(1 + 9 * n, f.size).chunked(8).map { AskFirstLogin(it[0], it[1], it[2], it[3] == "1", AskHealth(it[4].split(",").filter(String::isNotEmpty)), it[5], it[6], it[7]) })
    }
}

interface AutoSyncListener { fun onMemberUpdated(atMs: Long); fun onNoLongerShared() }

class AutoSync(vararg all: Any?, deviceKey: () -> ByteArray) {
    private val listener = all.filterIsInstance<AutoSyncListener>().single()
    var openGrant: ((ByteArray) -> Any)? = null
    var grantStore: GrantStore? = null
    init { Core.auto = this }

    fun events(f: List<ByteArray>) {
        var i = 0
        while (i < f.size) when (f[i++].toString(Charsets.UTF_8)) {
            "updated" -> listener.onMemberUpdated(f[i++].toString(Charsets.UTF_8).toLong())
            "removed" -> listener.onNoLongerShared()
            "grants" -> { val n = f[i++].toString(Charsets.UTF_8).toInt(); grantStore?.save(f.subList(i, i + n)); i += n }
            else -> error("event")
        }
    }
    fun restoreGrants() {
        val kept = try { grantStore!!.load() } catch (_: Exception) { return }
        if (kept.isNotEmpty()) Core.raw("restored", *kept.toTypedArray())
    }
    fun start() { Core("start") }
    fun stop() { Core("stop") }
    fun keepGrantsFor(ids: Set<String>) { Core("keep_grants_for", *ids.toTypedArray()) }
    fun grantedLogin(id: String) = Core("granted", id).takeIf { it.isNotEmpty() }?.let { GrantLogin(id, it[0], it[1], it[2], it[3], it[4]) }
    fun grantedUntil(id: String) = Core("granted_until", id).firstOrNull()?.toLong()
    fun noteLoginUsed(id: String) { Core("used", id) }
    fun pendingChange(id: String) = Core("change", id).takeIf { it.isNotEmpty() }?.let { Credential(it[0], it[1], notes = it[2]) }
    fun notePendingChange(id: String, c: Credential) { Core("note_change", id, c.username, c.password, c.notes) }
    fun askLogins(ids: List<String>, purpose: String, reason: String, agent: String) = Core("ask_logins", purpose, reason, agent, *ids.toTypedArray()).firstOrNull()
    fun myLoginAsk(id: String) = loginAsk(Core("login_ask", id))
    fun pendingLoginAsk() = loginAsk(Core("pending_login_ask"))
    private fun loginAsk(f: List<String>): MyLoginAsk? {
        if (f.isEmpty()) return null
        val n = f[4].toInt()
        return MyLoginAsk(f[0], f.subList(5, 5 + n), f[1], "", "", 0, MyLoginAsk.State.valueOf(f[2].uppercase()), f[3].toLong(), f.drop(5 + n))
    }
    fun askCode(host: String, username: String, agent: String) = Core("ask_code", host, username, agent).firstOrNull()
    fun myAsk(id: String) = codeAsk(Core("code_ask", id))
    fun pendingCodeAsk() = codeAsk(Core("pending_code_ask"))
    private fun codeAsk(f: List<String>) = if (f.isEmpty()) null else
        MyAsk(f[0], f[1], f[2], 0, MyAsk.State.valueOf(f[3].uppercase()), f[4], f[5].toLong(), f[6], f[7].toLong())
    fun myGrants(): List<LoginGrant> {
        val f = Core("grants")
        val all = ArrayList<LoginGrant>()
        var i = 0
        while (i < f.size) {
            val n = f[i + 3].toInt()
            all += LoginGrant(f[i], f[i + 1], f[i + 2].toULong(), f.subList(i + 4, i + 4 + n).map { GrantLogin(it, "", "", "", "", "") })
            i += 4 + n
        }
        return all
    }
}
