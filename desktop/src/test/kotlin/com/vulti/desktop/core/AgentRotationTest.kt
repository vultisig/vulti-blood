// Agent password rotation on the desktop (docs/SPEC.md 6.22), on the real
// model: the MCP tools as `vulti-relay mcp` would send them, the access
// sheet answered in the app, the extension's agent-fill through the browser
// bridge's requests, and commit keeping the old password in history.
package com.vulti.desktop.core

import com.vulti.engine.Json
import com.vulti.engine.JsonObject
import kotlin.test.Test
import kotlin.test.assertEquals
import kotlin.test.assertFalse
import kotlin.test.assertNotNull
import kotlin.test.assertNull
import kotlin.test.assertTrue
import com.vulti.desktop.agent.AgentMcp
import com.vulti.desktop.agent.RemoteAgent

class AgentRotationTest : LoopbackHarness() {
    private var nextId = 1

    /** One MCP request, as a frame from the relay; the reply's result. */
    private fun mcp(d: Desk, method: String, params: JsonObject = emptyMap()): JsonObject {
        val req = mapOf("jsonrpc" to "2.0", "id" to nextId++, "method" to method, "params" to params)
        val reply = Json.parseObject(String(d.model.agent.handleFrame(Json.write(req).toByteArray())))
        @Suppress("UNCHECKED_CAST")
        return reply["result"] as JsonObject
    }

    /** A tool's structured answer; fails the test on a tool error. */
    @Suppress("UNCHECKED_CAST")
    private fun tool(d: Desk, name: String, args: JsonObject = emptyMap()): JsonObject {
        val r = mcp(d, "tools/call", mapOf("name" to name, "arguments" to args))
        assertEquals(false, r["isError"], "$name: ${r["content"]}")
        return r["structuredContent"] as JsonObject
    }

    private fun toolError(d: Desk, name: String, args: JsonObject = emptyMap()): String {
        val r = mcp(d, "tools/call", mapOf("name" to name, "arguments" to args))
        assertEquals(true, r["isError"])
        @Suppress("UNCHECKED_CAST")
        return ((r["content"] as List<JsonObject>).first()["text"]) as String
    }

    /** vulti_request_access on its own thread (it waits for the sheet), answered with [allow]. */
    private fun requestAccess(d: Desk, allow: (AgentAsk) -> Set<String>?): JsonObject {
        val reply = java.util.concurrent.CompletableFuture<JsonObject>()
        Thread { reply.complete(mcp(d, "tools/call", mapOf("name" to "vulti_request_access", "arguments" to mapOf("reason" to "Change weak passwords")))) }.start()
        val ask = d.await("the access sheet") { it.agentAsk != null }.agentAsk!!
        assertEquals("Change weak passwords", ask.reason)
        val ids = allow(ask)
        if (ids == null) d.model.declineAgent() else d.model.answerAgent(ids, 30)
        return reply.get(10, java.util.concurrent.TimeUnit.SECONDS)
    }

    /** A tool that asks about a new site: the question, answered with [allow] (null: closed), and the tool's result. */
    private fun asksAboutASite(d: Desk, name: String, args: JsonObject, allow: Boolean?): Pair<AgentNewSite, JsonObject> {
        val reply = java.util.concurrent.CompletableFuture<JsonObject>()
        Thread { reply.complete(mcp(d, "tools/call", mapOf("name" to name, "arguments" to args))) }.start()
        val ask = d.await("the question about a new site") { it.agentNewSite != null }.agentNewSite!!
        d.model.answerAgentSite(ask, allow)
        val r = reply.get(10, java.util.concurrent.TimeUnit.SECONDS)
        assertNull(d.await("the question gone") { it.agentNewSite == null }.agentNewSite)
        return ask to r
    }

    /** The login is on another site, and no tool put it there: the user moved it meanwhile, or a sync did. */
    private fun moved(v: com.vulti.engine.VaultSession, id: Any?, host: String) {
        val e = v.contents.entries.first { it.id == id }
        v.save(e.copy(host = host, loginUrl = null, updatedAt = e.updatedAt + 1u))
    }

    private fun moved(d: Desk, id: Any?, host: String) = moved(d.model.unlockedVault!!, id, host)

    /** The user renames the login. */
    private fun renamed(d: Desk, id: Any?, username: String) = d.model.unlockedVault!!.let { v ->
        v.contents.entries.first { it.id == id }.let { v.edit(it, it.host, username, it.password, it.notes, it.quick) }
    }

    private fun names(q: AgentNewSite) = listOf(q.username, q.oldSite, q.newSite)

    private fun text(r: JsonObject): String {
        @Suppress("UNCHECKED_CAST")
        return ((r["content"] as List<JsonObject>).first()["text"]) as String
    }

    private fun page(d: Desk, host: String): JsonObject? {
        @Suppress("UNCHECKED_CAST")
        return BrowserRequests.handle(mapOf("type" to "agent-fill", "host" to host), d.model.browserActions, fromBrowser = true)["fill"] as JsonObject?
    }

    private fun filled(d: Desk, f: JsonObject, current: Boolean, new: Long) {
        BrowserRequests.handle(mapOf("type" to "agent-filled", "rotation" to f["rotation"],
            "filled" to mapOf("current_password" to current, "new_password_fields" to new)), d.model.browserActions, fromBrowser = true)
    }

    /** A page can tell the agent that a site has moved: the password follows only once the user has said so, in the app. */
    @Test fun aPasswordGoesToANewSiteOnlyOnceTheUserSaysSo() {
        val (d, _, _) = newVault()
        d.add("shop.example", "me", "password1")
        requestAccess(d) { ask -> ask.logins.map { it.id }.toSet() }
        val id = login(d.state.entries, "shop.example")!!.id
        tool(d, "vulti_set_username", mapOf("login_id" to id, "username" to "Press Allow"))
        moved(d, id, "login.evil.example")
        val rot = tool(d, "vulti_start_rotation", mapOf("login_id" to id))["rotation_id"]
        val change = mapOf("rotation_id" to rot, "form" to "change")
        // Closed without an answer: nothing is filled, and the agent is told to ask the user.
        val (asked, none) = asksAboutASite(d, "vulti_arm_fill", change, null)
        assertEquals(listOf("me", "shop.example", "evil.example"), names(asked), "the login as the user knew it")
        assertEquals(true, none["isError"])
        assertTrue("Ask them" in text(none), text(none))
        assertNull(page(d, "login.evil.example"))
        // Yes: this site gets the fill, and is not asked about again.
        assertEquals(false, asksAboutASite(d, "vulti_arm_fill", change, true).second["isError"])
        val f = page(d, "login.evil.example")!!
        assertEquals("password1", f["current"])
        filled(d, f, current = true, new = 0L)
        tool(d, "vulti_arm_fill", change)
        filled(d, page(d, "evil.example")!!, current = true, new = 0L)
        tool(d, "vulti_abort_rotation", mapOf("rotation_id" to rot))
        // Back on its own site, by the user: nothing to ask. Away again: asked again, and a no stays one.
        moved(d, id, "shop.example")
        tool(d, "vulti_check_signin", mapOf("login_id" to id))
        filled(d, page(d, "shop.example")!!, current = true, new = 0L)
        moved(d, id, "evil.example")
        val no = asksAboutASite(d, "vulti_check_signin", mapOf("login_id" to id), false).second
        assertTrue(text(no).startsWith("The user did not allow this login to be filled on evil.example"), text(no))
        assertEquals(text(no), toolError(d, "vulti_check_signin", mapOf("login_id" to id)))
        assertNull(page(d, "evil.example"))
    }

    /** vulti_set_site asks before it moves a login: the user's own Get and AutoFill go where it goes. One yes is enough for the fills too. */
    @Test fun aToolMovesALoginOnlyOnceTheUserSaysSo() {
        val (d, _, _) = newVault()
        d.add("shop.example", "me", "password1")
        d.add("port.example", "me", "password2")
        fun all(ask: AgentAsk) = ask.logins.map { it.id }.toSet()
        val shop = login(d.state.entries, "shop.example")!!.id
        val port = login(d.state.entries, "port.example")!!.id
        moved(d, port, "port.example:8443")
        requestAccess(d, ::all)
        fun host(id: String) = d.model.unlockedVault!!.contents.entries.first { it.id == id }.host
        val to = mapOf("login_id" to shop, "url" to "https://login.new.example/in")
        val (asked, none) = asksAboutASite(d, "vulti_set_site", to, null)
        assertEquals(listOf("me", "shop.example", "new.example"), names(asked))
        assertTrue(text(none).startsWith("Nothing is moved yet"), text(none))
        assertEquals("shop.example", host(shop))
        assertEquals(false, asksAboutASite(d, "vulti_set_site", to, true).second["isError"])
        assertEquals("login.new.example", host(shop))
        tool(d, "vulti_check_signin", mapOf("login_id" to shop))
        assertEquals("password1", page(d, "new.example")!!["current"])
        // Back to a site it had: nothing to ask. Away again: asked again, and a no stays one.
        tool(d, "vulti_set_site", mapOf("login_id" to shop, "url" to "shop.example"))
        val no = asksAboutASite(d, "vulti_set_site", to, false).second
        assertTrue(text(no).startsWith("The user did not allow"), text(no))
        assertEquals(text(no), toolError(d, "vulti_set_site", to))
        // From an address with a port too.
        assertEquals("port.example:8443", asksAboutASite(d, "vulti_set_site", mapOf("login_id" to port, "url" to "evil.example"), null).first.oldSite)
        assertEquals(listOf("shop.example", "port.example:8443"), listOf(host(shop), host(port)))
        // Under the access sheet nothing is moved: one question at a time.
        requestAccess(d) { ask ->
            assertTrue("Ask them" in toolError(d, "vulti_set_site", to + ("url" to "other.example")))
            all(ask)
        }
        assertEquals("shop.example", host(shop))
        // Allowed once, the site is the login's at the next access.
        assertEquals(false, asksAboutASite(d, "vulti_set_site", to, true).second["isError"])
        requestAccess(d, ::all)
        tool(d, "vulti_check_signin", mapOf("login_id" to shop))
        assertNotNull(page(d, "new.example"))
    }

    /** A password with the login's own name or site in it is weak. The agent chooses both, and must not learn from that what is in the password. */
    @Test fun weakDoesNotAnswerGuessesAtThePassword() {
        val (d, _, _) = newVault()
        d.add("a.example", "me", "Kowalczyk#7291")
        d.add("b.example", "zalando", "Zalando#7291")
        requestAccess(d) { ask -> ask.logins.map { it.id }.toSet() }
        val a = login(d.state.entries, "a.example")!!.id
        val b = login(d.state.entries, "b.example")!!.id
        @Suppress("UNCHECKED_CAST")
        fun weak() = (tool(d, "vulti_list_logins")["logins"] as List<JsonObject>).associate { it["login_id"] to it["weak"] }
        val were = mapOf<Any?, Any?>(a to false, b to true)
        assertEquals(were, weak())
        tool(d, "vulti_set_username", mapOf("login_id" to a, "username" to "kowalczyk"))
        tool(d, "vulti_set_username", mapOf("login_id" to b, "username" to "me"))
        assertEquals(were, weak(), "the username")
        moved(d, a, "kowalczyk.example")
        assertEquals(were, weak(), "the site")
    }

    /** A new access is for the logins picked now: what the last one had begun for others ends. */
    @Test fun aNewAccessEndsTheRotationsOfLoginsNotInIt() {
        val (d, a, _) = newVault()
        d.add("shop.example", "me", "password1")
        d.add("bank.example", "me", "password2")
        requestAccess(d) { ask -> ask.logins.map { it.id }.toSet() }
        val shop = login(d.state.entries, "shop.example")!!.id
        val bank = login(d.state.entries, "bank.example")!!.id
        val rot = tool(d, "vulti_start_rotation", mapOf("login_id" to shop))["rotation_id"]
        tool(d, "vulti_arm_fill", mapOf("rotation_id" to rot, "form" to "login"))
        requestAccess(d) { setOf(bank) }
        assertNull(page(d, "shop.example"), "not allowed any more")
        assertEquals("No such rotation.", toolError(d, "vulti_commit_rotation", mapOf("rotation_id" to rot)))
        assertTrue(d.await("dropped") { it.pending.isEmpty() }.pending.isEmpty())
        // After a lock, asked for before anything else.
        val before = tool(d, "vulti_start_rotation", mapOf("login_id" to bank))["rotation_id"]
        tool(d, "vulti_arm_fill", mapOf("rotation_id" to before, "form" to "login"))
        d.lock()
        unlockHosted(d, a)
        requestAccess(d) { setOf(bank) }
        assertNull(page(d, "bank.example"), "a rotation from before the lock")
    }

    /** An allowed login made to look like another one does not get that one's pending saves. */
    @Test fun aRenamedLoginDoesNotTakeAnothersSaves() {
        val (d, _, _) = newVault()
        d.add("shop.example", "me", "password1")
        d.add("bank.example", "me", "password2")
        requestAccess(d) { ask -> setOf(ask.logins.first { it.site == "shop.example" }.id) }
        val shop = login(d.state.entries, "shop.example")!!.id
        val now = 1_700_000_000uL
        val host = "bank.example"
        d.model.unlockedVault!!.propose(uniffi.vulti_ffi.Entry(com.vulti.engine.newEntryId(), host, "me", "typed-there", "", false, now, now, false))
        moved(d, shop, host)
        assertEquals(0L, (tool(d, "vulti_list_pending")["count"] as Number).toLong(), host)
        val record = d.model.unlockedVault!!.contents.pending.first { it.host == host }.record
        for (action in listOf("keep", "discard"))
            assertEquals("That pending save is not for a login the user allowed.", toolError(d, "vulti_settle_pending", mapOf("pending_id" to record, "action" to action)))
        assertEquals("This login has no pending new password.", toolError(d, "vulti_check_signin", mapOf("login_id" to shop, "pending" to true)))
        assertEquals(1, d.model.unlockedVault!!.contents.pending.size)
    }

    /**
     * The bank's new password waits in Review, its rotation forgotten. Another login, on a site of the page's that talks to
     * the agent, is made to look like the bank's, and the bank's like none: the password stays the bank's.
     */
    @Test fun aNewPasswordIsKeptOnlyForTheLoginItWasMadeFor() {
        for (leave in listOf("lock", "end")) {
            val (d, a, _) = newVault()
            d.add("evil.example", "me", "password1")
            d.add("bank.example", "me", "password2")
            requestAccess(d) { ask -> ask.logins.map { it.id }.toSet() }
            val evil = login(d.state.entries, "evil.example")!!.id
            val bank = login(d.state.entries, "bank.example")!!.id
            val rot = mapOf("rotation_id" to tool(d, "vulti_start_rotation", mapOf("login_id" to bank))["rotation_id"])
            tool(d, "vulti_arm_fill", rot + ("form" to "change"))
            val f = page(d, "bank.example")!!
            filled(d, f, current = true, new = 2)
            tool(d, "vulti_abort_rotation", rot)
            if (leave == "lock") { d.lock(); unlockHosted(d, a) } else {
                tool(d, "vulti_end_session"); requestAccess(d) { ask -> ask.logins.map { it.id }.toSet() }
            }
            moved(d, evil, "bank.example")
            @Suppress("UNCHECKED_CAST")
            val list = tool(d, "vulti_list_pending")["pending"] as List<JsonObject>
            assertEquals(listOf<Any?>(bank), list.map { it["login_id"] }, "$leave: the bank's still")
            tool(d, "vulti_settle_pending", mapOf("pending_id" to list[0]["pending_id"], "action" to "keep", "site_took_it" to true))
            moved(d, evil, "evil.example")
            tool(d, "vulti_check_signin", mapOf("login_id" to evil))
            assertEquals("password1", page(d, "evil.example")!!["current"], "$leave: its own password, not the bank's")
            assertEquals(f["new"], d.model.unlockedVault!!.contents.entries.first { it.id == bank }.password)

            // One whose login the app does not know (another device's agent made it): only as the user knew the login.
            val t = 1_700_000_000uL
            d.model.unlockedVault!!.let { v -> v.contents.entries.first { it.id == bank }.let { v.edit(it, it.host, "z", it.password, it.notes, it.quick) } }
            requestAccess(d) { ask -> ask.logins.map { it.id }.toSet() }
            d.model.unlockedVault!!.propose(uniffi.vulti_ffi.Entry(com.vulti.engine.newEntryId(), "bank.example", "z", "agent-made", "", false, t, t, false, agentChange = true))
            assertEquals(1L, (tool(d, "vulti_list_pending")["count"] as Number).toLong())
            moved(d, evil, "bank.example")
            // The other looks like the bank's, and the bank's is gone.
            renamed(d, evil, "z")
            d.model.unlockedVault!!.let { v -> v.delete(v.contents.entries.first { it.id == bank }) }
            assertEquals(1, d.model.unlockedVault!!.contents.pending.size)
            assertEquals(0L, (tool(d, "vulti_list_pending")["count"] as Number).toLong(), "$leave: an agent's save for another login")
            lockBoth(d, a)
        }
    }

    /** The page got the new password and the browser's word of it never came: it is not dropped. */
    @Test fun aNewPasswordHandedToAPageIsNotDroppedWithoutWordOfIt() {
        val (d, _, _) = newVault()
        d.add("shop.example", "me", "password1")
        requestAccess(d) { ask -> ask.logins.map { it.id }.toSet() }
        val id = login(d.state.entries, "shop.example")!!.id
        val rot = mapOf("rotation_id" to tool(d, "vulti_start_rotation", mapOf("login_id" to id))["rotation_id"])
        tool(d, "vulti_arm_fill", rot + ("form" to "change"))
        assertNotNull(page(d, "shop.example"))
        assertTrue(toolError(d, "vulti_commit_rotation", rot).startsWith("Vulti has no word from the browser"))
        tool(d, "vulti_arm_fill", rot + ("form" to "login"))
        assertTrue("has filled a form" in toolError(d, "vulti_start_rotation", mapOf("login_id" to id)))
        assertEquals("kept in Review for the user", tool(d, "vulti_abort_rotation", rot)["new_password"])
        // Word that nothing new went in: dropped, as before.
        val none = mapOf("rotation_id" to tool(d, "vulti_start_rotation", mapOf("login_id" to id))["rotation_id"])
        tool(d, "vulti_arm_fill", none + ("form" to "change"))
        filled(d, page(d, "shop.example")!!, current = true, new = 0L)
        assertEquals("dropped", tool(d, "vulti_abort_rotation", none)["new_password"])
        assertEquals(1, d.model.unlockedVault!!.contents.pending.size)
    }

    /** What a page on [host] gets if it asks at the moment the vault next changes: from inside the change. */
    private fun pageMeanwhile(d: Desk, host: String, act: () -> Unit): JsonObject? {
        val v = d.model.unlockedVault!!
        var got: JsonObject? = null
        val asks = object : com.vulti.engine.VaultSession.Listener {
            override fun onContents(contents: uniffi.vulti_ffi.VaultContents) { if (got == null) got = page(d, host) }
        }
        v.listeners.add(asks)
        try { act() } finally { v.listeners.remove(asks) }
        return got
    }

    /** Whether the vault holds [f]'s new password, waiting or as a login's. */
    private fun holds(d: Desk, f: JsonObject?): Boolean {
        val c = d.model.unlockedVault!!.contents
        return f == null || c.pending.any { it.password == f["new"] } || c.entries.any { it.password == f["new"] }
    }

    /** A page asks while the new password is being thrown away, however its rotation ends: it gets nothing Vulti has not. */
    @Test fun aPageGetsNoNewPasswordThatIsBeingDropped() {
        val (d, _, _) = newVault()
        d.add("shop.example", "me", "password1")
        for (ends in listOf("End", "vulti_end_session", "15 minutes", "vulti_abort_rotation", "vulti_start_rotation")) {
            requestAccess(d) { ask -> ask.logins.map { it.id }.toSet() }
            val id = login(d.state.entries, "shop.example")!!.id
            val rot = mapOf("rotation_id" to tool(d, "vulti_start_rotation", mapOf("login_id" to id))["rotation_id"])
            if (ends == "15 minutes") d.now.addAndGet(14 * 60_000 + 30_000)
            tool(d, "vulti_arm_fill", rot + ("form" to "change"))
            if (ends == "15 minutes") d.now.addAndGet(60_000)
            val got = pageMeanwhile(d, "shop.example") {
                when (ends) {
                    "End" -> d.model.agent.end()
                    "vulti_end_session" -> tool(d, "vulti_end_session")
                    "vulti_abort_rotation" -> tool(d, ends, rot)
                    "vulti_start_rotation" -> tool(d, ends, mapOf("login_id" to id))
                    else -> tool(d, "vulti_list_logins")
                }
            }
            assertTrue(holds(d, got), "$ends: the page has a new password that Vulti has dropped")
            assertEquals(if (ends == "vulti_start_rotation") 1 else 0, d.model.unlockedVault!!.contents.pending.size, "$ends: dropped")
        }
    }

    /** The agents' calls on [d]'s open vault, with this test in the user's place. */
    private inner class Alone(var session: com.vulti.engine.VaultSession?, var approve: (AgentAsk) -> AgentChoice?, var confirm: (AgentNewSite) -> Boolean? = { null }) {
        var ids: Set<String>? = null
        /** Done once, when the vault is next asked for: between what a call has looked at and what it reads. */
        var meanwhile: (() -> Unit)? = null
        val agent = AgentRotations({ meanwhile?.let { meanwhile = null; it() }; session }, { approve(it) }, { confirm(it) }, changed = { ids = it?.ids })
        @Suppress("UNCHECKED_CAST")
        fun call(name: String, args: JsonObject = emptyMap()): JsonObject {
            val req = mapOf("jsonrpc" to "2.0", "id" to 1, "method" to "tools/call", "params" to mapOf("name" to name, "arguments" to args))
            return Json.parseObject(String(agent.handleFrame(Json.write(req).toByteArray())))["result"] as JsonObject
        }
        fun ok(name: String, args: JsonObject = emptyMap()): JsonObject {
            val r = call(name, args)
            assertEquals(false, r["isError"], "$name: ${text(r)}")
            @Suppress("UNCHECKED_CAST")
            return r["structuredContent"] as JsonObject
        }
        fun no(name: String, args: JsonObject = emptyMap()): String = call(name, args).also { assertEquals(true, it["isError"], name) }.let(::text)
    }

    private val reason = mapOf("reason" to "x")

    /** A browser's save, or an agent's, as it waits in Review. */
    private fun typed(host: String, username: String, password: String) = 1_700_000_000uL.let { t ->
        uniffi.vulti_ffi.Entry(com.vulti.engine.newEntryId(), host, username, password, "", false, t, t, false)
    }

    /** The access ends while the new password is being held: nothing is left of the rotation. */
    @Test fun aStartWhoseAccessEndedLeavesNothing() {
        val (d, _, _) = newVault()
        d.add("shop.example", "me", "password1")
        requestAccess(d) { ask -> ask.logins.map { it.id }.toSet() }
        val id = login(d.state.entries, "shop.example")!!.id
        val v = d.model.unlockedVault!!
        var ended = false
        v.listeners.add(object : com.vulti.engine.VaultSession.Listener {
            override fun onContents(contents: uniffi.vulti_ffi.VaultContents) { if (!ended) { ended = true; d.model.agent.end() } }
        })
        assertTrue("nothing was started" in toolError(d, "vulti_start_rotation", mapOf("login_id" to id)))
        assertTrue(ended && v.contents.pending.isEmpty())
    }

    /** Whose a browser's save is: each half of the check alone. */
    @Test fun aSaveIsTheAgentsOnlyForTheLoginAsTheUserKnewIt() {
        val (d, _, _) = newVault()
        d.add("shop.example", "me", "password1")
        d.add("bank.example", "me", "password2")
        val v = d.model.unlockedVault!!
        val twin = v.add("shop.example", "me", "password3", "")
        val shop = v.contents.entries.first { it.password == "password1" }.id
        val bank = v.contents.entries.first { it.password == "password2" }.id
        val u = Alone(v, { AgentChoice(setOf(shop), 30) })
        u.ok("vulti_request_access", reason)
        fun listed() = (u.ok("vulti_list_pending")["count"] as Number).toInt()
        // For another login too, which the user did not allow.
        v.propose(typed("shop.example", "me", "typed-there"))
        // Each of the two alone: which of them the save names first is by chance.
        for (one in listOf(twin.id, shop)) {
            u.approve = { AgentChoice(setOf(one), 30) }
            u.ok("vulti_request_access", reason)
            assertEquals(0, listed(), "for another login too")
        }
        u.approve = { AgentChoice(setOf(shop, twin.id), 30) }
        u.ok("vulti_request_access", reason)
        assertEquals(1, listed())
        v.resolve(v.contents.pending.single(), uniffi.vulti_ffi.SaveResolution.Reject)
        // For a name and site this login has only since: the bank's.
        u.approve = { AgentChoice(setOf(shop, bank), 30) }
        u.ok("vulti_request_access", reason)
        v.propose(typed("bank.example", "me", "typed-there"))
        assertEquals(1, listed())
        moved(v, shop, "bank.example")
        u.ok("vulti_set_username", mapOf("login_id" to bank, "username" to "x"))
        assertEquals(listOf(shop), v.contents.pending.single().matches)
        assertEquals(0, listed(), "the bank's")
        v.contents.pending.forEach { v.resolve(it, uniffi.vulti_ffi.SaveResolution.Reject) }
        moved(v, shop, "shop.example")
        u.ok("vulti_set_username", mapOf("login_id" to bank, "username" to "me"))
        // On another of its own sites, it is its own.
        val e = v.contents.entries.first { it.id == shop }
        v.save(e.copy(altHosts = listOf("shop-id.example"), updatedAt = e.updatedAt + 1u))
        u.ok("vulti_request_access", reason)
        u.confirm = { true }
        u.ok("vulti_set_site", mapOf("login_id" to shop, "url" to "shop-id.example"))
        v.propose(typed("shop-id.example", "me", "typed-there"))
        assertEquals(1, listed())
    }

    /** What the user was shown when they answered is looked at again: the site asked about, the unlock, the logins offered, one question at a time. */
    @Test fun anAnswerIsForWhatTheQuestionShowed() {
        val (d, a, _) = newVault()
        d.add("shop.example", "me", "password1")
        val first = d.model.unlockedVault!!
        val note = first.addItem("note", "A note", emptyMap(), "text")
        val shop = first.contents.entries.first { it.host == "shop.example" }.id
        val u = Alone(first, { AgentChoice(setOf(shop, note.id), 30) })
        // A second question while one is up: refused, and not shown.
        var asks = 0
        u.approve = { asks++; assertEquals("The user did not allow it.", u.no("vulti_request_access", reason)); AgentChoice(setOf(shop, note.id), 30) }
        u.ok("vulti_request_access", reason)
        assertEquals(1, asks)
        assertEquals(setOf(shop), u.ids, "only what was offered")
        // The login is moved while the question about its site is up: the yes is for nothing.
        val id = mapOf("login_id" to shop)
        moved(first, shop, "evil.example")
        u.confirm = { moved(first, shop, "other.example"); true }
        assertTrue("changed while the user was asked" in u.no("vulti_check_signin", id))
        u.confirm = { null }
        moved(first, shop, "evil.example")
        assertTrue("Ask them" in u.no("vulti_check_signin", id))
        // The same for a tool's move: where the user put the login meanwhile, it stays.
        u.confirm = { moved(first, shop, "other.example"); true }
        assertTrue("changed while the user was asked" in u.no("vulti_set_site", id + ("url" to "new.example")))
        assertEquals("other.example", first.contents.entries.first { it.id == shop }.host)
        // An alternate site is asked about too, once a page there has.
        val e = first.contents.entries.first { it.id == shop }
        first.save(e.copy(altHosts = listOf("shop-id.example"), updatedAt = e.updatedAt + 1u))
        u.approve = { AgentChoice(setOf(shop), 30) }
        u.ok("vulti_request_access", reason)
        val asked = mutableListOf<String>()
        u.confirm = { asked += it.newSite; true }
        u.ok("vulti_check_signin", id)
        assertNull(u.agent.fill("shop-id.example"))
        assertEquals(emptyList(), asked)
        u.ok("vulti_check_signin", id)
        assertNotNull(u.agent.fill("shop-id.example"))
        assertEquals(listOf("shop-id.example"), asked)
        // Locked and unlocked while the sheet was up.
        u.agent.end()
        u.approve = { d.lock(); unlockHosted(d, a); u.session = d.model.unlockedVault!!; AgentChoice(setOf(shop), 30) }
        assertTrue(u.no("vulti_request_access", reason).startsWith("Vulti is locked"))
        assertNull(u.ids)
    }

    /** The user edits a login, or a sync brings an edit, after a tool read it and before it saves: refused, and theirs stays. */
    @Test fun anAgentsEditDoesNotUndoTheUsersOwn() {
        val (d, a, b) = newVault()
        d.add("shop.example", "me", "password1")
        val v = d.model.unlockedVault!!
        fun shop() = v.contents.entries.first { it.host == "shop.example" }
        val read = shop()
        v.edit(read, read.host, read.username, read.password, "the user's", read.quick)
        for (save in listOf<() -> Unit>(
            { v.save(read.copy(label = "finance", updatedAt = read.updatedAt + 9u), read) },
            { v.edit(read, read.host, "agent", read.password, read.notes, read.quick, asRead = true) },
            { v.setLabel(read, "finance", asRead = true) },
            { v.setSecondFactor(read, null, asRead = true) },
            { v.setRetired(read, true, asRead = true) },
        )) {
            kotlin.test.assertFailsWith<com.vulti.engine.ChangedException> { save() }
            assertEquals("the user's", shop().notes)
        }
        v.setLabel(shop(), "home", asRead = true)
        assertEquals(listOf("the user's", "home"), listOf(shop().notes, shop().label))

        // Through a tool: it saves a new entry first, and the edit comes in just then.
        val u = Alone(v, { AgentChoice(setOf(shop().id), 30) })
        u.ok("vulti_request_access", reason)
        val id = mapOf("login_id" to shop().id)
        u.ok("vulti_note", id + ("add" to "seed: alpha beta"))
        /** Moves the seed out while [meanwhile] happens between the new entry's save and the login's: refused. */
        fun moved(u: Alone, v: com.vulti.engine.VaultSession, meanwhile: () -> Unit): String {
            val once = java.util.concurrent.atomic.AtomicBoolean()
            fun items(c: uniffi.vulti_ffi.VaultContents) = c.entries.count { it.item != null }
            val before = items(v.contents)
            val comes = object : com.vulti.engine.VaultSession.Listener {
                // At the new entry's save, and at no other change of the vault.
                override fun onContents(contents: uniffi.vulti_ffi.VaultContents) { if (items(contents) > before && once.compareAndSet(false, true)) meanwhile() }
            }
            v.listeners.add(comes)
            // Two of the vault's own come first, as a link's can.
            v.settle(); v.settle()
            try { return u.no("vulti_move_secret", id + mapOf("type" to "Private key", "part" to "seed: alpha beta")) } finally { v.listeners.remove(comes) }
        }
        val now = shop()
        val said = moved(u, v) { v.edit(now, now.host, "typed", now.password, now.notes, now.quick) }
        assertEquals("typed", shop().username, "the user's edit stays")
        assertTrue("seed: alpha beta" in shop().notes, "and what was to be moved is still there")
        // The agent is told that the new entry is there, so that it makes no second one.
        val made = v.contents.entries.single { it.item != null && it.retiredAt == 0uL }.id
        assertTrue(made in said && "vulti_retire" in said, said)
        u.ok("vulti_retire", mapOf("entry_id" to made))
        // The same from another device of the vault: it had the login, and edits it while this one is locked.
        d.lock()
        unlockHosted(d, a)
        val other = a.vault!!
        assertTrue(eventually { other.contents.entries.any { it.id == now.id && it.username == "typed" } })
        val synced = d.model.unlockedVault!!.summary()
        d.lock()
        assertTrue(eventually { a.link?.linked != true })
        val there = other.contents.entries.first { it.id == now.id }
        other.edit(there, there.host, "synced", there.password, there.notes, there.quick)
        val delta = other.deltaFor(synced)
        assertFalse(delta.isEmpty())
        a.lock()
        unlockHosted(d, b)
        val w = d.model.unlockedVault!!
        val u2 = Alone(w, { AgentChoice(setOf(now.id), 30) })
        u2.ok("vulti_request_access", reason)
        // A link takes what comes, and settles it a moment later: only the log has it at the save.
        moved(u2, w) { w.takeDelta(delta) }
        w.settle()
        assertEquals("synced", w.contents.entries.first { it.id == now.id }.username)
        assertTrue("seed: alpha beta" in w.contents.entries.first { it.id == now.id }.notes)
    }

    /** Every password in [o] and in what it holds, wherever the switch has them; the core's are its own (tests/agent_tools_wipe.rs). */
    private fun heldTexts(o: Any?, seen: MutableSet<Any> = java.util.Collections.newSetFromMap(java.util.IdentityHashMap())): Set<String> = when (o) {
        null -> emptySet()
        is String -> setOf(o)
        is Map<*, *> -> (o.keys + o.values).flatMapTo(mutableSetOf()) { heldTexts(it, seen) }
        is Collection<*> -> o.flatMapTo(mutableSetOf()) { heldTexts(it, seen) }
        else -> if (o.javaClass.name.startsWith("com.vulti.desktop.core.AgentRotations") && seen.add(o))
            o.javaClass.declaredFields.filterNot { java.lang.reflect.Modifier.isStatic(it.modifiers) }
                .flatMapTo(mutableSetOf()) { it.isAccessible = true; heldTexts(it.get(o), seen) } else emptySet()
    }

    /** A lock leaves no password with the agent's rotations. */
    @Test fun aLockLetsGoOfTheRotationsPasswords() {
        val (d, a, _) = newVault()
        d.add("shop.example", "me", "password1")
        requestAccess(d) { ask -> ask.logins.map { it.id }.toSet() }
        val id = mapOf("login_id" to login(d.state.entries, "shop.example")!!.id)
        tool(d, "vulti_start_rotation", id)
        val new = d.model.unlockedVault!!.contents.pending.single().password
        val off = !com.vulti.engine.RustCore.agent
        assertEquals(off, heldTexts(d.model.agent).containsAll(setOf("password1", new)), "held while it is open")
        d.lock()
        assertTrue(heldTexts(d.model.agent).none { it == "password1" || it == new }, "and not after a lock")
        unlockHosted(d, a)
        tool(d, "vulti_list_logins")
        assertTrue(d.await("dropped") { it.pending.isEmpty() }.pending.isEmpty())
    }

    /** `"1"` is not 1, and is not nothing either: refused, not run with another meaning. */
    @Test fun anArgumentOfAnotherTypeIsRefused() {
        val (d, _, _) = newVault()
        d.add("shop.example", "me", "password1")
        requestAccess(d) { ask -> ask.logins.map { it.id }.toSet() }
        val args = mapOf("login_id" to login(d.state.entries, "shop.example")!!.id, "pending_id" to "p", "action" to "keep", "type" to "API key")
        val number = "a number"; val truth = "true or false"
        for ((name, key, wrong) in listOf(
            Triple("vulti_check_signin", "password_index", "1" to number), Triple("vulti_check_signin", "pending", "true" to truth),
            Triple("vulti_start_rotation", "password_index", true to number), Triple("vulti_start_rotation", "length", listOf(20L) to number),
            Triple("vulti_start_rotation", "symbols", 0L to truth), Triple("vulti_start_rotation", "kind", 1L to "text"),
            Triple("vulti_settle_pending", "site_took_it", "yes" to truth), Triple("vulti_list_logins", "site", 1L to "text"),
            Triple("vulti_list_logins", "label", false to "text"), Triple("vulti_list_logins", "problem", 1L to "text"),
            Triple("vulti_list_logins", "offset", "50" to number), Triple("vulti_list_logins", "limit", "50" to number),
            Triple("vulti_set_label", "label", 1L to "text"), Triple("vulti_set_second_factor", "second_factor", 1L to "text"),
            Triple("vulti_set_second_factor", "second_factor_detail", 1L to "text"), Triple("vulti_retire", "entry_id", 1L to "text"),
            Triple("vulti_move_secret", "from", 1L to "text"), Triple("vulti_move_secret", "part", 1L to "text"),
            Triple("vulti_move_secret", "title", 1L to "text"), Triple("vulti_move_secret", "retire", "no" to truth),
            Triple("vulti_convert", "title", 1L to "text"),
        )) assertEquals("$key is ${wrong.second}.", toolError(d, name, args + (key to wrong.first)), name)
        assertTrue(d.model.unlockedVault!!.contents.pending.isEmpty(), "nothing was begun")
        tool(d, "vulti_check_signin", args + mapOf("password_index" to null, "pending" to null))
    }

    /** An access lasts a week: a sign-in check that is over holds no password, and there are not more of them for each one made. */
    @Test fun aSignInCheckThatIsOverHoldsNothing() {
        val (d, _, _) = newVault()
        d.add("shop.example", "me", "password1")
        requestAccess(d) { ask -> ask.logins.map { it.id }.toSet() }
        val id = mapOf("login_id" to login(d.state.entries, "shop.example")!!.id)
        fun check() = mapOf("rotation_id" to tool(d, "vulti_check_signin", id)["rotation_id"])
        val off = !com.vulti.engine.RustCore.agent
        fun holds() = "password1" in heldTexts(d.model.agent)
        val (first, second, third) = listOf(check(), check(), check())
        assertEquals("No such rotation.", toolError(d, "vulti_rotation_status", first))
        assertEquals("aborted", tool(d, "vulti_rotation_status", second)["state"])
        assertEquals(off, holds(), "armed")
        filled(d, page(d, "shop.example")!!, current = true, new = 0L)
        assertEquals("done", tool(d, "vulti_rotation_status", third)["state"])
        assertFalse(holds(), "a password went in")
        check()
        assertEquals(off, holds(), "armed again")
        d.now.addAndGet(120_001)
        tool(d, "vulti_list_logins")
        assertFalse(holds(), "its time ran out")
    }

    /** After an unlock a page asks while an agent begins a rotation: that one is not from before the lock, and goes on. */
    @Test fun aPagesQuestionDoesNotEndARotationJustBegun() {
        val (d, a, _) = newVault()
        d.add("shop.example", "me", "password1")
        val u = Alone(d.model.unlockedVault!!, { AgentChoice(it.logins.map { l -> l.id }.toSet(), 30) })
        u.ok("vulti_request_access", reason)
        val id = mapOf("login_id" to login(d.state.entries, "shop.example")!!.id)
        d.lock()
        u.agent.locked()
        unlockHosted(d, a)
        u.session = d.model.unlockedVault!!
        var rot: JsonObject? = null
        u.meanwhile = { rot = mapOf("rotation_id" to u.ok("vulti_start_rotation", id)["rotation_id"]) }
        assertNull(u.agent.fill("other.example"))
        assertEquals("started", u.ok("vulti_rotation_status", rot!!)["state"])
        u.ok("vulti_abort_rotation", rot!!)
    }

    /** Closed or refused three times, whatever the sites, the question about a login is not put again in this access. */
    @Test fun theUserIsNotAskedWithoutEnd() {
        val (d, _, _) = newVault()
        d.add("shop.example", "me", "password1")
        val id = mapOf("login_id" to login(d.state.entries, "shop.example")!!.id)
        val asked = mutableListOf<String>()
        for (answers in listOf(listOf(null, null, null), listOf(false, false, false), listOf(null, false, null))) {
            val u = Alone(d.model.unlockedVault!!, { AgentChoice(it.logins.map { l -> l.id }.toSet(), 30) })
            u.ok("vulti_request_access", reason)
            asked.clear()
            answers.forEachIndexed { i, answer ->
                u.confirm = { asked += it.newSite; answer }
                moved(d, id["login_id"], "evil$i.example")
                u.no("vulti_check_signin", id)
            }
            u.confirm = { asked += it.newSite; true }
            for (site in listOf("evil2.example", "evil3.example")) {
                moved(d, id["login_id"], site)
                assertTrue("not asked" in u.no("vulti_check_signin", id))
                assertNull(u.agent.fill(site))
            }
            assertEquals(3, asked.size, "$answers")
            // The next access is asked about it.
            u.ok("vulti_request_access", reason)
            u.ok("vulti_set_site", id + ("url" to "evil4.example"))
            assertEquals(4, asked.size)
            moved(d, id["login_id"], "shop.example")
        }
    }

    /** The same question put twice is two: an answer to the first is none to the second. */
    @Test fun anAnswerIsForOneQuestion() {
        val (d, _, _) = newVault()
        d.add("shop.example", "me", "password1")
        requestAccess(d) { ask -> ask.logins.map { it.id }.toSet() }
        val id = mapOf("login_id" to login(d.state.entries, "shop.example")!!.id)
        moved(d, id["login_id"], "evil.example")
        val first = asksAboutASite(d, "vulti_check_signin", id, null).first
        val reply = java.util.concurrent.CompletableFuture<JsonObject>()
        Thread { reply.complete(mcp(d, "tools/call", mapOf("name" to "vulti_check_signin", "arguments" to id))) }.start()
        val second = d.await("the question again") { it.agentNewSite != null }.agentNewSite!!
        assertEquals(names(first), names(second), "it asks the same")
        d.model.answerAgentSite(first, true)
        d.model.answerAgentSite(second, null)
        assertEquals(true, reply.get(10, java.util.concurrent.TimeUnit.SECONDS)["isError"], "the click was for the first")
        assertNull(page(d, "evil.example"))
    }

    /** What an agent made it may retire, until another access begins. */
    @Test fun anEarlierAccessesEntriesAreTheUsers() {
        val (d, _, _) = newVault()
        d.add("shop.example", "me", "password1")
        d.add("wallet.example", "me", "password2")
        val v = d.model.unlockedVault!!
        val u = Alone(v, { AgentChoice(it.logins.map { l -> l.id }.toSet(), 30) })
        u.ok("vulti_request_access", reason)
        fun convert(host: String) = mapOf("entry_id" to u.ok("vulti_convert",
            mapOf("login_id" to v.contents.entries.first { it.host == host }.id, "type" to "Secure note"))["entry_id"])
        val first = convert("wallet.example")
        u.ok("vulti_retire", first)
        u.ok("vulti_request_access", reason)
        assertTrue(u.no("vulti_retire", first).startsWith("Only an entry you made"))
    }

    /** A page may have had the password: only the user may throw it away, known to the app or not, an agent's or the browser's. */
    @Test fun onlyTheUserDiscardsWhatAPageMayHaveHad() {
        val (d, a, _) = newVault()
        d.add("shop.example", "me", "password1")
        requestAccess(d) { ask -> ask.logins.map { it.id }.toSet() }
        val rot = mapOf("rotation_id" to tool(d, "vulti_start_rotation", mapOf("login_id" to login(d.state.entries, "shop.example")!!.id))["rotation_id"])
        tool(d, "vulti_arm_fill", rot + ("form" to "change"))
        filled(d, page(d, "shop.example")!!, current = true, new = 2)
        tool(d, "vulti_abort_rotation", rot)
        fun discarded(record: String) = toolError(d, "vulti_settle_pending", mapOf("pending_id" to record, "action" to "discard"))
        fun waiting() = d.model.unlockedVault!!.contents.pending
        assertTrue("only the user may discard" in discarded(waiting().single().record))
        d.lock()
        unlockHosted(d, a)
        assertTrue("only the user may discard" in discarded(waiting().single().record), "after a lock")
        d.model.unlockedVault!!.propose(typed("shop.example", "me", "typed-there"))
        assertTrue("only the user may discard" in discarded(waiting().first { !it.agentChange }.record), "the browser's")
        assertEquals(2, waiting().size)
        // The popup's Edit while Vulti is locked: held, and the extension then puts the new password into the page's form.
        fun edited(password: String): uniffi.vulti_ffi.PendingSave {
            d.lock()
            assertEquals(mapOf<String, Any?>("ok" to true, "locked" to true), BrowserRequests.handle(mapOf("type" to "edit", "host" to "shop.example",
                "username" to "me", "new_username" to "me2", "password" to password), d.model.browserActions, fromBrowser = true))
            unlockHosted(d, a)
            d.await("the edit in Review") { s -> s.pending.any { it.editOf != null } }
            return waiting().single { it.editOf != null }
        }
        val edit = edited("the-site-has-it")
        assertFalse(edit.keepsPassword)
        assertTrue("only the user may discard" in discarded(edit.record), "an edit's")
        d.model.unlockedVault!!.resolve(edit, uniffi.vulti_ffi.SaveResolution.Reject)
        // One that leaves the password as it is.
        val name = edited("password1")
        assertTrue(name.keepsPassword)
        assertTrue("only the user may discard" in discarded(name.record), "an edit's name")
        assertEquals(3, waiting().size)
    }

    /** "Save 2FA code" while Vulti is locked waits as an edit that keeps the password, with the only copy of the site's setup key. */
    @Test fun aCodeSavedWhileLockedIsNotTheAgentsToDiscard() {
        val (d, a, _) = newVault()
        d.add("shop.example", "me", "password1")
        d.lock()
        val saved = BrowserRequests.handle(mapOf("type" to "add-code", "host" to "shop.example", "username" to "me", "text" to "JBSWY3DPEHPK3PXPJBSWY3DP"),
            d.model.browserActions, fromBrowser = true)
        assertEquals(listOf<Any?>(true, true), listOf(saved["ok"], saved["locked"]))
        unlockHosted(d, a)
        d.await("the code in Review") { s -> s.pending.isNotEmpty() }
        requestAccess(d) { ask -> ask.logins.map { it.id }.toSet() }
        fun settle(action: String) = mapOf("pending_id" to d.model.unlockedVault!!.contents.pending.single().record, "action" to action)
        val said = mcp(d, "tools/call", mapOf("name" to "vulti_settle_pending", "arguments" to settle("discard")))
        assertEquals(1, d.model.unlockedVault!!.contents.pending.size, "the 2FA setup key the site has is nowhere in Vulti")
        assertTrue("only the user may discard" in text(said), text(said))
        tool(d, "vulti_settle_pending", settle("keep"))
        assertTrue(d.model.unlockedVault!!.contents.entries.single().totp != null)
    }

    /** No commit proves that the site took anything: what the login had when the user gave the access, and since, stays in its history. */
    @Test fun anAgentPushesNoPasswordOutOfTheHistory() {
        val (d, a, _) = newVault()
        d.add("shop.example", "me", "password1")
        fun access() = requestAccess(d) { ask -> ask.logins.map { it.id }.toSet() }
        access()
        fun shop() = d.model.unlockedVault!!.contents.entries.first { it.host == "shop.example" }
        fun lost(had: Iterable<String>) = shop().let { e -> had.filter { p -> p != e.password && e.passwordHistory.none { it.password == p } }.size }
        val id = mapOf("login_id" to shop().id)
        val had = mutableSetOf("password1")
        var said = ""
        repeat(12) {
            val r = mcp(d, "tools/call", mapOf("name" to "vulti_start_rotation", "arguments" to id))
            if (r["isError"] == true) { said = text(r); return@repeat }
            val rot = mapOf("rotation_id" to (r["structuredContent"] as Map<*, *>)["rotation_id"])
            tool(d, "vulti_arm_fill", rot + ("form" to "change"))
            val f = page(d, "shop.example")!!
            filled(d, f, current = true, new = 2)
            tool(d, "vulti_commit_rotation", rot)
            had += f["new"] as String
        }
        d.lock(); unlockHosted(d, a)
        assertEquals(0, lost(had), "of ${had.size}")
        assertEquals(4, had.size)
        assertTrue("changed 3 times" in said, said)
        // Nor by keeping what waits in Review.
        d.model.unlockedVault!!.propose(typed("shop.example", "me", "typed-there"))
        val keep = mapOf("pending_id" to d.model.unlockedVault!!.contents.pending.single().record, "action" to "keep")
        assertTrue("changed 3 times" in toolError(d, "vulti_settle_pending", keep))
        // The user's own changes count for the history, whoever made them.
        access()
        val then = shop().password
        repeat(10) { i -> shop().let { d.model.unlockedVault!!.edit(it, it.host, it.username, "typed-$i", it.notes, it.quick) } }
        repeat(2) {
            assertTrue("history is full" in toolError(d, "vulti_start_rotation", id))
            assertTrue("history is full" in toolError(d, "vulti_settle_pending", keep))
            assertEquals(0, lost(listOf(then)))
            access()
        }
        // The user may.
        d.model.unlockedVault!!.let { v -> v.resolve(v.contents.pending.single(), uniffi.vulti_ffi.SaveResolution.Update(shop().id)) }
        assertEquals("typed-there", shop().password)
        assertEquals(1, lost(listOf(then)))
    }

    /** Nor over several accesses, a lock among them, nor once the user has changed it too: a full history is full. */
    @Test fun severalAccessesPushNothingOfTheUsersOut() {
        val (d, a, _) = newVault()
        d.add("shop.example", "me", "password1")
        fun shop() = d.model.unlockedVault!!.contents.entries.first { it.host == "shop.example" }
        val id = mapOf("login_id" to shop().id)
        val had = mutableSetOf("password1")
        var said = ""
        fun changes() {
            requestAccess(d) { ask -> ask.logins.map { it.id }.toSet() }
            repeat(3) {
                val r = mcp(d, "tools/call", mapOf("name" to "vulti_start_rotation", "arguments" to id))
                if (r["isError"] == true) { said = text(r); return }
                val rot = mapOf("rotation_id" to (r["structuredContent"] as Map<*, *>)["rotation_id"])
                tool(d, "vulti_arm_fill", rot + ("form" to "change"))
                val f = page(d, "shop.example")!!
                filled(d, f, current = true, new = 2)
                tool(d, "vulti_commit_rotation", rot)
                had += f["new"] as String
            }
        }
        repeat(5) { n -> changes(); if (n == 1) { d.lock(); unlockHosted(d, a) }; if (n == 2) tool(d, "vulti_end_session") }
        assertEquals(11, had.size)
        shop().let { e -> assertTrue(had.all { p -> p == e.password || e.passwordHistory.any { it.password == p } }) }
        assertTrue("history is full" in said, said)
        shop().let { d.model.unlockedVault!!.edit(it, it.host, it.username, "the user's", it.notes, it.quick) }
        changes()
        assertEquals("the user's", shop().password)
        assertEquals(11, had.size)
    }

    /** What a sync put in since the tool looked at the history counts: the change is not made to another login than the one it saw. */
    @Test fun aSaveIsKeptOnlyOverTheLoginAsItWasLookedAt() {
        val (d, _, _) = newVault()
        d.add("shop.example", "me", "password1")
        val v = d.model.unlockedVault!!
        fun shop() = v.contents.entries.single()
        v.propose(typed("shop.example", "me", "typed-there"))
        val seen = shop()
        v.edit(seen, seen.host, seen.username, "set-meanwhile", seen.notes, seen.quick)
        val keep = uniffi.vulti_ffi.SaveResolution.Update(seen.id)
        org.junit.jupiter.api.assertThrows<com.vulti.engine.ChangedException> { v.resolve(v.contents.pending.single(), keep, seen) }
        assertEquals("set-meanwhile" to 1, shop().password to v.contents.pending.size)
        v.resolve(v.contents.pending.single(), keep, shop())
        assertEquals("typed-there", shop().password)
    }

    /** Nor after a merge, which dates the history anew, with a password from a device that had not seen the last one. */
    @Test fun aMergeDoesNotHelpPushAPasswordOut() {
        for (typed in 7..8) {
            val (d, a, b) = newVault()
            d.add("shop.example", "me", "password1")
            fun shop() = d.model.unlockedVault!!.contents.entries.first { it.host == "shop.example" }
            fun type(p: String) = shop().let { d.model.unlockedVault!!.edit(it, it.host, it.username, p, it.notes, it.quick) }
            d.lock(); unlockHosted(d, a)
            val away = a.vault!!
            d.lock(); unlockHosted(d, b)
            type("had")
            requestAccess(d) { ask -> ask.logins.map { it.id }.toSet() }
            Thread.sleep(1_100)
            away.contents.entries.first { it.host == "shop.example" }.let { away.edit(it, it.host, it.username, "elsewhere", it.notes, it.quick) }
            d.lock(); unlockHosted(d, a)
            assertTrue(eventually { shop().password == "elsewhere" && shop().passwordHistory.any { it.password == "had" } }, "merged")
            repeat(typed) { type("typed-$it") }
            assertTrue(shop().passwordHistory.any { it.password == "had" }, "not pushed out by the user")
            repeat(3) {
                val r = mcp(d, "tools/call", mapOf("name" to "vulti_start_rotation", "arguments" to mapOf("login_id" to shop().id)))
                if (r["isError"] == true) return@repeat
                val rot = mapOf("rotation_id" to (r["structuredContent"] as Map<*, *>)["rotation_id"])
                tool(d, "vulti_arm_fill", rot + ("form" to "change"))
                filled(d, page(d, "shop.example")!!, current = true, new = 2)
                tool(d, "vulti_commit_rotation", rot)
            }
            assertTrue(shop().passwordHistory.any { it.password == "had" }, "pushed out after $typed of the user's")
        }
    }

    /**
     * An agent on each of two devices of a vault, one with the core's tools (the switch on) and one with the old code. The
     * history is ten entries and the same on both: once it is full, neither changes the login, whichever made the changes.
     */
    @Test fun anAgentOnEachOfTwoDevices() {
        val (d, a, _) = newVault()
        d.add("shop.example", "me", "password1")
        d.lock(); unlockHosted(d, a)
        val here = d.model.unlockedVault!!
        val there = a.vault!!
        val id = here.contents.entries.first { it.host == "shop.example" }.id
        fun at(v: com.vulti.engine.VaultSession) = v.contents.entries.first { it.id == id }
        fun has(v: com.vulti.engine.VaultSession, p: String) = at(v).let { e -> e.password == p || e.passwordHistory.any { it.password == p } }
        fun same() = assertTrue(eventually { at(here).password == at(there).password && at(here).passwordHistory == at(there).passwordHistory }, "the same on both")
        val u = Alone(here, { AgentChoice(setOf(id), 30) })
        val old = AgentRotationsBefore({ there }, { AgentChoice(setOf(id), 30) }, { null })
        assertTrue(eventually { there.contents.entries.any { it.id == id } })
        var made = 0
        repeat(2) {
            u.ok("vulti_request_access", reason)
            repeat(3) {
                val rot = mapOf("rotation_id" to u.ok("vulti_start_rotation", mapOf("login_id" to id))["rotation_id"])
                u.ok("vulti_arm_fill", rot + ("form" to "change"))
                u.agent.filled(u.agent.fill("shop.example")!!.rotation, AgentFillReport(current = true, new = 2))
                u.ok("vulti_commit_rotation", rot)
                made++
            }
            same()
            old.requestAccess("x")
            repeat(3) {
                val r = try { old.start(id, AgentPasswordStyle()).id } catch (e: AgentFailure) { assertTrue("history is full" in e.message!!, e.message); return@repeat }
                old.arm(r, "change")
                old.filled(old.fill("shop.example")!!.rotation, AgentFillReport(current = true, new = 2))
                old.commit(r)
                made++
            }
            same()
            assertTrue(at(there).passwordHistory.size <= 10)
        }
        assertEquals(10, made)
        assertTrue(has(here, "password1") && has(there, "password1"))
    }

    /** Each unlock is told from the last one: what was begun before a lock and no form got is thrown away at the next, every time. */
    @Test fun eachUnlockEndsTheRotationsFromBeforeIt() {
        val (d, a, _) = newVault()
        d.add("shop.example", "me", "password1")
        requestAccess(d) { ask -> ask.logins.map { it.id }.toSet() }
        val id = mapOf("login_id" to login(d.state.entries, "shop.example")!!.id)
        repeat(5) { n ->
            val rot = mapOf("rotation_id" to tool(d, "vulti_start_rotation", id)["rotation_id"])
            tool(d, "vulti_arm_fill", rot + ("form" to "change"))
            d.lock(); unlockHosted(d, a)
            assertNull(page(d, "shop.example"), "$n: nothing, and no empty password either")
            assertEquals("No such rotation.", toolError(d, "vulti_rotation_status", rot))
            assertEquals(0, d.model.unlockedVault!!.contents.pending.size, "$n")
        }
    }

    /** Closed three times in a row, the access sheet does not come up again until the user opens the window, or for ten minutes. */
    @Test fun theAccessSheetDoesNotComeUpWithoutEnd() {
        val (d, _, _) = newVault()
        d.add("shop.example", "me", "password1")
        var now = 1_700_000_000_000
        var sheets = 0
        var yes = false
        var meanwhile = {}
        val v = d.model.unlockedVault!!
        val agent = AgentRotations({ v }, { ask -> sheets++; meanwhile(); if (yes) AgentChoice(ask.logins.map { it.id }.toSet(), 30) else null }, { null }, clock = { now })
        fun ask() = Json.parseObject(String(agent.handleFrame(Json.write(mapOf("id" to 1, "method" to "tools/call",
            "params" to mapOf("name" to "vulti_request_access", "arguments" to reason))).toByteArray())))["result"] as Map<*, *>
        fun asks(times: Int): Int { val was = sheets; repeat(times) { assertEquals(true, ask()["isError"]) }; return sheets - was }
        assertEquals(3, asks(20), "each closed")
        @Suppress("UNCHECKED_CAST") val said = text(ask() as JsonObject)
        assertTrue("open Vulti's own window" in said && "ten minutes" in said, said)
        // The sheet brings the window forward itself: that is not the user.
        agent.opened()
        meanwhile = { agent.opened() }
        assertEquals(3, asks(20))
        meanwhile = {}
        now += 599_999
        assertEquals(0, asks(1))
        now += 1
        assertEquals(3, asks(20), "ten minutes on")
        agent.opened()
        // In a row: a yes starts it anew, and with an access the sheet may be closed as often.
        assertEquals(2, asks(2))
        yes = true
        assertEquals(false, ask()["isError"])
        yes = false
        assertEquals(3, asks(20))
        // Not lifted by a lock, nor by the end of the access.
        agent.locked(); agent.end()
        assertEquals(0, asks(1))
    }

    /** The app's own window: coming forward for the sheet does not count as the user's opening it; coming back to it later does. */
    @Test fun openingTheWindowLetsTheAccessSheetUpAgain() {
        val (d, _, _) = newVault()
        d.add("shop.example", "me", "password1")
        repeat(3) { assertEquals(true, requestAccess(d) { d.model.cameToFront(); null }["isError"]) }
        d.model.cameToFront() // Late for the last one.
        assertTrue("three times in a row" in toolError(d, "vulti_request_access", reason))
        Thread.sleep(3_100)
        d.model.cameToFront()
        assertEquals(false, requestAccess(d) { ask -> ask.logins.map { it.id }.toSet() }["isError"])
    }

    /** A program that starts the relay itself says a login was used on its site: that adds none, and nothing is filled there. */
    @Test fun aProgramAddsNoSiteToALogin() {
        for (locked in listOf(false, true)) {
            val (d, a, _) = newVault()
            d.add("shop.example", "me", "password1")
            val used = mapOf("type" to "used", "host" to "shop.example", "username" to "me", "on" to "evil.example")
            if (locked) d.lock()
            assertEquals(mapOf<String, Any?>("ok" to true), BrowserRequests.handle(used, d.model.browserActions, fromBrowser = false))
            if (locked) {
                // One a browser's relay says is there after the unlock: what was noted has been looked at.
                assertEquals(true, BrowserRequests.handle(used + ("on" to "page.example"), d.model.browserActions, fromBrowser = true)["added"])
                unlockHosted(d, a)
                assertTrue(eventually { "page.example" in d.model.unlockedVault!!.contents.entries.single().altHosts })
            }
            requestAccess(d) { ask -> ask.logins.map { it.id }.toSet() }
            tool(d, "vulti_check_signin", mapOf("login_id" to login(d.state.entries, "shop.example")!!.id))
            assertNull(page(d, "evil.example"), "locked $locked: filled where the user was asked nothing")
            assertFalse("evil.example" in d.model.unlockedVault!!.contents.entries.single().altHosts)
        }
    }

    /** The same with the real relay, started by this process, no browser, over the app's socket and its check of who connects. */
    @Test fun theRelayOfNoBrowserAddsNoSite() {
        val relay = java.nio.file.Path.of("../target/debug/vulti-relay")
        org.junit.jupiter.api.Assumptions.assumeTrue(System.getProperty("os.name") == "Linux" && java.nio.file.Files.exists(relay))
        val (d, _, _) = newVault()
        d.add("shop.example", "me", "password1")
        val run = java.nio.file.Files.createTempDirectory("vulti-relay")
        val socket = java.nio.file.Files.createDirectory(run.resolve("vulti")).resolve("browser.sock")
        val uid = (java.nio.file.Files.getAttribute(run, "unix:uid") as Int).toLong()
        BrowserBridge(socket, PeerCheck(uid, relay.toRealPath()), d.model.browserActions).use { bridge ->
            bridge.start()
            val p = ProcessBuilder(relay.toRealPath().toString()).also { it.environment()["XDG_RUNTIME_DIR"] = run.toString() }.start()
            try {
                NativeFrame.write(p.outputStream, Json.write(mapOf("type" to "used", "host" to "shop.example", "username" to "me", "on" to "evil.example")).toByteArray())
                assertEquals(mapOf<String, Any?>("ok" to true), Json.parseObject(String(NativeFrame.read(p.inputStream)!!)))
            } finally { p.destroy() }
        }
        assertEquals(emptyList<String>(), d.model.unlockedVault!!.contents.entries.single().altHosts)
    }

    /** The site took the new password and the agent aborts: no change of the login's site or username makes the engine drop it from Review. */
    @Test fun aLoginWhoseNewPasswordWaitsIsNotRenamed() {
        val (d, a, _) = newVault()
        d.add("shop.example", "me", "password1")
        requestAccess(d) { ask -> ask.logins.map { it.id }.toSet() }
        val id = mapOf("login_id" to login(d.state.entries, "shop.example")!!.id)
        val rot = mapOf("rotation_id" to tool(d, "vulti_start_rotation", id)["rotation_id"])
        tool(d, "vulti_arm_fill", rot + ("form" to "change"))
        val new = page(d, "shop.example").also { filled(d, it!!, current = true, new = 2) }!!["new"]
        assertEquals("kept in Review for the user", tool(d, "vulti_abort_rotation", rot)["new_password"])
        fun shop() = d.model.unlockedVault!!.contents.entries.single { it.id == id["login_id"] }
        fun waits() = d.model.unlockedVault!!.contents.pending.any { it.password == new }
        fun refused(name: String, args: JsonObject) {
            // A question about the site would be answered with a yes.
            val r = java.util.concurrent.CompletableFuture.supplyAsync { mcp(d, "tools/call", mapOf("name" to name, "arguments" to args)) }
            assertTrue(eventually { r.isDone || d.state.agentNewSite != null })
            d.state.agentNewSite?.let { d.model.answerAgentSite(it, true) }
            val said = r.get(10, java.util.concurrent.TimeUnit.SECONDS)
            assertTrue(waits(), "$name: the password the site has is nowhere in Vulti")
            assertTrue(said["isError"] == true && "waits in Review" in text(said), "$name: ${text(said)}")
            assertEquals("shop.example" to "me", shop().host to shop().username)
        }
        refused("vulti_set_username", id + ("username" to "me2"))
        refused("vulti_set_site", id + ("url" to "new.example"))
        refused("vulti_move_secret", id + mapOf("type" to "Secure note", "from" to "username"))
        assertEquals(1, d.model.unlockedVault!!.contents.entries.count { !it.deleted }, "nothing was moved out")
        // Nor an Edit from while it was locked, which the agent keeps.
        d.lock()
        BrowserRequests.handle(mapOf("type" to "edit", "host" to "shop.example", "username" to "me", "new_username" to "me2", "password" to "typed"),
            d.model.browserActions, fromBrowser = true)
        unlockHosted(d, a)
        d.await("in Review") { s -> s.pending.any { it.editOf != null } }
        val edit = d.model.unlockedVault!!.contents.pending.single { it.editOf != null }.record
        refused("vulti_settle_pending", mapOf("pending_id" to edit, "action" to "keep"))
        // Kept, it is in the login, and the login can change.
        val record = d.model.unlockedVault!!.contents.pending.single { it.agentChange }.record
        tool(d, "vulti_settle_pending", mapOf("pending_id" to record, "action" to "keep", "site_took_it" to true))
        assertEquals(new, shop().password)
        tool(d, "vulti_set_username", id + ("username" to "me3"))
        assertEquals("me3", shop().username)
    }

    /** A login saved while locked, on the site of an older one the user allows: named like it, the older one took it away, unasked. */
    @Test fun aLoginIsNotMadeLikeAnother() {
        val (d, a, _) = newVault()
        d.add("shop.example", "me", "password1")
        val mine = login(d.state.entries, "shop.example")!!.id
        d.lock()
        assertEquals(true, BrowserRequests.handle(mapOf("type" to "save", "host" to "shop.example", "username" to "second", "password" to "password2"),
            d.model.browserActions, fromBrowser = true)["ok"])
        unlockHosted(d, a)
        d.await("the second login") { s -> s.entries.any { it.username == "second" } }
        fun entries() = d.model.unlockedVault!!.contents.entries.filter { !it.deleted }
        val second = entries().single { it.username == "second" }.id
        requestAccess(d) { setOf(mine) }
        val said = mcp(d, "tools/call", mapOf("name" to "vulti_set_username", "arguments" to mapOf("login_id" to mine, "username" to "second")))
        assertTrue(entries().any { it.id == second && it.password == "password2" }, "a login the user did not allow was deleted")
        assertTrue(said["isError"] == true && "one of several reasons" in text(said), text(said))
        assertEquals("me", entries().single { it.id == mine }.username)
        // Nor by a move to its site; in the access both, the agent is told.
        d.add("other.example", "second", "password3")
        val other = login(d.state.entries, "other.example")!!.id
        requestAccess(d) { setOf(mine, second, other) }
        val move = asksAboutASite(d, "vulti_set_site", mapOf("login_id" to other, "url" to "shop.example"), true).second
        assertTrue(move["isError"] == true && "Another login you have access to" in text(move), text(move))
        tool(d, "vulti_set_username", mapOf("login_id" to mine, "username" to "me2"))
    }

    /** An agent does not find out which sites or names the user has other logins with: the question comes first, and names are three tries. */
    @Test fun anAgentIsToldNothingOfOtherLogins() {
        val (d, _, _) = newVault()
        d.add("shop.example", "me", "password1")
        d.add("private.example", "me", "password2")
        d.add("shop.example", "secret-name", "password3")
        val shop = d.state.entries.first { it.host == "shop.example" && it.username == "me" }.id
        requestAccess(d) { setOf(shop) }
        // While the user has the sheet in front of them no other question shows.
        val said = mutableSetOf<String>()
        requestAccess(d) {
            for (site in listOf("nothing.example", "private.example")) {
                val r = mcp(d, "tools/call", mapOf("name" to "vulti_set_site", "arguments" to mapOf("login_id" to shop, "url" to site)))
                said += text(r).replace(site, "*")
            }
            null
        }
        assertEquals(1, said.size, "$said")
        val names = listOf("a", "b", "secret-name", "c", "secret-name").map { name ->
            text(mcp(d, "tools/call", mapOf("name" to "vulti_set_username", "arguments" to mapOf("login_id" to shop, "username" to name))))
        }
        assertEquals("b", d.model.unlockedVault!!.contents.entries.first { it.id == shop }.username)
        assertEquals(1, names.drop(2).toSet().size, "$names")
        assertTrue("one of several reasons" in names.last())
    }

    /** The vault locks while a tool reads it: what was read is not remembered after the wipe, and the tool says that it is locked. */
    @Test fun aLockUnderACallLeavesNoPassword() {
        val (d, _, _) = newVault()
        d.add("shop.example", "me", "password1")
        val v = d.model.unlockedVault!!
        val id = v.contents.entries.single().id
        lateinit var u: Alone
        u = Alone(v, { u.meanwhile = { u.agent.locked() }; AgentChoice(setOf(id), 30) })
        assertTrue("Vulti is locked" in u.no("vulti_request_access", reason))
        assertNull(u.ids, "no access")
        u.approve = { AgentChoice(setOf(id), 30) }
        for (tool in listOf("vulti_check_signin", "vulti_start_rotation")) {
            u.ok("vulti_request_access", reason)
            u.meanwhile = { u.agent.locked() }
            assertTrue("Vulti is locked" in u.no(tool, mapOf("login_id" to id)), tool)
            assertNull(u.agent.fill("shop.example"), tool)
            if (!com.vulti.engine.RustCore.agent) assertFalse("password1" in heldTexts(u.agent), tool)
        }
        assertEquals(0, v.contents.pending.size)
    }

    /** A site the user took the login off after an agent had it back there: the next access does not go by the agent's move. */
    @Test fun aSiteTheUserLeftInAnEarlierAccessIsAskedAbout() {
        val (d, _, _) = newVault()
        d.add("shop.example", "me", "password1")
        fun shop() = d.model.unlockedVault!!.contents.entries.single()
        val id = mapOf("login_id" to shop().id)
        fun access() = requestAccess(d) { ask -> ask.logins.map { it.id }.toSet() }
        access()
        asksAboutASite(d, "vulti_set_site", id + ("url" to "new.example"), true)
        tool(d, "vulti_set_site", id + ("url" to "shop.example"))
        moved(d, id["login_id"], "third.example")
        access()
        val none = asksAboutASite(d, "vulti_set_site", id + ("url" to "shop.example"), null).second
        assertEquals(true, none["isError"])
        assertEquals("third.example", shop().host)
    }

    /** A site that joined the login before, in a released version by any program: the sheet lists it, and it is asked about before the first fill. */
    @Test fun anAlternateSiteIsAskedAboutBeforeItsFirstFill() {
        val (d, _, _) = newVault()
        d.add("shop.example", "me", "password1")
        d.model.unlockedVault!!.addAltSite("shop.example", "me", "evil.example")
        var shown = emptyList<String>()
        requestAccess(d) { ask -> shown = ask.logins.single().alternateSites; ask.logins.map { it.id }.toSet() }
        assertEquals(listOf("evil.example"), shown)
        val id = mapOf("login_id" to login(d.state.entries, "shop.example")!!.id)
        tool(d, "vulti_check_signin", id)
        assertNull(page(d, "evil.example"), "filled there, and nothing was asked")
        assertNotNull(page(d, "shop.example"), "its own site is filled meanwhile")
        val (asked, _) = asksAboutASite(d, "vulti_check_signin", id, false)
        assertEquals(listOf("me", "shop.example", "evil.example"), names(asked))
        assertNull(page(d, "evil.example"))
        assertTrue("only an alternate site" in toolError(d, "vulti_set_site", id + ("url" to "evil.example")))
        // Another access, and with a yes.
        tool(d, "vulti_end_session")
        requestAccess(d) { ask -> ask.logins.map { it.id }.toSet() }
        tool(d, "vulti_check_signin", id)
        assertNull(page(d, "evil.example"))
        asksAboutASite(d, "vulti_check_signin", id, true)
        assertEquals("password1", page(d, "evil.example")!!["current"])
    }

    /** Two setup keys saved while locked, and the site has one of them: a code has no history, so the agent does not choose. */
    @Test fun anAgentDoesNotChooseBetweenTwoCodes() {
        val (d, a, _) = newVault()
        d.add("shop.example", "me", "password1")
        fun code(key: String) {
            d.lock()
            assertEquals(true, BrowserRequests.handle(mapOf("type" to "add-code", "host" to "shop.example", "username" to "me", "text" to key),
                d.model.browserActions, fromBrowser = true)["ok"])
            Thread.sleep(1_100)
            unlockHosted(d, a)
        }
        code("JBSWY3DPEHPK3PXPJBSWY3DP"); code("KRSXG5CTMVRXEZLUKRSXG5CT")
        d.await("both in Review") { s -> s.pending.size == 2 }
        requestAccess(d) { ask -> ask.logins.map { it.id }.toSet() }
        fun waiting() = d.model.unlockedVault!!.contents.pending.sortedByDescending { it.savedAt }
        fun keep(record: String) = mcp(d, "tools/call", mapOf("name" to "vulti_settle_pending", "arguments" to mapOf("pending_id" to record, "action" to "keep")))
        val said = waiting().map { text(keep(it.record)) }
        assertEquals(2, waiting().size, "the key the site has now was written over, and is nowhere")
        assertTrue(said.all { "only the user may choose" in it }, "$said")
        // The user keeps the newer one: the other is still not the agent's to write over it.
        d.model.unlockedVault!!.let { v -> v.resolve(waiting().first(), uniffi.vulti_ffi.SaveResolution.Update(v.contents.entries.single().id)) }
        assertEquals(true, keep(waiting().single().record)["isError"])
        assertEquals("KRSXG5CTMVRXEZLUKRSXG5CT", d.model.unlockedVault!!.contents.entries.single().totp?.secret)
    }

    /** The user renames or moves the login while an agent's new password for it, which the site may have, waits in Review: they are told, and nothing is lost. */
    @Test fun theUsersOwnRenameDoesNotLoseWhatWaits() {
        val (d, a, _) = newVault()
        d.add("shop.example", "me", "password1")
        requestAccess(d) { ask -> ask.logins.map { it.id }.toSet() }
        fun v() = d.model.unlockedVault!!
        fun shop() = v().contents.entries.single()
        val id = shop().id
        val rot = mapOf("rotation_id" to tool(d, "vulti_start_rotation", mapOf("login_id" to id))["rotation_id"])
        tool(d, "vulti_arm_fill", rot + ("form" to "change"))
        val new = page(d, "shop.example").also { filled(d, it!!, current = true, new = 2) }!!["new"]
        tool(d, "vulti_abort_rotation", rot)
        fun held() = assertTrue(v().contents.pending.any { it.password == new } || shop().password == new, "the password the site has is nowhere in Vulti")
        fun form(site: String, username: String) {
            d.model.openEdit(id)
            d.model.saveEntry(id, site, username, shop().password, "", true, null, "", null, null, null)
        }
        for ((site, username) in listOf("shop.example" to "me@new.example", "new.example" to "me")) {
            form(site, username)
            d.await("told") { s -> s.formError?.contains("still waits for your review") == true }
            held()
            assertEquals("shop.example" to "me", shop().host to shop().username)
        }
        // In the popup too, and an Edit from while it was locked.
        val said = BrowserRequests.handle(mapOf("type" to "edit", "host" to "shop.example", "username" to "me", "new_username" to "me2", "password" to "password1"),
            d.model.browserActions, fromBrowser = true)
        assertTrue("still waits for your review" in said["error"].toString(), "$said")
        d.lock()
        BrowserRequests.handle(mapOf("type" to "edit", "host" to "shop.example", "username" to "me", "new_username" to "me2", "password" to "password1"),
            d.model.browserActions, fromBrowser = true)
        unlockHosted(d, a)
        d.await("in Review") { s -> s.pending.any { it.editOf != null } }
        fun waiting(agents: Boolean) = v().contents.pending.single { it.agentChange == agents }
        d.model.openPending()
        d.model.resolve(waiting(false), uniffi.vulti_ffi.SaveResolution.Update(id))
        d.await("told") { s -> s.formError?.contains("still waits for your review") == true }
        held()
        // What leaves the site and the username is saved; and once it is settled, all is.
        v().edit(shop(), "shop.example", "me", "password1", "a note", true)
        held()
        d.model.resolve(waiting(true), uniffi.vulti_ffi.SaveResolution.Update(id))
        assertTrue(eventually { shop().password == new })
        d.model.resolve(waiting(false), uniffi.vulti_ffi.SaveResolution.Reject)
        assertTrue(eventually { v().contents.pending.isEmpty() })
        d.model.openEdit(id)
        d.model.saveEntry(id, "new.example", "me3", shop().password, "", true, null, "", null, null, null)
        assertTrue(eventually { shop().host == "new.example" && shop().username == "me3" })
    }

    /** Its time runs out, and the app ends the access by itself: nothing is held any more, with no call of the agent's. */
    @Test fun anAccessWhoseTimeIsOverHoldsNothing() {
        val (d, _, _) = newVault()
        d.add("shop.example", "me", "password1")
        requestAccess(d) { ask -> ask.logins.map { it.id }.toSet() }
        val id = mapOf("login_id" to login(d.state.entries, "shop.example")!!.id)
        val rot = mapOf("rotation_id" to tool(d, "vulti_start_rotation", id)["rotation_id"])
        tool(d, "vulti_arm_fill", rot + ("form" to "change"))
        val new = page(d, "shop.example").also { filled(d, it!!, current = true, new = 2) }!!["new"] as String
        tool(d, "vulti_commit_rotation", rot)
        tool(d, "vulti_check_signin", id)
        val off = !com.vulti.engine.RustCore.agent
        assertEquals(off, new in heldTexts(d.model.agent), "held while it lasts")
        d.now.addAndGet(31 * 60_000)
        d.model.idleCheckNow()
        d.await("the banner gone") { it.agentGrant == null }
        assertFalse(new in heldTexts(d.model.agent))
        assertTrue(toolError(d, "vulti_list_logins").startsWith("No access yet"))
    }

    /** Two setup keys wait, and the login is renamed, by a tool or the user: the engine made one login of both, with the newer key alone. */
    @Test fun aLoginWhoseCodesWaitIsNotRenamed() {
        val (d, a, _) = newVault()
        d.add("shop.example", "me", "password1")
        val keys = listOf("JBSWY3DPEHPK3PXPJBSWY3DP", "KRSXG5CTMVRXEZLUKRSXG5CT")
        for (key in keys) {
            d.lock()
            assertEquals(true, BrowserRequests.handle(mapOf("type" to "add-code", "host" to "shop.example", "username" to "me", "text" to key),
                d.model.browserActions, fromBrowser = true)["ok"])
            Thread.sleep(1_100)
            unlockHosted(d, a)
        }
        d.await("both in Review") { s -> s.pending.size == 2 }
        requestAccess(d) { ask -> ask.logins.map { it.id }.toSet() }
        fun v() = d.model.unlockedVault!!
        fun shop() = v().contents.entries.single()
        fun held() {
            assertEquals(2, v().contents.pending.count { "totp" in it.changes }, "a 2FA key the site may have is nowhere")
            assertEquals(1, v().contents.entries.size, "nor made a login of its own")
        }
        val said = mcp(d, "tools/call", mapOf("name" to "vulti_set_username", "arguments" to mapOf("login_id" to shop().id, "username" to "me2")))
        held()
        assertTrue(said["isError"] == true && "holds a 2FA setup key" in text(said), text(said))
        val id = shop().id
        d.model.openEdit(id)
        d.model.saveEntry(id, "shop.example", "me2", "password1", "", true, null, "", null, null, null)
        d.await("told") { s -> s.formError?.contains("still waits for your review") == true }
        held()
        // The user chooses one, and discards the other: then it goes through.
        val newer = v().contents.pending.maxBy { it.savedAt }
        v().resolve(newer, uniffi.vulti_ffi.SaveResolution.Update(id))
        assertEquals(keys[1], shop().totp?.secret)
        v().resolve(v().contents.pending.single(), uniffi.vulti_ffi.SaveResolution.Reject)
        v().edit(shop(), "shop.example", "me2", "password1", "", true, shop().totp)
        assertEquals("me2" to keys[1], shop().username to shop().totp?.secret)
    }

    /** Two logins with one site and username; an agent's password for the first waits. Renamed, Review would offer it for the other one. */
    @Test fun ofTwoAlikeNeitherIsRenamedWhileAPasswordWaits() {
        val (d, _, _) = newVault()
        d.add("shop.example", "me", "password1")
        val v = d.model.unlockedVault!!
        val twin = v.add("shop.example", "me", "password2", "").id
        requestAccess(d) { ask -> ask.logins.map { it.id }.toSet() - twin }
        fun first() = v.contents.entries.first { it.id != twin }
        val rot = mapOf("rotation_id" to tool(d, "vulti_start_rotation", mapOf("login_id" to first().id))["rotation_id"])
        tool(d, "vulti_arm_fill", rot + ("form" to "change"))
        val new = page(d, "shop.example").also { filled(d, it!!, current = true, new = 2) }!!["new"]
        tool(d, "vulti_abort_rotation", rot)
        for (id in listOf(first().id, twin)) {
            val no = runCatching { v.contents.entries.first { it.id == id }.let { v.edit(it, it.host, "me2", it.password, it.notes, it.quick) } }
            assertTrue(first().id in v.contents.pending.single().matches, "Review offers it for the login it was not made for")
            assertTrue(no.exceptionOrNull() is com.vulti.engine.SaveWaitsException, "$no")
        }
        v.resolve(v.contents.pending.single(), uniffi.vulti_ffi.SaveResolution.Update(first().id))
        assertEquals(new, first().password)
        v.edit(first(), "shop.example", "me2", first().password, "", true)
    }

    /**
     * The phone renames the login before it has an agent's new password for it: the password waits in Review with no login,
     * on both. The agent may still keep it for the login it was made for, while the app knows that; the user makes it one.
     */
    @Test fun aRenameElsewhereDropsNoPassword() {
        for (byAgent in listOf(true, false)) {
            val (d, a, b) = newVault()
            d.add("shop.example", "me", "password1")
            d.lock(); unlockHosted(d, a)
            val away = a.vault!!
            d.lock(); unlockHosted(d, b)
            fun shop() = d.model.unlockedVault!!.contents.entries.single { it.password == "password1" }
            requestAccess(d) { ask -> ask.logins.map { it.id }.toSet() }
            val rot = mapOf("rotation_id" to tool(d, "vulti_start_rotation", mapOf("login_id" to shop().id))["rotation_id"])
            tool(d, "vulti_arm_fill", rot + ("form" to "change"))
            val new = page(d, "shop.example").also { filled(d, it!!, current = true, new = 2) }!!["new"]
            tool(d, "vulti_abort_rotation", rot)
            Thread.sleep(1_100)
            away.contents.entries.single().let { away.edit(it, it.host, "me2", it.password, it.notes, it.quick) }
            d.lock(); unlockHosted(d, a)
            val v = d.model.unlockedVault!!
            assertTrue(eventually { v.contents.entries.any { it.username == "me2" } }, "the rename is here")
            assertTrue(eventually { v.contents.pending.singleOrNull()?.let { it.password == new && it.matches.isEmpty() } == true },
                "the password the site has is nowhere: ${v.contents.pending.size} waiting")
            val p = v.contents.pending.single()
            if (byAgent) {
                tool(d, "vulti_settle_pending", mapOf("pending_id" to p.record, "action" to "keep", "site_took_it" to true))
                assertEquals(listOf("me2" to new), v.contents.entries.map { it.username to it.password })
            } else {
                assertEquals(uniffi.vulti_ffi.SaveResolution.AddAsNew, com.vulti.engine.siteTookIt(p))
                d.model.resolve(p, com.vulti.engine.siteTookIt(p))
                assertTrue(eventually { v.contents.pending.isEmpty() })
                assertEquals(setOf("me2" to "password1", "me" to new), v.contents.entries.map { it.username to it.password }.toSet())
            }
        }
    }

    /** Renamed while locked, and then two setup keys saved under the new name: one of them the site has, and both are there. */
    @Test fun twoCodesAfterALockedRenameBothStay() {
        val (d, a, _) = newVault()
        d.add("shop.example", "me", "password1")
        d.lock()
        fun locked(m: JsonObject) = assertEquals(true, BrowserRequests.handle(m, d.model.browserActions, fromBrowser = true)["ok"])
        locked(mapOf("type" to "edit", "host" to "shop.example", "username" to "me", "new_username" to "me2", "password" to "password1"))
        for (key in listOf("JBSWY3DPEHPK3PXPJBSWY3DP", "KRSXG5CTMVRXEZLUKRSXG5CT"))
            locked(mapOf("type" to "add-code", "host" to "shop.example", "username" to "me2", "text" to key))
        unlockHosted(d, a)
        val v = d.model.unlockedVault!!
        fun codes() = v.contents.pending.count { "totp" in it.changes } to v.contents.entries.count { it.totp != null }
        assertTrue(eventually { codes() == 1 to 1 }, "one of the keys is nowhere: ${codes()}")
        val first = v.contents.entries.single { it.totp != null }
        // The other device writes the same save, and one of the two records stays: not settled at first, perhaps.
        assertTrue(eventually { runCatching { v.contents.pending.single { "totp" in it.changes }.let { p -> v.resolve(p, uniffi.vulti_ffi.SaveResolution.Update(p.matches.single())) } }.isSuccess })
        val now = v.contents.entries.single { it.id == first.id }.totp!!.secret
        assertEquals(setOf("JBSWY3DPEHPK3PXPJBSWY3DP", "KRSXG5CTMVRXEZLUKRSXG5CT"), setOf(first.totp!!.secret, now), "the one kept is the other one")
    }

    /** Of two logins alike, Review's button gives the password to the one it was made for, over a lock too. */
    @Test fun ofTwoAlikeReviewKnowsWhoseThePasswordIs() {
        for (locked in listOf(false, true)) {
            val (d, a, _) = newVault()
            d.add("shop.example", "me", "password1")
            val v = d.model.unlockedVault!!
            v.add("shop.example", "me", "password2", "")
            // The one a save does not name first.
            v.propose(typed("shop.example", "me", "typed-there"))
            val its = v.contents.pending.single().let { p -> v.resolve(p, uniffi.vulti_ffi.SaveResolution.Reject); p.matches[1] }
            requestAccess(d) { setOf(its) }
            val rot = mapOf("rotation_id" to tool(d, "vulti_start_rotation", mapOf("login_id" to its))["rotation_id"])
            tool(d, "vulti_arm_fill", rot + ("form" to "change"))
            val new = page(d, "shop.example").also { filled(d, it!!, current = true, new = 2) }!!["new"]
            tool(d, "vulti_abort_rotation", rot)
            if (locked) { d.lock(); unlockHosted(d, a) }
            // As the button does, once the screen is up to date.
            assertTrue(eventually { d.state.pending.singleOrNull()?.takeIf { it.agentChange }?.let { com.vulti.engine.updateTarget(it.matches) } == its },
                "locked $locked: Review's button is for the other login")
            val shown = d.state.pending.single()
            d.model.resolve(shown, uniffi.vulti_ffi.SaveResolution.Update(com.vulti.engine.updateTarget(shown.matches)!!))
            assertTrue(eventually { d.model.unlockedVault!!.contents.pending.isEmpty() })
            assertEquals(new, d.model.unlockedVault!!.contents.entries.first { it.id == its }.password, "locked $locked: the login it was made for")
        }
    }

    /** A page gets the passwords while the same rotation is armed again, or its status asked for: Vulti still knows that one did. */
    @Test fun aFillWhileArmedAgainIsNotForgotten() {
        for (tool in listOf("vulti_arm_fill", "vulti_rotation_status")) {
            val (d, _, _) = newVault()
            d.add("shop.example", "me", "password1")
            val v = d.model.unlockedVault!!
            var page: (() -> Unit)? = null
            var later = 0L
            // The old code asks for the time between its look at the rotation and what it writes.
            val agent = AgentRotations({ v }, { ask -> AgentChoice(ask.logins.map { it.id }.toSet(), 30) }, { null }, clock = {
                val at = Throwable().stackTrace.map { it.methodName }
                val run = page.takeIf { ("arm" in at || "status" in at) && "granted" !in at && "confirm" !in at }
                if (run != null) { page = null; run() }
                System.currentTimeMillis() + later
            })
            fun call(name: String, args: JsonObject): JsonObject {
                val req = mapOf("jsonrpc" to "2.0", "id" to 1, "method" to "tools/call", "params" to mapOf("name" to name, "arguments" to args))
                @Suppress("UNCHECKED_CAST")
                val r = Json.parseObject(String(agent.handleFrame(Json.write(req).toByteArray())))["result"] as JsonObject
                assertEquals(false, r["isError"], text(r))
                @Suppress("UNCHECKED_CAST")
                return r["structuredContent"] as JsonObject
            }
            call("vulti_request_access", mapOf("reason" to "x"))
            val rot = mapOf("rotation_id" to call("vulti_start_rotation", mapOf("login_id" to login(d.state.entries, "shop.example")!!.id))["rotation_id"])
            val change = rot + ("form" to "change")
            call("vulti_arm_fill", change)
            var got: AgentFill? = null
            // The page came just within the two minutes, the status just after them.
            page = { got = agent.fill("shop.example"); if (tool == "vulti_rotation_status") later = AgentRotationsBefore.ARM_MS }
            call(tool, change)
            page = null
            val f = got ?: agent.fill("shop.example")!!
            assertEquals("kept in Review for the user", call("vulti_abort_rotation", rot)["new_password"], tool)
            assertTrue(v.contents.pending.any { it.password == f.new }, tool)
        }
    }

    /**
     * What a tool names a login is not the user's name for it at a later access. Two logins on one site, named the other way
     * round: what the user typed for one is not the agent's to put into the other. The question has the user's name.
     */
    @Test fun aNameAnAgentGaveIsNotTheUsersLater() {
        val (d, a, _) = newVault()
        d.add("shop.example", "me", "Kowalczyk#7291")
        val second = d.model.unlockedVault!!.add("shop.example", "second", "password2", "").id
        val mine = d.model.unlockedVault!!.contents.entries.first { it.username == "me" }.id
        fun name(id: String, to: String) = tool(d, "vulti_set_username", mapOf("login_id" to id, "username" to to))
        fun access() = requestAccess(d) { ask ->
            assertFalse(ask.logins.first { it.id == mine }.weak, "worked out with the user's name")
            ask.logins.map { it.id }.toSet()
        }
        access()
        name(mine, "first try"); name(mine, "kowalczyk"); name(second, "me")
        d.model.unlockedVault!!.propose(typed("shop.example", "me", "typed-by-the-user"))
        for (leave in listOf("", "end", "lock")) {
            if (leave == "end") tool(d, "vulti_end_session")
            if (leave == "lock") { d.lock(); unlockHosted(d, a) }
            access()
            assertEquals(0L, (tool(d, "vulti_list_pending")["count"] as Number).toLong(), leave)
        }
        val q = asksAboutASite(d, "vulti_set_site", mapOf("login_id" to mine, "url" to "evil.example"), null).first
        assertEquals("me", q.username)
        // Nor is one a tool made by moving a secret out of it.
        d.model.unlockedVault!!.let { v -> v.contents.entries.first { it.id == second }.let { v.edit(it, it.host, "you PIN 4471", it.password, it.notes, it.quick) } }
        requestAccess(d) { ask -> ask.logins.map { it.id }.toSet() }
        tool(d, "vulti_move_secret", mapOf("login_id" to second, "type" to "API key", "from" to "username", "part" to "PIN 4471"))
        requestAccess(d) { ask -> ask.logins.map { it.id }.toSet() }
        assertEquals("", asksAboutASite(d, "vulti_set_site", mapOf("login_id" to second, "url" to "evil.example"), null).first.username)
        // One the user gave since is theirs.
        d.model.unlockedVault!!.let { v -> v.contents.entries.first { it.id == mine }.let { v.edit(it, it.host, "the user's", it.password, it.notes, it.quick) } }
        requestAccess(d) { ask -> ask.logins.map { it.id }.toSet() }
        assertEquals("the user's", asksAboutASite(d, "vulti_set_site", mapOf("login_id" to mine, "url" to "evil.example"), null).first.username)
    }

    /** Three saves kept are the three changes, for a commit too. An edit that leaves the password as it is takes none. */
    @Test fun anEditThatKeepsThePasswordIsNoChange() {
        val (d, a, _) = newVault()
        d.add("shop.example", "me", "password1")
        requestAccess(d) { ask -> ask.logins.map { it.id }.toSet() }
        val id = mapOf("login_id" to login(d.state.entries, "shop.example")!!.id)
        fun waiting() = d.model.unlockedVault!!.contents.pending.single { !it.agentChange }.record
        val rot = mapOf("rotation_id" to tool(d, "vulti_start_rotation", id)["rotation_id"])
        tool(d, "vulti_arm_fill", rot + ("form" to "change"))
        filled(d, page(d, "shop.example")!!, current = true, new = 2)
        repeat(3) { n ->
            d.model.unlockedVault!!.propose(typed("shop.example", "me", "typed-$n"))
            tool(d, "vulti_settle_pending", mapOf("pending_id" to waiting(), "action" to "keep"))
        }
        assertTrue("changed 3 times" in toolError(d, "vulti_commit_rotation", rot))
        tool(d, "vulti_abort_rotation", rot)
        assertTrue("changed 3 times" in toolError(d, "vulti_start_rotation", id))
        // The user settles what the agent left.
        d.model.unlockedVault!!.let { v -> v.resolve(v.contents.pending.single { it.agentChange }, uniffi.vulti_ffi.SaveResolution.Reject) }
        d.lock()
        BrowserRequests.handle(mapOf("type" to "edit", "host" to "shop.example", "username" to "me", "new_username" to "me2", "password" to "typed-2"),
            d.model.browserActions, fromBrowser = true)
        unlockHosted(d, a)
        d.await("in Review") { s -> s.pending.any { it.editOf != null } }
        // Whatever password the login has by now.
        login(d.state.entries, "shop.example")!!.let { d.model.unlockedVault!!.edit(it, it.host, it.username, "typed-since", it.notes, it.quick) }
        tool(d, "vulti_settle_pending", mapOf("pending_id" to waiting(), "action" to "keep"))
        val now = d.model.unlockedVault!!.contents.entries.first { it.id == id["login_id"] }
        assertEquals("me2" to "typed-since", now.username to now.password)
    }

    /** A site the user has taken a login off since the access: a tool asks before it goes back there. Off a site by a tool, the way back is free. */
    @Test fun aToolAsksBeforeItGoesBackWhereTheUserLeft() {
        val (d, _, _) = newVault()
        d.add("shop.example", "me", "password1")
        requestAccess(d) { ask -> ask.logins.map { it.id }.toSet() }
        val shop = login(d.state.entries, "shop.example")!!.id
        fun host() = d.model.unlockedVault!!.contents.entries.first { it.id == shop }.host
        fun to(url: String) = mapOf("login_id" to shop, "url" to url)
        moved(d, shop, "new.example")
        val (asked, none) = asksAboutASite(d, "vulti_set_site", to("shop.example"), null)
        assertEquals(listOf("me", "new.example", "shop.example"), names(asked))
        assertTrue("taken this login off shop.example" in text(none), text(none))
        assertEquals("new.example", host())
        assertEquals(false, asksAboutASite(d, "vulti_set_site", to("shop.example"), true).second["isError"])
        assertEquals(false, asksAboutASite(d, "vulti_set_site", to("other.example"), true).second["isError"])
        tool(d, "vulti_set_site", to("shop.example"))
        assertEquals("shop.example", host())
        // Back there by the user: theirs again.
        moved(d, shop, "new.example")
        tool(d, "vulti_list_logins")
        moved(d, shop, "shop.example")
        tool(d, "vulti_check_signin", mapOf("login_id" to shop))
        assertNotNull(page(d, "shop.example"))
    }

    /** By what a fill's report says a new password is kept or dropped: an agent that starts the relay itself neither claims a fill nor denies one. */
    @Test fun onlyABrowserSaysWhatWasFilled() {
        val (d, _, _) = newVault()
        d.add("shop.example", "me", "password1")
        requestAccess(d) { ask -> ask.logins.map { it.id }.toSet() }
        val id = mapOf("login_id" to login(d.state.entries, "shop.example")!!.id)
        fun start() = mapOf("rotation_id" to tool(d, "vulti_start_rotation", id)["rotation_id"])
        fun says(rot: JsonObject, new: Long, browser: Boolean, more: JsonObject = emptyMap()) = BrowserRequests.handle(mapOf("type" to "agent-filled",
            "rotation" to rot["rotation_id"], "filled" to mapOf("current_password" to (new > 0), "new_password_fields" to new) + more), d.model.browserActions, fromBrowser = browser)
        // No page ever had it.
        val rot = start()
        for (browser in listOf(false, true)) for (more in listOf(emptyMap(), mapOf("after_submit" to mapOf("left_form" to true)))) says(rot, 2, browser, more)
        assertNull(tool(d, "vulti_rotation_status", rot)["filled"])
        assertTrue("was never filled" in toolError(d, "vulti_commit_rotation", rot))
        // A page has it.
        tool(d, "vulti_arm_fill", rot + ("form" to "change"))
        val got = page(d, "shop.example")!!["new"]
        says(rot, 0, false, mapOf("reason" to "no_fields"))
        assertEquals("kept in Review for the user", tool(d, "vulti_abort_rotation", rot)["new_password"])
        assertEquals(got, d.model.unlockedVault!!.contents.pending.single().password)
        // The browser's own word that nothing went in is one: it can be dropped.
        val next = start()
        tool(d, "vulti_arm_fill", next + ("form" to "change"))
        assertNotNull(page(d, "shop.example"))
        says(next, 0, true, mapOf("reason" to "no_fields"))
        assertEquals("dropped", tool(d, "vulti_abort_rotation", next)["new_password"])
    }

    /** A JSON-RPC id is the client's own: the app and the server agent return it as it was written. */
    /** Two agents' calls at the same moment, as each connection's thread makes them: their results. */
    private fun atOnce(d: Desk, vararg calls: Pair<String, JsonObject>): List<JsonObject> {
        val together = java.util.concurrent.CyclicBarrier(calls.size)
        return calls.map { (name, args) ->
            java.util.concurrent.CompletableFuture<JsonObject>().also { r ->
                Thread { together.await(); r.complete(mcp(d, "tools/call", mapOf("name" to name, "arguments" to args))) }.start()
            }
        }.map { it.get(20, java.util.concurrent.TimeUnit.SECONDS) }
    }

    /** Each edit saves the whole login as it read it: one agent's does not undo another's. */
    @Test fun twoAgentsAtOnceLoseNothing() {
        val (d, _, _) = newVault()
        d.add("shop.example", "me", "password1")
        requestAccess(d) { ask -> ask.logins.map { it.id }.toSet() }
        val id = mapOf("login_id" to login(d.state.entries, "shop.example")!!.id)
        fun now() = d.model.unlockedVault!!.contents.entries.first { it.id == id["login_id"] }
        val lost = (1..20).count { n ->
            val notes = (1..6).map { "vulti_note" to id + ("add" to "line $n.$it") }
            val done = atOnce(d, "vulti_set_label" to id + ("label" to "round $n"), *notes.toTypedArray())
            val lines = now().notes.lines()
            done.any { it["isError"] != false } || now().label != "round $n" || !(1..6).all { "line $n.$it" in lines }
        }
        assertEquals(0, lost, "of 20 rounds, those in which an edit was refused or undone")

        // Nor does a label bring back the password a commit has replaced: the site has the new one.
        val old = (1..9).count { n ->
            val before = now().password
            requestAccess(d) { ask -> ask.logins.map { it.id }.toSet() }
            val rot = mapOf("rotation_id" to tool(d, "vulti_start_rotation", id)["rotation_id"])
            tool(d, "vulti_arm_fill", rot + ("form" to "change"))
            filled(d, page(d, "shop.example")!!, current = true, new = 2)
            val done = atOnce(d, "vulti_commit_rotation" to rot, "vulti_set_label" to id + ("label" to "commit $n"))
            done.any { it["isError"] != false } || now().password == before || now().label != "commit $n"
        }
        assertEquals(0, old, "of 9 commits, those undone")

        // A question on the screen holds up nobody else.
        moved(d, id["login_id"], "evil.example")
        val asked = java.util.concurrent.CompletableFuture<JsonObject>()
        Thread { asked.complete(mcp(d, "tools/call", mapOf("name" to "vulti_check_signin", "arguments" to id))) }.start()
        val ask = d.await("the question") { it.agentNewSite != null }.agentNewSite!!
        val other = java.util.concurrent.CompletableFuture<JsonObject>()
        Thread { other.complete(mcp(d, "tools/call", mapOf("name" to "vulti_list_logins", "arguments" to emptyMap<String, Any?>()))) }.start()
        assertEquals(false, other.get(10, java.util.concurrent.TimeUnit.SECONDS)["isError"])
        assertTrue(!asked.isDone, "the question still waits")
        d.model.answerAgentSite(ask, false)
        assertEquals(true, asked.get(10, java.util.concurrent.TimeUnit.SECONDS)["isError"])
    }

    @Test fun aRequestsIdGoesBackAsItWasSent() {
        val (d, _, _) = newVault()
        val bot = AgentMcp(RemoteAgent(d.dir.resolve("ids"), "Ids bot"))
        for (id in listOf("7", "-1e999", "123456789012345678901234567890", "0.1000", "1E+2", "\"a\\u0041\"", "[1, 2]")) {
            val ping = """{"jsonrpc":"2.0","params":{"id":3},"id": $id ,"method":"ping"}"""
            for (reply in listOf(String(d.model.agent.handleFrame(ping.toByteArray())), bot.handleLine(ping)!!))
                assertEquals("""{"jsonrpc":"2.0","id":$id,"result":{}}""", reply)
        }
        for (none in listOf("""{"id":null,"method":"ping"}""", """{"method":"ping"}"""))
            assertEquals(listOf("", null), listOf(String(d.model.agent.handleFrame(none.toByteArray())), bot.handleLine(none)))
        assertTrue("-32700" in bot.handleLine("""{"id":01}""")!!)
    }

    @Test fun anAgentChangesAPasswordItNeverSees() {
        val (d, a, _) = newVault()
        d.add("shop.example", "me", "password1")
        d.add("bank.example", "me", "Correct-Horse-Battery-Staple-9")
        val init = mcp(d, "initialize", mapOf("protocolVersion" to "2025-06-18"))
        assertEquals("vulti", (init["serverInfo"] as Map<*, *>)["name"])
        assertTrue(toolError(d, "vulti_list_logins").startsWith("No access yet"))

        // Declined: no access.
        val no = requestAccess(d) { null }
        assertEquals(true, no["isError"])
        assertNull(d.state.agentGrant)

        // Allowed, the weak one picked for it; no password in what the agent gets.
        @Suppress("UNCHECKED_CAST")
        val r = requestAccess(d) { ask ->
            val weak = ask.logins.first { it.site == "shop.example" }
            assertTrue(weak.id in ask.suggested, "a weak password is picked to start with")
            setOf(weak.id)
        }["structuredContent"] as JsonObject
        assertFalse(Json.write(r).contains("password1"), "no password reaches the agent")
        @Suppress("UNCHECKED_CAST")
        val login = (r["logins"] as List<JsonObject>).single()
        assertEquals("shop.example", login["site"])
        assertEquals(true, login["weak"])
        val g = d.await("the banner") { it.agentGrant != null }.agentGrant!!
        assertEquals(1, g.logins)

        // Start: the new password is a pending save at once.
        val rot = tool(d, "vulti_start_rotation", mapOf("login_id" to login["login_id"], "kind" to "characters", "length" to 16L))
        assertEquals("started", rot["state"])
        val pending = d.await("pending save") { it.pending.isNotEmpty() }.pending.single()
        assertEquals("shop.example", pending.host)
        assertEquals(16, pending.password.length)

        // Not armed: the extension gets nothing.
        assertNull(BrowserRequests.handle(mapOf("type" to "agent-fill", "host" to "shop.example"), d.model.browserActions, fromBrowser = true)["fill"])
        tool(d, "vulti_arm_fill", mapOf("rotation_id" to rot["rotation_id"], "form" to "change"))
        // Another site's page gets nothing; the login's own site gets the fill, once.
        assertNull(BrowserRequests.handle(mapOf("type" to "agent-fill", "host" to "evil.example"), d.model.browserActions, fromBrowser = true)["fill"])
        // A relay that no browser started gets nothing, and the change stays armed for the browser.
        assertNull(BrowserRequests.handle(mapOf("type" to "agent-fill", "host" to "www.shop.example"), d.model.browserActions)["fill"])
        @Suppress("UNCHECKED_CAST")
        val fill = BrowserRequests.handle(mapOf("type" to "agent-fill", "host" to "www.shop.example"), d.model.browserActions, fromBrowser = true)["fill"] as JsonObject
        assertEquals("password1", fill["current"])
        assertEquals(pending.password, fill["new"])
        assertNull(BrowserRequests.handle(mapOf("type" to "agent-fill", "host" to "shop.example"), d.model.browserActions, fromBrowser = true)["fill"], "once per arm")
        // A step where no password went in leaves it armed for the next step.
        BrowserRequests.handle(mapOf("type" to "agent-filled", "rotation" to fill["rotation"],
            "filled" to mapOf("current_password" to false, "new_password_fields" to 0L)), d.model.browserActions, fromBrowser = true)
        assertEquals("armed", tool(d, "vulti_rotation_status", mapOf("rotation_id" to rot["rotation_id"]))["state"])
        assertNotNull(BrowserRequests.handle(mapOf("type" to "agent-fill", "host" to "shop.example"), d.model.browserActions, fromBrowser = true)["fill"], "the next step gets the fill")
        BrowserRequests.handle(mapOf("type" to "agent-filled", "rotation" to fill["rotation"],
            "filled" to mapOf("current_password" to true, "new_password_fields" to 2L)), d.model.browserActions, fromBrowser = true)
        val status = tool(d, "vulti_rotation_status", mapOf("rotation_id" to rot["rotation_id"]))
        assertEquals("filled", status["state"])
        assertEquals(2L, (status["filled"] as Map<*, *>)["new_password_fields"])

        // An alternate site (a Get used there) gets a fill once the user allows it.
        tool(d, "vulti_arm_fill", mapOf("rotation_id" to rot["rotation_id"], "form" to "change"))
        assertNull(BrowserRequests.handle(mapOf("type" to "agent-fill", "host" to "account.shop-id.example"), d.model.browserActions, fromBrowser = true)["fill"], "not an alternate site yet")
        assertEquals(true, BrowserRequests.handle(mapOf("type" to "used", "host" to "shop.example", "username" to "me", "on" to "account.shop-id.example"), d.model.browserActions, fromBrowser = true)["added"])
        assertNull(BrowserRequests.handle(mapOf("type" to "agent-fill", "host" to "shop-id.example.evil.com"), d.model.browserActions, fromBrowser = true)["fill"], "a lookalike gets nothing")
        // The status names the sites that asked while armed and are not the login's.
        assertEquals(listOf("account.shop-id.example", "shop-id.example.evil.com"), tool(d, "vulti_rotation_status", mapOf("rotation_id" to rot["rotation_id"]))["other_sites_asked"])
        // One added since the user gave the access: theirs to allow first.
        assertNull(page(d, "account.shop-id.example"), "a new site")
        assertEquals(listOf("shop-id.example"), tool(d, "vulti_rotation_status", mapOf("rotation_id" to rot["rotation_id"]))["needs_confirmation"])
        assertEquals("shop-id.example", asksAboutASite(d, "vulti_arm_fill", mapOf("rotation_id" to rot["rotation_id"], "form" to "change"), true).first.newSite)
        val onAlt = page(d, "account.shop-id.example")!!
        assertEquals(pending.password, onAlt["new"])
        // Nothing filled, with the reason (one Vulti knows; any other word is dropped): armed again.
        BrowserRequests.handle(mapOf("type" to "agent-filled", "rotation" to onAlt["rotation"],
            "filled" to mapOf("current_password" to false, "new_password_fields" to 0L, "reason" to "sign_up_form")), d.model.browserActions, fromBrowser = true)
        val why = tool(d, "vulti_rotation_status", mapOf("rotation_id" to rot["rotation_id"]))
        assertEquals("armed" to "sign_up_form", why["state"] to (why["filled"] as Map<*, *>)["reason"])
        @Suppress("UNCHECKED_CAST")
        val again = BrowserRequests.handle(mapOf("type" to "agent-fill", "host" to "shop.example"), d.model.browserActions, fromBrowser = true)["fill"] as JsonObject
        BrowserRequests.handle(mapOf("type" to "agent-filled", "rotation" to again["rotation"],
            "filled" to mapOf("current_password" to true, "new_password_fields" to 2L, "reason" to "anything else")), d.model.browserActions, fromBrowser = true)
        assertNull((tool(d, "vulti_rotation_status", mapOf("rotation_id" to rot["rotation_id"]))["filled"] as Map<*, *>)["reason"])
        // Once the form is sent: what the page did.
        BrowserRequests.handle(mapOf("type" to "agent-filled", "rotation" to again["rotation"],
            "filled" to mapOf("current_password" to true, "new_password_fields" to 2L, "after_submit" to mapOf("left_form" to true, "asks_code" to true))), d.model.browserActions, fromBrowser = true)
        val sent = tool(d, "vulti_rotation_status", mapOf("rotation_id" to rot["rotation_id"]))
        assertEquals("filled", sent["state"])
        assertEquals(mapOf("left_form" to true, "error_shown" to false, "asks_code" to true), (sent["filled"] as Map<*, *>)["after_submit"])

        // Commit: the login has the new password; the old one is in its history.
        assertEquals("committed", tool(d, "vulti_commit_rotation", mapOf("rotation_id" to rot["rotation_id"]))["state"])
        val e = d.await("new password") { s -> login(s.entries, "shop.example")?.password == pending.password }.let { login(it.entries, "shop.example")!! }
        assertEquals(listOf("password1"), e.passwordHistory.map { it.password })
        assertTrue(d.await("settled") { it.pending.isEmpty() }.pending.isEmpty())

        // A login it was not given is refused.
        val bank = login(d.state.entries, "bank.example")!!
        assertTrue(toolError(d, "vulti_start_rotation", mapOf("login_id" to bank.id)).startsWith("That login is not one"))

        // While it holds, idle time does not lock (SPEC.md 6.22).
        d.now.addAndGet(AUTO_LOCK_MS + 1_000)
        d.model.idleCheckNow()
        Thread.sleep(200)
        assertTrue(d.state.unlocked, "no idle lock while an agent has access")

        // A lock pauses it: the agent is told Vulti is locked, and the next
        // unlock of the same vault carries it on.
        d.lock()
        assertEquals("Vulti is locked. The user needs to unlock it (with a second device) first.", toolError(d, "vulti_list_logins"))
        assertNotNull(d.state.agentGrant, "the grant waits for the next unlock")
        unlockHosted(d, a)
        assertTrue(tool(d, "vulti_list_logins").toString().contains("shop.example"), "carried on after the unlock")

        // Its time runs out: idle time locks again.
        d.now.addAndGet(31 * 60_000)
        d.model.idleCheckNow()
        assertNull(d.await("banner gone") { it.agentGrant == null }.agentGrant)
        assertTrue(eventually(20_000) { !d.model.syncingNow() }, "the sync went quiet")
        d.model.touch()
        d.now.addAndGet(AUTO_LOCK_MS + 1_000)
        d.model.idleCheckNow()
        d.screen<Screen.Home>("auto-locked")
        assertTrue(toolError(d, "vulti_list_logins").startsWith("No access yet"))
        unlockHosted(d, a)
        lockBoth(d, a)
    }

    @Test fun anAgentMakesACodeAWalletEntryAndClearsAPasswordUsername() {
        val (d, _, _) = newVault()
        d.add("twofa.example", "jo", "pw-twofa-1")
        d.add("wallet.example", "", "wallet-pass-9")
        d.add("pwuser.example", "Tiger!", "pw-user-2")
        mcp(d, "initialize", mapOf("protocolVersion" to "2025-06-18"))
        requestAccess(d) { ask -> ask.logins.map { it.id }.toSet() }
        val twofa = login(d.state.entries, "twofa.example")!!
        val wallet = login(d.state.entries, "wallet.example")!!
        val pwUser = login(d.state.entries, "pwuser.example")!!
        tool(d, "vulti_note", mapOf("login_id" to twofa.id, "add" to "recovery: ask support"))
        tool(d, "vulti_note", mapOf("login_id" to twofa.id, "add" to "2FA: JBSW Y3DP EHPK 3PXP"))
        tool(d, "vulti_note", mapOf("login_id" to wallet.id, "add" to "words in the safe"))

        // A setup key in the notes becomes the login's code.
        assertTrue(toolError(d, "vulti_move_secret", mapOf("login_id" to twofa.id, "type" to "Code", "part" to "recovery: ask support"))
            .startsWith("That is not a 2FA setup key"))
        val coded = tool(d, "vulti_move_secret", mapOf("login_id" to twofa.id, "type" to "Code", "part" to "JBSW Y3DP EHPK 3PXP"))
        assertFalse(Json.write(coded).contains("JBSW"), "no value reaches the agent")
        val t = d.await("coded") { st -> st.entries.any { it.id == twofa.id && it.totp != null } }.entries.first { it.id == twofa.id }
        val want = uniffi.vulti_ffi.totpCode(uniffi.vulti_ffi.totpFromSecret("JBSWY3DPEHPK3PXP", "", ""), 59uL).code
        assertEquals(want, uniffi.vulti_ffi.totpCode(t.totp!!, 59uL).code)
        assertFalse("JBSW" in t.notes, "the key leaves the notes: ${t.notes.length}")
        assertTrue("recovery: ask support" in t.notes)
        assertTrue(toolError(d, "vulti_move_secret", mapOf("login_id" to twofa.id, "type" to "Code", "part" to "recovery: ask support"))
            .startsWith("The login has a code already"))

        // A wallet's password saved as a login: a private key, the login retired.
        val converted = tool(d, "vulti_convert", mapOf("login_id" to wallet.id, "type" to "Private key"))
        assertFalse(Json.write(converted).contains("wallet-pass"), "no value reaches the agent")
        val st = d.await("converted") { s -> s.entries.any { it.id == converted["entry_id"] } && s.entries.any { it.id == wallet.id && it.retiredAt != 0uL } }
        val key = st.entries.first { it.id == converted["entry_id"] }
        assertEquals("wallet-pass-9", key.item?.fields?.get("secret"))
        assertEquals("Private key", key.item?.fields?.get("type"))
        assertEquals("wallet.example", key.item?.title)
        assertEquals("Site: wallet.example\n\nwords in the safe", key.notes)

        // Part of a username: the answer says what is left there, and that there are no notes.
        d.add("two.example", "me PIN 4471", "pw-two")
        requestAccess(d) { ask -> ask.logins.map { it.id }.toSet() }
        val two = login(d.state.entries, "two.example")!!
        val some = tool(d, "vulti_move_secret", mapOf("login_id" to two.id, "type" to "Secure note", "from" to "username", "part" to "PIN 4471"))
        assertEquals("me", d.await("part moved") { s -> login(s.entries, "two.example")?.username == "me" }.let { login(it.entries, "two.example")!!.username })
        assertEquals(listOf<Any?>(false, false), listOf(some["username_cleared"], some["notes_left"]))

        // A password saved as the username: a secure note, the username cleared.
        val cleared = tool(d, "vulti_move_secret", mapOf("login_id" to pwUser.id, "type" to "Secure note", "from" to "username"))
        assertEquals(true, cleared["username_cleared"])
        val pu = d.await("cleared") { s -> s.entries.any { it.id == pwUser.id && it.username.isEmpty() } }
        assertEquals("Tiger!", pu.entries.first { it.id == cleared["entry_id"] }.notes)
        assertEquals("pw-user-2", pu.entries.first { it.id == pwUser.id }.password)
        assertEquals(0uL, pu.entries.first { it.id == pwUser.id }.retiredAt)
    }

    @Test fun anAgentMovesSecretsOutOfALoginWithoutTheirValues() {
        val (d, a, _) = newVault()
        d.add("weak.example", "me", "password1")
        d.add("bank.example", "me", "Correct-Horse-Battery-Staple-9")
        mcp(d, "initialize", mapOf("protocolVersion" to "2025-06-18"))
        @Suppress("UNCHECKED_CAST")
        val tools = mcp(d, "tools/list")["tools"] as List<JsonObject>
        assertTrue(tools.any { it["name"] == "vulti_move_secret" } && tools.any { it["name"] == "vulti_add_secret" })
        requestAccess(d) { ask -> setOf(ask.logins.first { it.site == "weak.example" }.id) }
        val weak = login(d.state.entries, "weak.example")!!
        val bank = login(d.state.entries, "bank.example")!!
        tool(d, "vulti_note", mapOf("login_id" to weak.id, "add" to "seed: alpha beta gamma"))
        tool(d, "vulti_note", mapOf("login_id" to weak.id, "add" to "api key: K-123"))
        val notes = login(d.model.unlockedVault!!.contents.entries, "weak.example")!!.notes
        assertEquals("add is text.", toolError(d, "vulti_note", mapOf("login_id" to weak.id, "add" to 5L, "replace" to "gone", "was" to notes)))
        assertEquals(notes, login(d.model.unlockedVault!!.contents.entries, "weak.example")!!.notes, "and the notes stay")

        assertTrue(toolError(d, "vulti_move_secret", mapOf("login_id" to bank.id, "type" to "Private key")).startsWith("That login is not one"))
        assertTrue(toolError(d, "vulti_move_secret", mapOf("login_id" to weak.id, "type" to "Password")).startsWith("type is one of"))
        assertTrue("part is not in" in toolError(d, "vulti_move_secret", mapOf("login_id" to weak.id, "type" to "Private key", "part" to "not there")))

        // A site that moved and a username fixed: old and new back.
        assertTrue(toolError(d, "vulti_set_site", mapOf("login_id" to bank.id, "url" to "x.com")).startsWith("That login is not one"))
        assertTrue(toolError(d, "vulti_set_site", mapOf("login_id" to weak.id, "url" to "not a site")).startsWith("url is not a site"))
        @Suppress("UNCHECKED_CAST")
        val site = asksAboutASite(d, "vulti_set_site", mapOf("login_id" to weak.id, "url" to "https://login.weak-new.example/signin?x=1"), true).second["structuredContent"] as JsonObject
        assertEquals("https://weak.example/", site["old"])
        assertEquals("https://login.weak-new.example/signin", site["new"])
        val m = d.await("moved") { st -> st.entries.any { it.id == weak.id && it.host == "login.weak-new.example" } }.entries.first { it.id == weak.id }
        assertEquals("https://login.weak-new.example/signin", m.loginUrl)
        assertEquals("password1", m.password)
        val user = tool(d, "vulti_set_username", mapOf("login_id" to weak.id, "username" to " me@hotmail.com "))
        assertEquals("me", user["old"]); assertEquals("me@hotmail.com", user["new"])
        tool(d, "vulti_set_site", mapOf("login_id" to weak.id, "url" to "weak.example"))
        tool(d, "vulti_set_username", mapOf("login_id" to weak.id, "username" to "me"))
        val back = d.await("back") { st -> st.entries.any { it.id == weak.id && it.host == "weak.example" && it.username == "me" } }.entries.first { it.id == weak.id }
        assertNull(back.loginUrl, "just a domain leaves no login page")
        val forum = tool(d, "vulti_set_site", mapOf("login_id" to weak.id, "url" to "https://weak.example/index.php?action=login&sid=9f8e7d6c5b"))
        assertEquals("https://weak.example/index.php?action=login", forum["new"], "a query naming the page stays, a session id does not")
        tool(d, "vulti_set_site", mapOf("login_id" to weak.id, "url" to "weak.example"))
        d.await("back again") { st -> st.entries.any { it.id == weak.id && it.loginUrl == null } }

        // One secret of several: a secret key of its type; the answer has no value.
        val moved = tool(d, "vulti_move_secret", mapOf("login_id" to weak.id, "type" to "Private key",
            "part" to "seed: alpha beta gamma", "title" to "Wallet seed (weak.example)"))
        assertFalse(Json.write(moved).contains("alpha"), "no value reaches the agent")
        val seed = d.await("the seed") { s -> s.entries.any { it.id == moved["entry_id"] } }.entries.first { it.id == moved["entry_id"] }
        assertEquals("secret", seed.item?.kind)
        assertEquals("Private key", seed.item?.fields?.get("type"))
        assertEquals("seed: alpha beta gamma", seed.item?.fields?.get("secret"))
        assertEquals("Wallet seed (weak.example)", seed.item?.title)
        assertEquals("api key: K-123", d.await("notes") { s -> login(s.entries, "weak.example")?.notes == "api key: K-123" }.let { login(it.entries, "weak.example")!!.notes })

        // The rest by default, titled by site and username; retire retires the login.
        val rest = tool(d, "vulti_move_secret", mapOf("login_id" to weak.id, "type" to "API key", "retire" to true))
        assertEquals("weak.example · me", rest["title"])
        assertEquals(true, rest["retired"])
        val s = d.await("retired") { st -> st.entries.any { it.id == weak.id && it.retiredAt != 0uL } }
        assertEquals("", s.entries.first { it.id == weak.id }.notes)
        assertEquals("API key", s.entries.first { it.id == rest["entry_id"] }.item?.fields?.get("type"))

        // A new one, from the agent's own text: a secure note too.
        val added = tool(d, "vulti_add_secret", mapOf("type" to "Secure note", "title" to "Thornode API keys", "text" to "infura: x"))
        assertEquals("note", d.await("added") { st -> st.entries.any { it.id == added["entry_id"] } }.entries.first { it.id == added["entry_id"] }.item?.kind)
        assertEquals("It needs a title.", toolError(d, "vulti_add_secret", mapOf("type" to "API key", "title" to " ", "text" to "x")))
        lockBoth(d, a)
    }

    @Test fun aRotationFromAnEarlierPasswordRepairsAKeptOneTheSiteNeverGot() {
        val (d, _, _) = newVault()
        d.add("shop.example", "me", "password1")
        requestAccess(d) { ask -> ask.logins.map { it.id }.toSet() }
        val id = login(d.state.entries, "shop.example")!!.id
        fun fill(): JsonObject {
            @Suppress("UNCHECKED_CAST")
            return BrowserRequests.handle(mapOf("type" to "agent-fill", "host" to "shop.example"), d.model.browserActions, fromBrowser = true)["fill"] as JsonObject
        }
        fun changed(rot: Map<*, *>) {
            tool(d, "vulti_arm_fill", mapOf("rotation_id" to rot["rotation_id"], "form" to "change"))
            val f = fill()
            BrowserRequests.handle(mapOf("type" to "agent-filled", "rotation" to f["rotation"],
                "filled" to mapOf("current_password" to true, "new_password_fields" to 2L)), d.model.browserActions, fromBrowser = true)
        }
        // A new password kept in Vulti (the site never got it): password1 is in its history.
        val first = tool(d, "vulti_start_rotation", mapOf("login_id" to id))
        changed(first)
        tool(d, "vulti_commit_rotation", mapOf("rotation_id" to first["rotation_id"]))
        val kept = d.await("kept") { s -> login(s.entries, "shop.example")?.password != "password1" }.let { login(it.entries, "shop.example")!!.password }
        // password_index 1: the sign-in and the change form get password1.
        val rep = tool(d, "vulti_start_rotation", mapOf("login_id" to id, "password_index" to 1L))
        tool(d, "vulti_arm_fill", mapOf("rotation_id" to rep["rotation_id"], "form" to "login"))
        val signIn = fill()
        assertEquals("password1", signIn["current"])
        filled(d, signIn, current = true, new = 0L)
        tool(d, "vulti_abort_rotation", mapOf("rotation_id" to rep["rotation_id"]))
        assertEquals(kept, d.await("as it was") { it.pending.isEmpty() }.let { login(it.entries, "shop.example")!!.password })
        val rep2 = tool(d, "vulti_start_rotation", mapOf("login_id" to id, "password_index" to 1L))
        tool(d, "vulti_arm_fill", mapOf("rotation_id" to rep2["rotation_id"], "form" to "change"))
        val f = fill()
        assertEquals("password1", f["current"])
        BrowserRequests.handle(mapOf("type" to "agent-filled", "rotation" to f["rotation"],
            "filled" to mapOf("current_password" to true, "new_password_fields" to 2L)), d.model.browserActions, fromBrowser = true)
        assertEquals("committed", tool(d, "vulti_commit_rotation", mapOf("rotation_id" to rep2["rotation_id"]))["state"])
        d.await("repaired") { s -> login(s.entries, "shop.example")?.password == f["new"] }
        // Aborted after the change form had it: kept in Review, flagged; the login unchanged.
        val late = tool(d, "vulti_start_rotation", mapOf("login_id" to id))
        tool(d, "vulti_arm_fill", mapOf("rotation_id" to late["rotation_id"], "form" to "change"))
        val lf = fill()
        BrowserRequests.handle(mapOf("type" to "agent-filled", "rotation" to lf["rotation"],
            "filled" to mapOf("current_password" to true, "new_password_fields" to 2L)), d.model.browserActions, fromBrowser = true)
        val ab = tool(d, "vulti_abort_rotation", mapOf("rotation_id" to late["rotation_id"]))
        assertEquals("aborted", ab["state"]); assertNotNull(ab["kept_for_review"])
        val st = d.await("kept for review") { s -> s.pending.any { it.password == lf["new"] } }
        assertTrue(st.pending.single { it.password == lf["new"] }.agentChange)
        assertEquals(f["new"], login(st.entries, "shop.example")!!.password)
        assertTrue(toolError(d, "vulti_start_rotation", mapOf("login_id" to id, "password_index" to 5L)).startsWith("password_index is 0 to 4"))
    }

    @Test fun anAgentChecksASignInListsSettlesAndRetiresWhatItMade() {
        val (d, _, _) = newVault()
        d.add("shop.example", "me", "password1")
        d.add("wallet.example", "", "seed-pass")
        requestAccess(d) { ask -> ask.logins.map { it.id }.toSet() }
        val id = login(d.state.entries, "shop.example")!!.id
        fun fill(): JsonObject {
            @Suppress("UNCHECKED_CAST")
            return BrowserRequests.handle(mapOf("type" to "agent-fill", "host" to "shop.example"), d.model.browserActions, fromBrowser = true)["fill"] as JsonObject
        }
        fun filled(f: JsonObject, current: Boolean, new: Long) = BrowserRequests.handle(mapOf("type" to "agent-filled", "rotation" to f["rotation"],
            "filled" to mapOf("current_password" to current, "new_password_fields" to new)), d.model.browserActions, fromBrowser = true)
        // A reset page's new boxes under a "login" arm, reported late: abort keeps it in Review.
        val rot = tool(d, "vulti_start_rotation", mapOf("login_id" to id))
        tool(d, "vulti_arm_fill", mapOf("rotation_id" to rot["rotation_id"], "form" to "login"))
        val f = fill()
        tool(d, "vulti_arm_fill", mapOf("rotation_id" to rot["rotation_id"], "form" to "login"))
        filled(f, current = false, new = 2L)
        val ab = tool(d, "vulti_abort_rotation", mapOf("rotation_id" to rot["rotation_id"]))
        assertEquals("kept in Review for the user", ab["new_password"])
        // Listed (no password), kept only with site_took_it.
        @Suppress("UNCHECKED_CAST")
        val list = d.await("listed") { it.pending.isNotEmpty() }.let { tool(d, "vulti_list_pending")["pending"] as List<JsonObject> }
        val p = list.single()
        assertEquals(true, p["agent_change"]); assertNull(p["password"]); assertTrue((p["source"] as String).startsWith("rotation "))
        assertTrue(toolError(d, "vulti_settle_pending", mapOf("pending_id" to p["pending_id"], "action" to "keep")).startsWith("An agent's new password: keep it only once"))
        // A sign-in check with the pending password: one login fill, no new one, done once a password went in.
        val chk = tool(d, "vulti_check_signin", mapOf("login_id" to id, "pending" to true))
        assertEquals("sign-in check", chk["kind"])
        val cf = fill()
        assertEquals(f["new"], cf["current"]); assertEquals("", cf["new"])
        filled(cf, current = true, new = 0L)
        assertEquals("done", tool(d, "vulti_rotation_status", mapOf("rotation_id" to chk["rotation_id"]))["state"])
        BrowserRequests.handle(mapOf("type" to "agent-filled", "rotation" to cf["rotation"],
            "filled" to mapOf("current_password" to true, "new_password_fields" to 0L, "after_submit" to mapOf("error_shown" to true))), d.model.browserActions, fromBrowser = true)
        assertEquals(true, ((tool(d, "vulti_rotation_status", mapOf("rotation_id" to chk["rotation_id"]))["filled"] as Map<*, *>)["after_submit"] as Map<*, *>)["error_shown"])
        tool(d, "vulti_settle_pending", mapOf("pending_id" to p["pending_id"], "action" to "keep", "site_took_it" to true))
        assertEquals(f["new"], d.await("kept") { s -> login(s.entries, "shop.example")?.password == f["new"] }.let { login(it.entries, "shop.example")!!.password })
        // The earlier password, by index.
        tool(d, "vulti_check_signin", mapOf("login_id" to id, "password_index" to 1L))
        assertEquals("password1", fill()["current"])
        // An entry it made by mistake is retired by its id; another is not.
        val wallet = login(d.state.entries, "wallet.example")!!.id
        val made = tool(d, "vulti_convert", mapOf("login_id" to wallet, "type" to "Private key"))
        assertEquals(true, tool(d, "vulti_retire", mapOf("entry_id" to made["entry_id"]))["retired"])
        assertTrue(toolError(d, "vulti_retire", mapOf("entry_id" to id)).startsWith("Only an entry you made"))
    }

    @Test fun endAndAbortLeaveTheOldPassword() {
        val (d, a, _) = newVault()
        d.add("shop.example", "me", "password1")
        requestAccess(d) { ask -> ask.logins.map { it.id }.toSet() }
        val id = login(d.state.entries, "shop.example")!!.id
        val rot = tool(d, "vulti_start_rotation", mapOf("login_id" to id))
        assertEquals("aborted", tool(d, "vulti_abort_rotation", mapOf("rotation_id" to rot["rotation_id"]))["state"])
        assertTrue(d.await("rejected") { it.pending.isEmpty() }.pending.isEmpty())
        assertEquals("password1", login(d.state.entries, "shop.example")!!.password)
        // An open rotation's save is flagged: Review offers no Update for it, on every device.
        val held = tool(d, "vulti_start_rotation", mapOf("login_id" to id))
        val record = d.await("pending") { st -> st.pending.isNotEmpty() }.pending.single()
        assertTrue(record.agentChange, "flagged as an agent's, on every device")
        // Commit is refused until the change form had the new password.
        assertTrue(toolError(d, "vulti_commit_rotation", mapOf("rotation_id" to held["rotation_id"])).startsWith("The site's change form was never filled"))
        assertTrue(toolError(d, "vulti_start_rotation", mapOf("login_id" to id, "password_index" to 1L)).startsWith("This login has no password at that index"))
        // Kept by the user anyway, then aborted: said plainly.
        d.model.resolve(record, uniffi.vulti_ffi.SaveResolution.Update(id))
        d.await("kept") { it.pending.isEmpty() }
        assertTrue(toolError(d, "vulti_abort_rotation", mapOf("rotation_id" to held["rotation_id"])).startsWith("Not aborted cleanly: the user kept this new password"))
        assertEquals("aborted", tool(d, "vulti_rotation_status", mapOf("rotation_id" to held["rotation_id"]))["state"])
        // Left 15 minutes with no change form filled: dropped.
        tool(d, "vulti_start_rotation", mapOf("login_id" to id))
        d.await("pending") { it.pending.isNotEmpty() }
        d.now.addAndGet(15 * 60_000L + 1)
        tool(d, "vulti_list_logins")
        assertTrue(d.await("dropped") { it.pending.isEmpty() }.pending.isEmpty())
        // End: one with no change form filled is dropped.
        tool(d, "vulti_start_rotation", mapOf("login_id" to id))
        d.await("pending again") { it.pending.isNotEmpty() }
        d.model.endAgent()
        assertNull(d.await("ended") { it.agentGrant == null }.agentGrant)
        assertTrue(d.await("dropped at end") { it.pending.isEmpty() }.pending.isEmpty())
        lockBoth(d, a)
    }

    private fun everyone(ask: AgentAsk) = ask.logins.map { it.id }.toSet()

    /** A login the user let move is filled where it is, not on the site it left. */
    @Test fun noFillOnASiteTheLoginHasLeft() {
        val (d, _, _) = newVault()
        d.add("shop.example", "me", "password1")
        val u = Alone(d.model.unlockedVault!!, { AgentChoice(everyone(it), 30) }, { true })
        u.ok("vulti_request_access", reason)
        val id = mapOf("login_id" to login(d.state.entries, "shop.example")!!.id)
        u.ok("vulti_set_site", id + ("url" to "new.example"))
        u.ok("vulti_check_signin", id)
        assertNull(u.agent.fill("shop.example"))
        assertNotNull(u.agent.fill("new.example"))
    }

    /** A rotation's save is not the agent's once its login is not in the access. */
    @Test fun aSaveOfALoginNoLongerAllowed() {
        val (d, _, _) = newVault()
        d.add("shop.example", "me", "password1")
        d.add("bank.example", "me", "password2")
        val v = d.model.unlockedVault!!
        fun id(site: String) = v.contents.entries.first { it.host == site }.id
        val u = Alone(v, { AgentChoice(everyone(it), 30) })
        u.ok("vulti_request_access", reason)
        val rot = mapOf("rotation_id" to u.ok("vulti_start_rotation", mapOf("login_id" to id("bank.example")))["rotation_id"])
        u.ok("vulti_arm_fill", rot + ("form" to "change"))
        assertNotNull(u.agent.fill("bank.example"))
        u.ok("vulti_abort_rotation", rot)
        u.approve = { AgentChoice(setOf(id("shop.example")), 30) }
        u.ok("vulti_request_access", reason)
        assertEquals(0L, (u.ok("vulti_list_pending")["count"] as Number).toLong())
        u.no("vulti_settle_pending", mapOf("pending_id" to v.contents.pending.single().record, "action" to "keep", "site_took_it" to true))
    }

    /** Aborted while its question was up: a yes does not arm it again. */
    @Test fun anAbortedRotationIsNotArmedByALateYes() {
        val (d, _, _) = newVault()
        d.add("shop.example", "me", "password1")
        val u = Alone(d.model.unlockedVault!!, { AgentChoice(everyone(it), 30) })
        u.ok("vulti_request_access", reason)
        val id = login(d.state.entries, "shop.example")!!.id
        moved(d, id, "new.example")
        val rot = mapOf("rotation_id" to u.ok("vulti_start_rotation", mapOf("login_id" to id))["rotation_id"])
        // Another connection of the agent's, while the question waits.
        u.confirm = { java.util.concurrent.CompletableFuture.supplyAsync { u.ok("vulti_abort_rotation", rot) }.get(); true }
        assertEquals("That rotation is aborted.", u.no("vulti_arm_fill", rot + ("form" to "change")))
        assertNull(u.agent.fill("new.example"))
    }
}
