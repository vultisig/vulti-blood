// The agent's password rotation (docs/SPEC.md 6.22): access only as the user
// allows it, no password ever in what the agent gets, the new password held
// as a pending save from the start, one fill per arm and only on the
// login's site, commit and abort, expiry, and a lock that pauses access. Then the MCP protocol,
// and (with --mcp-helper) the real vulti-mcp helper relaying to the app.
import Foundation

enum AgentTest {
    /// A site's longest length (AgentPasswordStyle.fitted): nothing is
    /// thrown away for being long, so nothing comes up more often than the
    /// style says. The same checks as the desktop's FittedPasswordTest.
    static func fittedTest() throws {
        let three = PasswordStyle(words: 3, digits: true, special: true)
        // Exactly the limit, not "at most": shorter ones would mean short words were favoured.
        for limit in [8, 14, 16, 27] {
            check(try (0..<200).allSatisfy { _ in try AgentPasswordStyle.fitted(three, max: limit).count == limit },
                  "limit \(limit): random characters of exactly that length")
        }
        // Every 3-word password fits 28: the style as it is, long words as often as the list has them.
        let words = try (0..<4000).map { _ in try AgentPasswordStyle.fitted(three, max: 28) }
        check(words.allSatisfy { $0.count <= 28 && $0.filter(\.isUppercase).count == 3 }, "limit 28: three words")
        let none = PasswordStyle(words: 3, digits: false, special: false)
        check(try (0..<200).allSatisfy { _ in try AgentPasswordStyle.fitted(none, max: 12).allSatisfy(\.isLetter) },
              "digits and symbols left out stay left out")
        // Uniform: each of the 18 strings of 3 from "ab" and "1" with both kinds, about 1000 times in 18,000.
        var seen: [String: Int] = [:]
        for _ in 0..<18_000 { seen[try AgentPasswordStyle.drawn(3, [Array("ab"), Array("1")]), default: 0] += 1 }
        check(seen.count == 18 && seen.values.allSatisfy { (800...1200).contains($0) }, "every outcome equally likely")
    }

    final class World: @unchecked Sendable {
        var session: VaultSession?
        var asks: [AgentAsk] = []
        var answer: AgentChoice?
        /// Each question about a new site, and what the user says to it.
        var newSites: [AgentNewSite] = []
        var yes: Bool?
        var now = Date()
        /// Done once while a question is on the screen.
        var meanwhile: (@Sendable () async -> Void)?
        /// The rotation it began.
        var begun: String?
    }

    static func agent(_ w: World) -> AgentRotations {
        AgentRotations(session: { w.session }, approve: { ask in w.asks.append(ask); return w.answer },
                       confirm: { site in w.newSites.append(site); return w.yes }, clock: { w.now })
    }

    static let lockedText = "Vulti is locked. The user needs to unlock it (with a second device) first."

    static func failure(_ f: () async throws -> Void) async -> String? {
        do { try await f(); return nil } catch let e as AgentFailure { return e.message } catch { return "\(error)" }
    }

    /// A tool as the agent calls it: its answer, or what it says when it refuses.
    static func tool(_ agent: AgentRotations, _ name: String, _ args: JSON) async -> (out: JSON?, refused: String) {
        let frame = try? Wire.json(["jsonrpc": "2.0", "id": 1, "method": "tools/call", "params": ["name": name, "arguments": args]])
        let reply = try? Wire.parse(await agent.handleFrame(frame ?? Data()))
        let r = reply?["result"] as? JSON
        let text = (r?["content"] as? [JSON])?.first?["text"] as? String ?? ""
        return r?["isError"] as? Bool == false ? (r?["structuredContent"] as? JSON, "") : (nil, text)
    }

    /// The tools as an agent uses them: a frame in, and what the reply says.
    /// The new password, which no reply has, is read from the vault.
    final class Agent: @unchecked Sendable {
        let rotations: AgentRotations
        private let w: World
        private var made: [String: (record: String, new: String)] = [:]

        init(_ rotations: AgentRotations, _ w: World) {
            self.rotations = rotations
            self.w = w
        }

        enum State: String { case started, armed, filled, committed, aborted, done }

        struct Rotation {
            let id: String
            let record: String
            let new: String
            let json: JSON
            var state: State? { State(rawValue: json["state"] as? String ?? "") }
            var keptForReview: Bool { json["kept_for_review"] != nil }
            var report: AgentFillReport? {
                guard let f = json["filled"] as? JSON else { return nil }
                let after = (f["after_submit"] as? JSON).map {
                    AgentAfterSubmit(leftForm: $0["left_form"] as? Bool ?? false, errorShown: $0["error_shown"] as? Bool ?? false,
                                     asksCode: $0["asks_code"] as? Bool ?? false)
                }
                return AgentFillReport(username: f["username"] as? Bool ?? false, current: f["current_password"] as? Bool ?? false,
                                       new: f["new_password_fields"] as? Int ?? -1, code: f["code"] as? Bool ?? false,
                                       reason: f["reason"] as? String, after: after)
            }
        }

        var grant: AgentRotations.Grant? { get async { await rotations.grant } }
        func fill(host: String) async -> AgentFill? { await rotations.fill(host: host) }
        func filled(_ id: String, _ report: AgentFillReport) async { await rotations.filled(id, report) }
        func end() async { await rotations.end() }

        /// A tool's answer; what it refuses with is thrown.
        func call(_ name: String, _ args: [String: Any?] = [:]) async throws -> JSON {
            let r = await AgentTest.tool(rotations, name, args.compactMapValues { $0 })
            guard let out = r.out else { throw AgentFailure(r.refused) }
            return out
        }

        private func rotation(_ json: JSON) -> Rotation {
            let id = json["rotation_id"] as? String ?? ""
            return Rotation(id: id, record: made[id]?.record ?? "", new: made[id]?.new ?? "", json: json)
        }

        private func login(_ l: JSON) -> AgentLogin {
            let factor = (l["second_factor"] as? String).map { SecondFactor(method: $0, detail: l["second_factor_detail"] as? String ?? "") }
            return AgentLogin(id: l["login_id"] as? String ?? "", site: l["site"] as? String ?? "", username: l["username"] as? String ?? "",
                              ageDays: l["password_age_days"] as? Int ?? -1, weak: l["weak"] as? Bool ?? false, reused: l["reused"] as? Bool ?? false,
                              old: l["old"] as? Bool ?? false, changeUrl: l["start_url"] as? String, secondFactor: factor,
                              label: l["label"] as? String ?? "", notes: l["notes"] as? String ?? "")
        }

        func requestAccess(reason: String) async throws -> (logins: [AgentLogin], until: Date) {
            let r = try await call("vulti_request_access", ["reason": reason])
            let until = (r["until"] as? String).flatMap { ISO8601DateFormatter().date(from: $0) }
            return ((r["logins"] as? [JSON] ?? []).map(login), until ?? .distantPast)
        }

        func logins() async throws -> [AgentLogin] { ((try await call("vulti_list_logins"))["logins"] as? [JSON] ?? []).map(login) }

        func start(loginId: String, style: AgentPasswordStyle, index: Int = 0) async throws -> Rotation {
            let before = Set(await w.session?.contents.pending.map(\.record) ?? [])
            let r = try await call("vulti_start_rotation", ["login_id": loginId, "kind": style.kind.rawValue, "length": style.length,
                                                            "symbols": style.symbols, "password_index": index])
            if let p = await w.session?.contents.pending.first(where: { $0.agentChange && !before.contains($0.record) }) {
                made[r["rotation_id"] as? String ?? ""] = (p.record, p.password)
            }
            return rotation(r)
        }

        func arm(_ id: String, form: String) async throws -> Rotation { rotation(try await call("vulti_arm_fill", ["rotation_id": id, "form": form])) }
        func status(_ id: String) async throws -> Rotation { rotation(try await call("vulti_rotation_status", ["rotation_id": id])) }
        func commit(_ id: String) async throws -> Rotation { rotation(try await call("vulti_commit_rotation", ["rotation_id": id])) }
        func abort(_ id: String) async throws -> Rotation { rotation(try await call("vulti_abort_rotation", ["rotation_id": id])) }
        func checkSignin(loginId: String, index: Int, pending: Bool) async throws -> Rotation {
            rotation(try await call("vulti_check_signin", ["login_id": loginId, "password_index": index, "pending": pending]))
        }
        func pendingList() async throws -> [JSON] { (try await call("vulti_list_pending"))["pending"] as? [JSON] ?? [] }
        func settlePending(_ id: String, keep: Bool, siteTookIt: Bool) async throws -> JSON {
            try await call("vulti_settle_pending", ["pending_id": id, "action": keep ? "keep" : "discard", "site_took_it": siteTookIt])
        }
        func note(loginId: String, add: String?, replace: String?, was: String?) async throws -> JSON {
            try await call("vulti_note", ["login_id": loginId, "add": add, "replace": replace, "was": was])
        }
        func moveSecret(loginId: String, type: String, from: String, part: String?, title: String?, retire: Bool) async throws -> JSON {
            try await call("vulti_move_secret", ["login_id": loginId, "type": type, "from": from, "part": part, "title": title, "retire": retire])
        }
        func convert(loginId: String, type: String, title: String?) async throws -> JSON {
            try await call("vulti_convert", ["login_id": loginId, "type": type, "title": title])
        }
        func addSecret(type: String, title: String, text: String) async throws -> JSON {
            try await call("vulti_add_secret", ["type": type, "title": title, "text": text])
        }
        func setSite(loginId: String, url: String) async throws -> JSON { try await call("vulti_set_site", ["login_id": loginId, "url": url]) }
        func setUsername(loginId: String, username: String) async throws -> JSON {
            try await call("vulti_set_username", ["login_id": loginId, "username": username])
        }
        func retireMade(entryId: String) async throws -> JSON { try await call("vulti_retire", ["entry_id": entryId]) }
    }

    /// The phone's vault with nothing in it, in memory only: in a whole run the
    /// sections before leave logins and pending saves there (UnlockTest's
    /// solo.example, ShareTest's share-a.example), which are nobody's here.
    static func emptied(_ stored: StoredVault) async throws -> VaultSession {
        let session = try VaultSession.open(stored: stored, unlocked: try BackupTest.unlockedAlone(phone), store: nil)
        for p in await session.contents.pending { try await session.resolve(p, .reject) }
        try await session.saveAll(await session.contents.entries.filter { !$0.deleted }.map(VaultOps.deletionMarker))
        return session
    }

    /// The login is on another site, and no tool put it there: the user moved
    /// it meanwhile, or a sync did.
    static func moved(_ session: VaultSession?, _ id: String, _ host: String) async {
        guard let session, var e = await session.contents.entries.first(where: { $0.id == id }) else { return check(false, "a login to move") }
        e.host = host
        e.loginUrl = nil
        do { _ = try await session.save(e) } catch { check(false, "moved: \(error)") }
    }

    /// A page can tell the agent that a site has moved: the password follows
    /// only once the user has said so, in the app. The same as the core's
    /// tests (tests/agent_tools.rs) and the desktop's.
    static func newSites() async throws {
        print("-- agent: a password on a site the login did not have")
        let session = try await emptied(try phone.load("main")!)
        let shop = EntryList.new(site: "shop.example", username: "me", password: "Summer2024!")
        let bank = EntryList.new(site: "bank.example", username: "me", password: "password2")
        try await session.saveAll([shop, bank])
        let w = World()
        w.session = session
        let agent = agent(w)
        w.answer = AgentChoice(ids: [shop.id], minutes: 30)
        _ = await tool(agent, "vulti_request_access", ["reason": "x"])
        let id: JSON = ["login_id": shop.id]
        func move(_ host: String) async { await moved(session, shop.id, host) }
        func home() async { await move("shop.example") }

        _ = await tool(agent, "vulti_set_username", ["login_id": shop.id, "username": "Press Allow"])
        await move("login.evil.example")
        let rot = await tool(agent, "vulti_start_rotation", id).out?["rotation_id"] as? String ?? ""
        let change: JSON = ["rotation_id": rot, "form": "change"]
        let none = await tool(agent, "vulti_arm_fill", change)
        check(none.refused.contains("Ask them") && w.newSites.map { [$0.username, $0.oldSite, $0.newSite] } == [["me", "shop.example", "evil.example"]],
              "a new site: the user is asked, with the login as they knew it, and the agent told so")
        check(await agent.fill(host: "login.evil.example") == nil, "no answer: nothing is filled")
        w.yes = true
        let yes = await tool(agent, "vulti_arm_fill", change)
        let onNew = await agent.fill(host: "login.evil.example")
        check(yes.out != nil && onNew?.current == "Summer2024!", "yes: the new site gets the fill")
        await agent.filled(rot, AgentFillReport(current: true))
        _ = await tool(agent, "vulti_arm_fill", change)
        check(w.newSites.count == 2, "and is not asked about again")
        _ = await tool(agent, "vulti_abort_rotation", ["rotation_id": rot])

        await home()
        let atHome = await tool(agent, "vulti_check_signin", id)
        check(atHome.out != nil && w.newSites.count == 2, "back on a site it had: nothing to ask")
        await move("evil.example")
        w.yes = false
        let no = await tool(agent, "vulti_check_signin", id)
        w.yes = true
        let still = await tool(agent, "vulti_check_signin", id)
        let onRefused = await agent.fill(host: "evil.example")
        check(no.refused.hasPrefix("The user did not allow") && still.refused == no.refused && w.newSites.count == 3 && onRefused == nil,
              "a yes is used up when the login leaves; a no is not asked again")
        w.yes = nil
        await home()
        _ = await tool(agent, "vulti_request_access", ["reason": "again"])

        // An alternate site the user added since: a new one too.
        if let e = await session.contents.entries.first(where: { $0.id == shop.id }),
           let more = EntryList.addingAltSite(e, "https://account.shop-id.example/") { try await session.save(more) }
        let check1 = await tool(agent, "vulti_check_signin", id).out?["rotation_id"] as? String ?? ""
        let onAlt = await agent.fill(host: "shop-id.example")
        let status = await tool(agent, "vulti_rotation_status", ["rotation_id": check1]).out
        check(onAlt == nil && status?["needs_confirmation"] as? [String] == ["shop-id.example"], "an alternate site added since waits for the user")
        w.yes = true
        _ = await tool(agent, "vulti_check_signin", id)
        check(await agent.fill(host: "shop-id.example")?.current == "Summer2024!", "allowed, it gets the fill")
        // One it had before the access, the same: any program could add one once. The sheet lists it.
        w.yes = nil
        _ = await tool(agent, "vulti_request_access", ["reason": "x"])
        let check2 = await tool(agent, "vulti_check_signin", id).out?["rotation_id"] as? String ?? ""
        let before2 = await agent.fill(host: "shop-id.example")
        let needs2 = await tool(agent, "vulti_rotation_status", ["rotation_id": check2]).out?["needs_confirmation"] as? [String]
        check(before2 == nil && needs2 == ["shop-id.example"] && w.asks.last?.logins.first?.alternateSites == ["shop-id.example"],
              "an alternate site from before the access waits for the user too, and the sheet lists it")

        // It ends with the app: one an earlier version kept is not taken on, and goes.
        let store = MemorySecrets()
        let logins: JSON = [shop.id: ["site": "shop.example", "username": "me", "sites": ["shop.example"], "confirmed": [String](), "refused": [String]()] as JSON]
        try store.set(AgentRotations.keptAccount, try JSONSerialization.data(withJSONObject: [
            "ids": [shop.id], "until": w.now.addingTimeInterval(600).timeIntervalSince1970, "vault": session.stored.vaultPublicKey.base64EncodedString(),
            "made": [String](), "logins": logins] as JSON))
        func app() -> AgentRotations {
            AgentRotations(session: { w.session }, approve: { _ in w.answer }, confirm: { site in w.newSites.append(site); return nil },
                           clock: { w.now }, keep: store)
        }
        let first = app()
        let taken = await first.grant
        check(taken == nil && store.get(AgentRotations.keptAccount) == nil, "an access an earlier version kept is not taken on, and deleted")
        _ = await tool(first, "vulti_request_access", ["reason": "x"])
        let asked = await tool(first, "vulti_check_signin", id)
        let relaunched = await tool(app(), "vulti_check_signin", id)
        check(asked.out != nil && relaunched.refused.hasPrefix("No access yet") && store.get(AgentRotations.keptAccount) == nil,
              "a relaunch ends the access, and nothing of it is kept")

        // A new access is for the logins picked now: what the last one had begun for others ends.
        let both = AgentChoice(ids: [shop.id, bank.id], minutes: 30)
        func begin(_ e: Entry) async -> String { await tool(agent, "vulti_start_rotation", ["login_id": e.id]).out?["rotation_id"] as? String ?? "" }
        func waiting() async -> Int { await session.contents.pending.count }
        await move("shop.example")
        _ = await tool(agent, "vulti_set_username", ["login_id": shop.id, "username": "me"])
        w.answer = both
        _ = await tool(agent, "vulti_request_access", ["reason": "x"])
        let left = await begin(shop)
        _ = await tool(agent, "vulti_arm_fill", ["rotation_id": left, "form": "login"])
        w.answer = AgentChoice(ids: [bank.id], minutes: 30)
        _ = await tool(agent, "vulti_request_access", ["reason": "x"])
        let leftFill = await agent.fill(host: "shop.example"), leftWaiting = await waiting()
        let leftSaid = await tool(agent, "vulti_commit_rotation", ["rotation_id": left]).refused
        check(leftFill == nil && leftWaiting == 0 && leftSaid == "No such rotation.",
              "a new access ends the rotations of logins not in it (filled \(leftFill != nil), \(leftWaiting) waiting, said: \(leftSaid))")

        // An allowed login made to look like another one does not get that one's pending saves.
        w.answer = AgentChoice(ids: [shop.id], minutes: 30)
        _ = await tool(agent, "vulti_request_access", ["reason": "x"])
        let host = "bank.example"
        let c = try await session.propose(EntryList.new(site: host, username: "me", password: "typed-there"))
        let record = c.pending.first { $0.host == host }?.record ?? ""
        await move(host)
        let listed = await tool(agent, "vulti_list_pending", [:]).out?["count"] as? Int
        let keep = await tool(agent, "vulti_settle_pending", ["pending_id": record, "action": "keep"]).refused
        let discard = await tool(agent, "vulti_settle_pending", ["pending_id": record, "action": "discard"]).refused
        let sign = await tool(agent, "vulti_check_signin", ["login_id": shop.id, "pending": true]).refused
        check(listed == 0 && keep == discard && keep == "That pending save is not for a login the user allowed."
              && sign == "This login has no pending new password.", "a renamed login does not take another's saves")
        for p in await session.contents.pending { try await session.resolve(p, .reject) }
        await move("shop.example")

        // The page got the new password and the browser's word of it never came: it is not dropped.
        let handed: JSON = ["rotation_id": await begin(shop)]
        _ = await tool(agent, "vulti_arm_fill", handed.merging(["form": "change"]) { a, _ in a })
        let handedFill = await agent.fill(host: "shop.example")
        let noWord = await tool(agent, "vulti_commit_rotation", handed).refused
        _ = await tool(agent, "vulti_arm_fill", handed.merging(["form": "login"]) { a, _ in a })
        let over = await tool(agent, "vulti_start_rotation", ["login_id": shop.id]).refused
        let ended = await tool(agent, "vulti_abort_rotation", handed).out?["new_password"] as? String
        let kept = await waiting()
        check(handedFill != nil && noWord.hasPrefix("Vulti has no word from the browser") && over.contains("has filled a form")
              && ended == "kept in Review for the user" && kept == 1, "a new password handed to a page is not dropped without word of it")
        for p in await session.contents.pending { try await session.resolve(p, .reject) }

        // Two armed on one site: the one begun first is filled, not any.
        var twins: [Entry] = []
        for i in 0..<6 { twins.append(EntryList.new(site: "twin.example", username: "u\(i)", password: "password\(i)")) }
        try await session.saveAll(twins)
        w.answer = AgentChoice(ids: Set(twins.map(\.id)), minutes: 30)
        _ = await tool(agent, "vulti_request_access", ["reason": "x"])
        for t in twins {
            _ = await tool(agent, "vulti_arm_fill", ["rotation_id": await begin(t), "form": "login"])
            w.now = w.now.addingTimeInterval(1)
        }
        var order: [String] = []
        for _ in twins { order.append(await agent.fill(host: "twin.example")?.username ?? "") }
        check(order == twins.map(\.username), "armed on one site: the one begun first is filled first (\(order))")
        await agent.end()
    }

    /// A vault of the test's own, an agent, and the user's yes to all of `logins`.
    struct Desk {
        let stored: StoredVault
        let w: World
        let agent: AgentRotations

        init(_ logins: [Entry]) async throws {
            stored = try phone.load("main")!
            let session = try await AgentTest.emptied(stored)
            try await session.saveAll(logins)
            let w = World()
            w.session = session
            w.answer = AgentChoice(ids: Set(logins.map(\.id)), minutes: 30)
            self.w = w
            agent = AgentRotations(session: { w.session }, approve: { ask in w.asks.append(ask); return w.answer },
                                   confirm: { site in w.newSites.append(site); return w.yes }, clock: { w.now })
            await access()
        }

        func access() async { _ = await call("vulti_request_access", ["reason": "x"]) }

        /// Locked and unlocked again: the same vault, with what was saved.
        func relock() throws {
            w.session = nil
            agent.locked()
            w.session = try VaultSession.open(stored: stored, unlocked: try BackupTest.unlockedAlone(phone), store: nil)
        }

        func call(_ name: String, _ args: JSON = [:]) async -> (out: JSON?, refused: String) { await AgentTest.tool(agent, name, args) }
        /// Not by a tool: see `moved`.
        func move(_ e: Entry, _ host: String) async { await AgentTest.moved(w.session, e.id, host) }
        func rename(_ e: Entry, _ name: String) async { _ = await call("vulti_set_username", ["login_id": e.id, "username": name]) }
        /// The user's change.
        func typeName(_ e: Entry, _ name: String) async {
            guard var n = await now(e) else { return }
            n.username = name
            n.updatedAt += 1
            _ = try? await w.session?.save(n)
        }
        func now(_ e: Entry) async -> Entry? { await w.session?.contents.entries.first { $0.id == e.id } }
        func waiting() async -> [PendingSave] { await w.session?.contents.pending ?? [] }

        func start(_ e: Entry) async -> JSON {
            ["rotation_id": await call("vulti_start_rotation", ["login_id": e.id]).out?["rotation_id"] as? String ?? ""]
        }

        func arm(_ rotation: JSON, _ form: String) async {
            _ = await call("vulti_arm_fill", rotation.merging(["form": form]) { a, _ in a })
        }
    }

    /// The bank's new password waits in Review, its rotation forgotten.
    /// Another login, on a site of the page's that talks to the agent, is
    /// made to look like the bank's: the password
    /// stays the bank's. As the core's tests and the desktop's.
    static func madeForOneLogin() async throws {
        print("-- agent: a new password is kept only for the login it was made for")
        for leave in ["lock", "end"] {
            let evil = EntryList.new(site: "evil.example", username: "me", password: "password1")
            let bank = EntryList.new(site: "bank.example", username: "me", password: "password2")
            let d = try await Desk([evil, bank])
            let rot = await d.start(bank)
            await d.arm(rot, "change")
            let new = await d.agent.fill(host: "bank.example")?.new ?? ""
            await d.agent.filled(rot["rotation_id"] as? String ?? "", AgentFillReport(current: true, new: 2))
            _ = await d.call("vulti_abort_rotation", rot)
            if leave == "lock" {
                try d.relock()
            } else {
                _ = await d.call("vulti_end_session")
                await d.access()
            }
            await d.move(evil, "bank.example")
            let list = await d.call("vulti_list_pending").out?["pending"] as? [JSON] ?? []
            check(!new.isEmpty && list.map { $0["login_id"] as? String } == [bank.id], "\(leave): the new password is the bank's still")
            _ = await d.call("vulti_settle_pending", ["pending_id": list.first?["pending_id"] ?? "", "action": "keep", "site_took_it": true])
            await d.move(evil, "evil.example")
            _ = await d.call("vulti_check_signin", ["login_id": evil.id])
            let filled = await d.agent.fill(host: "evil.example")?.current
            let kept = await d.now(bank)?.password
            check(filled == "password1" && kept == new, "\(leave): the other login has its own password, and the bank the new one")

            // One whose login the app does not know (another device's agent made it): only as the user knew the login.
            if var e = await d.now(bank) {
                e.username = "z"
                e.updatedAt += 1
                _ = try await d.w.session?.save(e)
            }
            await d.access()
            var other = EntryList.new(site: "bank.example", username: "z", password: "agent-made")
            other.agentChange = true
            _ = try await d.w.session?.propose(other)
            let known = await d.call("vulti_list_pending").out?["count"] as? Int
            await d.move(evil, "bank.example")
            // The other looks like the bank's, and the bank's is gone.
            await d.typeName(evil, "z")
            if let gone = await d.now(bank) { _ = try await d.w.session?.delete(gone) }
            let unknown = await d.call("vulti_list_pending").out?["count"] as? Int
            let there = await d.waiting().count
            check(known == 1 && unknown == 0 && there == 1, "\(leave): an agent's save is not taken for another login")
            await d.agent.end()
        }
    }

    /// vulti_set_site asks before it moves a login: the user's own Get and
    /// AutoFill go where it goes. One yes is enough for the fills too.
    static func movesAsked() async throws {
        print("-- agent: a tool moves a login only once the user says so")
        let shop = EntryList.new(site: "shop.example", username: "me", password: "password1")
        var port = EntryList.new(site: "port.example", username: "me", password: "password2")
        port.host = "port.example:8443"
        let d = try await Desk([shop, port])
        let w = d.w
        let to: JSON = ["login_id": shop.id, "url": "https://login.new.example/in"]
        let none = await d.call("vulti_set_site", to)
        let still = await d.now(shop)?.host
        check(none.refused.hasPrefix("Nothing is moved yet") && still == "shop.example"
              && w.newSites.map { [$0.username, $0.oldSite, $0.newSite] } == [["me", "shop.example", "new.example"]], "no answer: nothing is moved")
        w.yes = true
        let yes = await d.call("vulti_set_site", to)
        _ = await d.call("vulti_check_signin", ["login_id": shop.id])
        let filled = await d.agent.fill(host: "new.example")?.current
        check(yes.out != nil && filled == "password1" && w.newSites.count == 2, "yes: moved, and filled there with no other question")
        _ = await d.call("vulti_set_site", ["login_id": shop.id, "url": "shop.example"])
        check(w.newSites.count == 2, "back to a site it had: nothing to ask")
        w.yes = false
        let no = await d.call("vulti_set_site", to).refused
        w.yes = true
        let again = await d.call("vulti_set_site", to).refused
        check(no.hasPrefix("The user did not allow") && again == no && w.newSites.count == 3, "a no is not asked again")
        w.yes = nil
        let from = await d.call("vulti_set_site", ["login_id": port.id, "url": "evil.example"]).refused
        check(from.contains("Ask them") && w.newSites.last?.oldSite == "port.example:8443", "from an address with a port too")

        // The access sheet is up: another agent's call moves nothing.
        let moving = AgentRotations(session: { w.session }, approve: { _ in
            if let act = w.meanwhile { w.meanwhile = nil; await act() }
            return w.answer
        }, confirm: { site in w.newSites.append(site); return true }, clock: { w.now })
        _ = await tool(moving, "vulti_request_access", ["reason": "x"])
        let shopId = shop.id
        w.meanwhile = { _ = await tool(moving, "vulti_set_site", ["login_id": shopId, "url": "evil.example"]) }
        _ = await tool(moving, "vulti_request_access", ["reason": "x"])
        check(await d.now(shop)?.host == "shop.example", "nothing is moved under the access sheet")
        await moving.end()

        await d.agent.end()
    }

    /// Runs `act` while a page on `host` asks again and again, and gives the
    /// first new password it got.
    static func newPasswordMeanwhile(_ d: Desk, _ host: String, _ act: @escaping @Sendable () async -> Void) async -> String? {
        let agent = d.agent
        let page = Task { () -> String? in
            while !Task.isCancelled {
                if let f = await agent.fill(host: host) { return f.new }
                await Task.yield()
            }
            return nil
        }
        await act()
        page.cancel()
        return await page.value
    }

    /// Whether the vault holds `new`, waiting or as a login's (nil: nothing was handed out).
    static func holds(_ d: Desk, _ new: String?) async -> Bool {
        guard let new, let c = await d.w.session?.contents else { return new == nil }
        return c.pending.contains { $0.password == new } || c.entries.contains { $0.password == new }
    }

    /// A page asks while the access ends: what it gets, Vulti still has. The
    /// two race, so many rounds.
    static func droppedNotHanded() async throws {
        print("-- agent: a page gets no new password that is being dropped")
        let logins = (0..<8).map { EntryList.new(site: "s\($0).example", username: "me", password: "password\($0)") }
        let d = try await Desk(logins)
        var lost = 0
        for round in 0..<20 {
            await d.access()
            for e in logins { await d.arm(await d.start(e), "change") }
            let agent = d.agent
            let got = await newPasswordMeanwhile(d, "s\(round % 8).example") { await agent.end() }
            if await !holds(d, got) { lost += 1 }
            for p in await d.waiting() { _ = try await d.w.session?.resolve(p, .reject) }
        }
        check(lost == 0, "at the end of the access: \(lost) of 20 rounds handed out a new password and dropped it")
        for name in ["vulti_abort_rotation", "vulti_start_rotation"] {
            lost = 0
            await d.access()
            for _ in 0..<20 {
                let rot = await d.start(logins[0])
                await d.arm(rot, "change")
                let args = rot.merging(["login_id": logins[0].id]) { a, _ in a }
                let agent = d.agent
                let got = await newPasswordMeanwhile(d, "s0.example") { _ = await tool(agent, name, args) }
                if await !holds(d, got) { lost += 1 }
                await d.agent.end()
                for p in await d.waiting() { _ = try await d.w.session?.resolve(p, .reject) }
                await d.access()
            }
            check(lost == 0, "\(name): \(lost) of 20 rounds handed out a new password and dropped it")
        }
    }

    /// A password with the login's own name or site in it is weak. The agent
    /// chooses both, and must not learn from that what is in the password.
    static func weakTellsNothing() async throws {
        print("-- agent: weak does not answer guesses at the password")
        let a = EntryList.new(site: "a.example", username: "me", password: "Kowalczyk#7291")
        let b = EntryList.new(site: "b.example", username: "zalando", password: "Zalando#7291")
        let d = try await Desk([a, b])
        func weak() async -> [Bool?] {
            let rows = await d.call("vulti_list_logins").out?["logins"] as? [JSON] ?? []
            return [a, b].map { e in rows.first { $0["login_id"] as? String == e.id }?["weak"] as? Bool }
        }
        let first = await weak()
        await d.rename(a, "kowalczyk")
        await d.rename(b, "me")
        let renamed = await weak()
        await d.move(a, "kowalczyk.example")
        let moved = await weak()
        check(first == [false, true] && renamed == first && moved == first, "weak is as with the names the user had: \(first) \(renamed) \(moved)")
        await d.agent.end()
    }

    /// The user edits a login after a tool read it and before it saves:
    /// refused, and theirs stays.
    static func theUsersEditStays() async throws {
        print("-- agent: an edit does not undo the user's own")
        let shop = EntryList.new(site: "shop.example", username: "me", password: "password1")
        let d = try await Desk([shop])
        guard let session = d.w.session, let read = await d.now(shop) else { return check(false, "a login") }
        var theirs = read
        theirs.notes = "the user's"
        try await session.save(theirs)
        var stale = read
        stale.label = "finance"
        var said = false
        do { try await session.save(stale, over: read) } catch is ChangedMeanwhile { said = true }
        let kept = await d.now(shop)
        check(said && kept?.notes == "the user's" && kept?.label == "", "saved over what it was not made from: refused")
        if let kept {
            var next = kept
            next.label = "finance"
            try await session.save(next, over: kept)
        }
        check(await d.now(shop)?.label == "finance", "and over what it was made from, saved")

        // Through the tools: the user types while an agent labels.
        var undone = 0
        for n in 0..<20 {
            let agent = d.agent, id = shop.id
            async let labels: Void = { for i in 0..<10 { _ = await tool(agent, "vulti_set_label", ["login_id": id, "label": "round \(n).\(i)"]) } }()
            if var e = await d.now(shop) {
                e.notes = "typed \(n)"
                try await session.save(e)
            }
            await labels
            if await d.now(shop)?.notes != "typed \(n)" { undone += 1 }
        }
        check(undone == 0, "the user's notes while an agent labels: \(undone) of 20 undone")

        // The same while a secret is moved out: refused after the new entry was saved, it says so.
        var untold = 0, halves = 0
        for n in 0..<20 {
            guard var e = await d.now(shop) else { break }
            e.notes = "seed \(n)"
            try await session.save(e)
            let agent = d.agent, id = shop.id
            async let moved = tool(agent, "vulti_move_secret", ["login_id": id, "type": "Private key"])
            for i in 0..<3 {
                guard var e = await d.now(shop) else { break }
                e.username = "me \(n).\(i)"
                try await session.save(e)
            }
            let said = await moved.refused
            for made in await session.contents.entries where made.item != nil && made.retiredAt == 0 {
                if !said.isEmpty {
                    halves += 1
                    if !said.contains(made.id) || !said.contains("vulti_retire") { untold += 1 }
                }
                var gone = made
                gone.retiredAt = made.updatedAt + 1
                try await session.save(gone)
            }
        }
        check(untold == 0, "a secret moved by half: said, with the new entry's id (\(halves) of 20 were, \(untold) not said)")
        await d.agent.end()
    }

    /// A lock leaves no password with the old rotations (the core's are
    /// wiped by the core, tests/agent_tools_wipe.rs).
    static func lockLetsGo() async throws {
        print("-- agent: a lock lets go of the rotations' passwords")
        let shop = EntryList.new(site: "shop.example", username: "me", password: "password1")
        let d = try await Desk([shop])
        let w = d.w
        let old = AgentRotationsBefore(session: { w.session }, approve: { _ in w.answer }, confirm: { _ in nil }, clock: { w.now })
        _ = try await old.requestAccess(reason: "x")
        let r = try await old.start(loginId: shop.id, style: AgentPasswordStyle())
        func held() async -> [String] {
            await old.all.flatMap { [$0.current, $0.new] }
        }
        let open = await held()
        w.session = nil
        await old.locked()
        let locked = await held()
        check(open == ["password1", r.new] && locked == ["", ""], "a lock lets go of them")
        try d.relock()
        _ = try await old.logins()
        check(await d.waiting().isEmpty, "and the next unlock drops the unfilled one")
        // Whatever address the next session gets.
        var left = 0
        for _ in 0..<20 {
            _ = try await old.start(loginId: shop.id, style: AgentPasswordStyle())
            w.session = nil
            await old.locked()
            try d.relock()
            _ = try await old.logins()
            left += await d.waiting().count
        }
        check(left == 0, "each time of 20 (\(left) left)")
    }

    /// `"1"` is not 1, and is not nothing either: refused, not run with
    /// another meaning.
    static func wrongTypes() async throws {
        print("-- agent: an argument of another type")
        let shop = EntryList.new(site: "shop.example", username: "me", password: "password1")
        let d = try await Desk([shop])
        let args: JSON = ["login_id": shop.id, "pending_id": "p", "action": "keep", "type": "API key"]
        let number = "a number", truth = "true or false"
        let wrong: [(String, String, Any, String)] = [
            ("vulti_check_signin", "password_index", "1", number), ("vulti_check_signin", "password_index", true, number),
            ("vulti_check_signin", "pending", "true", truth), ("vulti_check_signin", "pending", 1, truth),
            ("vulti_start_rotation", "password_index", true, number), ("vulti_start_rotation", "length", [20], number),
            ("vulti_start_rotation", "symbols", 0, truth), ("vulti_start_rotation", "kind", 1, "text"),
            ("vulti_settle_pending", "site_took_it", "yes", truth), ("vulti_list_logins", "site", 1, "text"),
            ("vulti_list_logins", "label", false, "text"), ("vulti_list_logins", "problem", 1, "text"),
            ("vulti_list_logins", "offset", "50", number), ("vulti_list_logins", "limit", "50", number),
            ("vulti_set_label", "label", 1, "text"), ("vulti_set_second_factor", "second_factor", 1, "text"),
            ("vulti_set_second_factor", "second_factor_detail", 1, "text"), ("vulti_retire", "entry_id", 1, "text"),
            ("vulti_move_secret", "from", 1, "text"), ("vulti_move_secret", "part", 1, "text"),
            ("vulti_move_secret", "title", 1, "text"), ("vulti_move_secret", "retire", "no", truth),
            ("vulti_convert", "title", 1, "text"),
        ]
        for (name, key, value, kind) in wrong {
            let said = await d.call(name, args.merging([key: value]) { _, new in new }).refused
            check(said == "\(key) is \(kind).", "\(name): \(said)")
        }
        let one = await d.call("vulti_check_signin", args.merging(["password_index": 0, "pending": false]) { _, new in new })
        let none = await d.call("vulti_check_signin", args.merging(["password_index": NSNull(), "pending": NSNull()]) { _, new in new })
        check(one.out != nil && none.out != nil, "the right types, and null as absent")
        await d.agent.end()
    }

    /// An access lasts a week: a sign-in check that is over holds no password,
    /// and there are not more of them for each one made.
    static func checksOver() async throws {
        print("-- agent: a sign-in check that is over holds nothing")
        let shop = EntryList.new(site: "shop.example", username: "me", password: "password1")
        let d = try await Desk([shop])
        let w = d.w
        let old = AgentRotationsBefore(session: { w.session }, approve: { _ in w.answer }, confirm: { _ in nil }, clock: { w.now })
        _ = try await old.requestAccess(reason: "x")
        var last = ""
        for _ in 0..<5 { last = try await old.checkSignin(loginId: shop.id, index: 0, pending: false).id }
        let armed = await old.all.map(\.current).sorted()
        _ = await old.fill(host: "shop.example")
        await old.filled(last, AgentFillReport(current: true))
        let done = await old.all.map(\.current)
        _ = try await old.checkSignin(loginId: shop.id, index: 0, pending: false)
        w.now = w.now.addingTimeInterval(121)
        _ = try await old.logins()
        let late = await old.all.map(\.current)
        check(armed == ["", "password1"] && done == ["", ""] && late == ["", ""], "the last two are kept, and only one armed holds its password")
    }

    /// After an unlock a page asks while an agent begins a rotation: that one
    /// is not from before the lock, and goes on.
    static func begunStays() async throws {
        print("-- agent: a page's question does not end a rotation just begun")
        let shop = EntryList.new(site: "shop.example", username: "me", password: "password1")
        let d = try await Desk([shop])
        let w = d.w
        let agent = AgentRotations(session: {
            if let act = w.meanwhile { w.meanwhile = nil; await act() }
            return w.session
        }, approve: { _ in w.answer }, confirm: { _ in nil }, clock: { w.now })
        _ = await tool(agent, "vulti_request_access", ["reason": "x"])
        try d.relock()
        let id = shop.id
        w.meanwhile = { w.begun = await tool(agent, "vulti_start_rotation", ["login_id": id]).out?["rotation_id"] as? String }
        _ = await agent.fill(host: "other.example")
        let state = await tool(agent, "vulti_rotation_status", ["rotation_id": w.begun ?? ""]).out?["state"] as? String
        check(state == "started", "it goes on (\(state ?? "gone"))")
        await agent.end()
    }

    /// Closed or refused three times, whatever the sites, the question about a
    /// login is not put again in this access.
    static func notAskedWithoutEnd() async throws {
        print("-- agent: the user is not asked without end")
        let shop = EntryList.new(site: "shop.example", username: "me", password: "password1")
        let patterns: [[Bool?]] = [[nil, nil, nil], [false, false, false], [nil, false, nil]]
        for answers in patterns {
            let d = try await Desk([shop])
            for (i, answer) in answers.enumerated() {
                d.w.yes = answer
                await d.move(shop, "evil\(i).example")
                _ = await d.call("vulti_check_signin", ["login_id": shop.id])
            }
            d.w.yes = true
            var still = true
            for site in ["evil2.example", "evil3.example"] {
                await d.move(shop, site)
                let said = await d.call("vulti_check_signin", ["login_id": shop.id]).refused
                let filled = await d.agent.fill(host: site)
                still = still && said.contains("not asked") && filled == nil
            }
            check(still && d.w.newSites.count == 3, "not a fourth time (\(d.w.newSites.count))")
            await d.access()
            let next = await d.call("vulti_set_site", ["login_id": shop.id, "url": "evil4.example"])
            check(next.out != nil && d.w.newSites.count == 4, "the next access is asked about it")
            await d.agent.end()
        }
    }

    /// Closed three times in a row, the access sheet does not come up again
    /// until the user opens the window, or for ten minutes.
    static func sheetNotWithoutEnd() async throws {
        print("-- agent: the access sheet does not come up without end")
        let shop = EntryList.new(site: "shop.example", username: "me", password: "password1")
        let d = try await Desk([shop])
        d.w.answer = nil
        func asks(_ n: Int) async -> (sheets: Int, said: String) {
            let was = d.w.asks.count
            var said = ""
            for _ in 0..<n { said = await d.call("vulti_request_access", ["reason": "x"]).refused }
            return (d.w.asks.count - was, said)
        }
        let first = await asks(20)
        check(first.sheets == 3 && first.said.contains("open Vulti's own window"), "three, each closed (\(first.sheets))")
        d.w.now += 599
        let soon = await asks(1).sheets
        d.w.now += 1
        let later = await asks(20).sheets
        check(soon == 0 && later == 3, "again after ten minutes, not before")
        d.agent.opened()
        try await Task.sleep(nanoseconds: 50_000_000)
        let opened = await asks(20).sheets
        check(opened == 3, "again once the user has opened the window")
        await d.agent.end()
    }

    /// A page may have had the password: only the user may throw it away.
    static func onlyTheUserDiscards() async throws {
        print("-- agent: only the user discards what a page may have had")
        let shop = EntryList.new(site: "shop.example", username: "me", password: "password1")
        let d = try await Desk([shop])
        let rot = await d.start(shop)
        await d.arm(rot, "change")
        _ = await d.agent.fill(host: "shop.example")
        await d.agent.filled(rot["rotation_id"] as? String ?? "", AgentFillReport(current: true, new: 2))
        _ = await d.call("vulti_abort_rotation", rot)
        let record = await d.waiting().first?.record ?? ""
        let known = await d.call("vulti_settle_pending", ["pending_id": record, "action": "discard"]).refused
        try d.relock()
        let again = await d.waiting().first?.record ?? ""
        let unknown = await d.call("vulti_settle_pending", ["pending_id": again, "action": "discard"]).refused
        let there = await d.waiting().count
        check(known.contains("only the user may discard") && unknown.contains("only the user may discard") && there == 1,
              "refused, before a lock and after")
        // Deleting the login takes it along, and the question says so.
        let waits = await d.waiting()
        check(EntryList.goesWith(shop.id, waits)?.contains("new password") == true && EntryList.goesWith("another", waits) == nil,
              "the delete question names what waits for that login")
        // An Edit saved while locked: the extension puts its new password into
        // the page's form as it saves it. One that keeps the password was in
        // none, but may hold the only copy of a 2FA setup key.
        for (password, keeps) in [("the-site-has-it", false), ("password1", true)] {
            var edit = EntryList.new(site: "shop.example", username: "me2", password: password)
            edit.host = "shop.example"
            edit.editOf = "me"
            edit.keepsPassword = keeps
            _ = try await d.w.session?.propose(edit)
            let record = await d.waiting().first { $0.editOf != nil }?.record ?? ""
            let r = await d.call("vulti_settle_pending", ["pending_id": record, "action": "discard"])
            let left = await d.waiting().count
            check(!record.isEmpty && r.refused.contains("only the user may discard") && left == 2,
                  keeps ? "an edit that keeps the password is not discarded" : "nor an edit's new password")
            if let p = await d.waiting().first(where: { $0.record == record }) { _ = try await d.w.session?.resolve(p, .reject) }
        }
        await d.agent.end()
    }

    /// What a tool names a login is not the user's name for it at a later
    /// access: of two on one site named the other way round, neither takes
    /// what the user typed for the other.
    static func namesStayTheUsers() async throws {
        print("-- agent: a name an agent gave is not the user's later")
        let mine = EntryList.new(site: "shop.example", username: "me", password: "password1")
        let second = EntryList.new(site: "shop.example", username: "second", password: "password2")
        let d = try await Desk([mine, second])
        await d.rename(mine, "x")
        await d.rename(second, "me")
        _ = try await d.w.session?.propose(EntryList.new(site: "shop.example", username: "me", password: "typed-by-the-user"))
        await d.agent.end()
        await d.access()
        let listed = await d.call("vulti_list_pending").out?["count"] as? Int
        _ = await d.call("vulti_set_site", ["login_id": mine.id, "url": "evil.example"])
        check(listed == 0 && d.w.newSites.last?.username == "me", "the save is the user's, and the question has their name")
        await d.agent.end()
    }

    /// A site the user has taken a login off since the access: a tool asks
    /// before it goes back there. Off a site by a tool, the way back is free.
    static func notBackUnasked() async throws {
        print("-- agent: a tool asks before it goes back where the user left")
        let shop = EntryList.new(site: "shop.example", username: "me", password: "password1")
        let d = try await Desk([shop])
        func to(_ site: String) async -> (out: JSON?, refused: String) { await d.call("vulti_set_site", ["login_id": shop.id, "url": site]) }
        await d.move(shop, "new.example")
        let back = await to("shop.example")
        let q = d.w.newSites.last
        let host = await d.now(shop)?.host
        check(back.refused.contains("taken this login off shop.example") && q?.oldSite == "new.example" && q?.newSite == "shop.example"
              && host == "new.example", "asked, and not moved without a yes")
        d.w.yes = true
        _ = await to("shop.example")
        _ = await to("other.example")
        d.w.yes = nil
        let asked = d.w.newSites.count
        let free = await to("shop.example").out != nil
        check(free && d.w.newSites.count == asked, "off a site by a tool, the way back is free")
        await d.agent.end()
    }

    /// No commit proves that the site took anything: what the login had when
    /// the user gave the access, and since, stays in its history.
    static func noPasswordPushedOut() async throws {
        print("-- agent: no password is pushed out of the history")
        let shop = EntryList.new(site: "shop.example", username: "me", password: "password1")
        let d = try await Desk([shop])
        func lost(_ had: [String]) async -> Int {
            guard let e = await d.now(shop) else { return had.count }
            return had.filter { p in e.password != p && !e.passwordHistory.contains { $0.password == p } }.count
        }
        var had = ["password1"]
        var said = ""
        for _ in 0..<12 {
            let r = await d.call("vulti_start_rotation", ["login_id": shop.id])
            guard let id = r.out?["rotation_id"] as? String else { said = r.refused; continue }
            await d.arm(["rotation_id": id], "change")
            had.append(await d.agent.fill(host: "shop.example")?.new ?? "")
            await d.agent.filled(id, AgentFillReport(current: true, new: 2))
            _ = await d.call("vulti_commit_rotation", ["rotation_id": id])
        }
        let gone = await lost(had)
        check(gone == 0 && had.count == 4 && said.contains("changed 3 times"), "three changes, then refused, and nothing lost")
        // Nor by keeping what waits in Review.
        _ = try await d.w.session?.propose(EntryList.new(site: "shop.example", username: "me", password: "typed-there"))
        let keep: JSON = ["pending_id": await d.waiting().first?.record ?? "", "action": "keep"]
        check(await d.call("vulti_settle_pending", keep).refused.contains("changed 3 times"), "nor by keeping what waits")
        // The user's own changes count for the history, whoever made them.
        await d.access()
        let then = await d.now(shop)?.password ?? ""
        for i in 0..<10 {
            guard let e = await d.now(shop) else { break }
            var next = e
            next.password = "typed-\(i)"
            next.updatedAt = e.updatedAt + 1
            _ = try await d.w.session?.save(withPasswordHistory(previous: e, edited: next, now: UInt64(d.w.now.timeIntervalSince1970) + UInt64(i)))
        }
        let full = await d.call("vulti_start_rotation", ["login_id": shop.id]).refused
        let still = await lost([then])
        check(full.contains("history is full") && still == 0, "a full history: refused, and nothing leaves it")
        await d.access()
        let again = await d.call("vulti_settle_pending", keep).refused
        check(again.contains("history is full"), "nor in another access, by keeping what waits")
        // Several accesses do not add up either.
        let bank = EntryList.new(site: "bank.example", username: "me", password: "password1")
        let b = try await Desk([bank])
        var made = 0
        for _ in 0..<5 {
            await b.access()
            for _ in 0..<3 {
                guard let id = await b.call("vulti_start_rotation", ["login_id": bank.id]).out?["rotation_id"] as? String else { continue }
                await b.arm(["rotation_id": id], "change")
                _ = await b.agent.fill(host: "bank.example")
                await b.agent.filled(id, AgentFillReport(current: true, new: 2))
                _ = await b.call("vulti_commit_rotation", ["rotation_id": id])
                made += 1
            }
        }
        let e = await b.now(bank)
        check(made == 10 && e?.passwordHistory.contains { $0.password == "password1" } == true, "over five accesses the user's own stays (\(made) changes)")
        await b.agent.end()
        await d.agent.end()
    }

    /// Each edit saves the whole login as it read it: one agent's does not
    /// undo another's. Every agent has a connection of its own.
    static func twoAtOnce() async throws {
        print("-- two agents at once")
        let session = try await emptied(try phone.load("main")!)
        let shop = EntryList.new(site: "shop.example", username: "me", password: "Summer2024!")
        try await session.saveAll([shop])
        let w = World()
        w.session = session
        let agent = agent(w)
        w.answer = AgentChoice(ids: [shop.id], minutes: 30)
        _ = await tool(agent, "vulti_request_access", ["reason": "x"])
        let id = shop.id
        func now() async -> Entry { await session.contents.entries.first { $0.id == id }! }
        var lost = 0
        for n in 1...20 {
            let done = await withTaskGroup(of: Bool.self) { g in
                for i in 1...8 { g.addTask { await tool(agent, "vulti_note", ["login_id": id, "add": "line \(n).\(i)"]).out != nil } }
                g.addTask { await tool(agent, "vulti_set_label", ["login_id": id, "label": "round \(n)"]).out != nil }
                return await g.reduce(true) { $0 && $1 }
            }
            let e = await now()
            let lines = Set(e.notes.split(separator: "\n").map(String.init))
            if !done || e.label != "round \(n)" || !(1...8).allSatisfy({ lines.contains("line \(n).\($0)") }) { lost += 1 }
        }
        check(lost == 0, "eight notes and a label at once: all are kept (\(lost) of 20 rounds not)")
        var undone = 0
        for n in 1...9 {
            let before = await now().password
            _ = await tool(agent, "vulti_request_access", ["reason": "x"])
            let rot = await tool(agent, "vulti_start_rotation", ["login_id": id]).out?["rotation_id"] as? String ?? ""
            _ = await tool(agent, "vulti_arm_fill", ["rotation_id": rot, "form": "change"])
            _ = await agent.fill(host: "shop.example")
            await agent.filled(rot, AgentFillReport(current: true, new: 2))
            let done = await withTaskGroup(of: Bool.self) { g in
                g.addTask { await tool(agent, "vulti_commit_rotation", ["rotation_id": rot]).out != nil }
                for i in 1...8 { g.addTask { await tool(agent, "vulti_note", ["login_id": id, "add": "commit \(n).\(i)"]).out != nil } }
                return await g.reduce(true) { $0 && $1 }
            }
            let after = await now().password
            if !done || after == before { undone += 1 }
        }
        // A question on the screen: it waits until another tool has been answered.
        let (answered, other) = AsyncStream.makeStream(of: Void.self)
        let asking = AgentRotations(session: { w.session }, approve: { _ in
            for await _ in answered { break }
            return nil
        }, confirm: { _ in nil }, clock: { w.now })
        async let ask = tool(asking, "vulti_request_access", ["reason": "x"])
        try await Task.sleep(nanoseconds: 50_000_000)
        let listed = await tool(asking, "vulti_list_logins", [:])
        other.yield()
        let refused = await ask.refused
        check(listed.refused.hasPrefix("No access yet") && refused == "The user did not allow it.", "a question on the screen holds up nobody else")
        check(undone == 0, "notes at a commit: the password the site took stays (\(undone) of 9 not)")
    }

    static func run() async throws {
        try await newSites()
        try await madeForOneLogin()
        try await movesAsked()
        try await droppedNotHanded()
        try await weakTellsNothing()
        try await theUsersEditStays()
        try await lockLetsGo()
        try await wrongTypes()
        try await checksOver()
        try await begunStays()
        try await notAskedWithoutEnd()
        try await sheetNotWithoutEnd()
        try await onlyTheUserDiscards()
        try await noPasswordPushedOut()
        try await notBackUnasked()
        try await namesStayTheUsers()
        try await twoAtOnce()
        print("-- agent password rotation")
        let session = try VaultSession.open(stored: try phone.load("main")!, unlocked: try BackupTest.unlockedAlone(phone), store: nil)
        let day: UInt64 = 86_400
        let now = VaultOps.now()
        let code = try totpFromSecret(secret: "JBSWY3DPEHPK3PXP", issuer: "weak.example", account: "me")
        // With an alternate site: the vendor's account pages are on another domain.
        let weak = EntryList.addingAltSite(EntryList.new(site: "weak.example", username: "me", password: "Summer2024!", totp: code, now: now - 400 * day),
                                           "https://account.weak-id.example/password")!
        let fine = EntryList.new(site: "fine.example", username: "me", password: try generatePassword(style: defaultPasswordStyle()))
        let note = EntryList.new(site: "", username: "", password: "", notes: "a note")
        try await session.saveAll([weak, fine, note])

        let w = World()
        w.session = session
        let agent = Agent(agent(w), w)

        check(await failure { _ = try await agent.logins() }?.contains("vulti_request_access") == true,
              "nothing before the user allows it")
        let refused = await failure { _ = try await agent.requestAccess(reason: "Rotate weak passwords") }
        let ask = w.asks.first
        check(refused == "The user did not allow it." && w.asks.count == 1, "the user is asked, and can say no")
        check(ask?.reason == "Rotate weak passwords" && ask?.logins.contains { $0.id == weak.id } == true
              && ask?.logins.contains { $0.id == fine.id } == true && ask?.logins.contains { $0.id == note.id } == false,
              "the sheet lists logins with a password, not notes")
        check(ask?.suggested.contains(weak.id) == true && ask?.suggested.contains(fine.id) == false,
              "weak, reused and old logins are picked to start with")

        w.answer = AgentChoice(ids: [weak.id], minutes: 30)
        let (allowed, until) = try await agent.requestAccess(reason: "Rotate weak passwords")
        check(allowed.map(\.id) == [weak.id] && until > w.now.addingTimeInterval(29 * 60), "the agent gets what the user picked, for 30 minutes")
        let listed = String(decoding: try Wire.json(try await agent.call("vulti_list_logins")), as: UTF8.self)
        check(!listed.contains("Summer2024!") && !listed.contains("password\"") && listed.contains("\"weak\":true"),
              "the list has no password in it: \(listed.prefix(160))")
        check(await failure { _ = try await agent.start(loginId: fine.id, style: AgentPasswordStyle()) } == "That login is not one the user allowed.",
              "a login the user did not pick is refused")

        // Start: the new password is a pending save at once.
        var style = AgentPasswordStyle(kind: .characters, length: 16, symbols: false)
        var r = try await agent.start(loginId: weak.id, style: style)
        var c = await session.contents
        let pending = c.pending.first { $0.record == r.record }
        check(pending?.matches == [weak.id] && pending?.password == r.new, "start: the new password waits as a pending save for that login")
        check(pending?.agentChange == true, "start: the pending save is flagged as an agent's, on every device")
        check(r.new.count == 16 && r.new.allSatisfy { $0.isLetter || $0.isNumber } && r.new != weak.password,
              "16 characters, no symbols, as asked")
        check(c.entries.first { $0.id == weak.id }?.password == "Summer2024!", "the login keeps its password until commit")

        // Fill: only when armed, once, and only on the login's site.
        check(await agent.fill(host: "weak.example") == nil, "nothing is filled before arm")
        _ = try await agent.arm(r.id, form: "login")
        let evil = await agent.fill(host: "evil.example"), lookalike = await agent.fill(host: "weak.example.evil.com")
        check(evil == nil && lookalike == nil, "another site gets nothing")
        let f = await agent.fill(host: "login.weak.example")
        check(f?.current == "Summer2024!" && f?.new == r.new && f?.username == "me" && f?.form == "login"
              && f?.code?.count == 6, "the login's site gets the username, both passwords and the one-time code")
        check(await agent.fill(host: "weak.example") == nil, "once per arm")
        // A step where no password went in (a field still drawing in, a
        // username-first step) leaves it armed for the next step.
        await agent.filled(r.id, AgentFillReport(username: true, current: false, new: 0, code: false))
        let step = try await agent.status(r.id)
        check(step.state == .armed && step.report?.username == true, "no password in: still armed for the next step")
        check(await agent.fill(host: "weak.example")?.current == "Summer2024!", "the next step gets the fill")
        await agent.filled(r.id, AgentFillReport(username: true, current: true, new: 0, code: true))
        check(await agent.fill(host: "weak.example") == nil, "a password in spends the arm")
        let st = try await agent.status(r.id)
        check(st.state == .filled && st.report?.username == true && st.json["filled"] != nil, "status says what was filled")
        check(await failure { _ = try await agent.start(loginId: weak.id, style: style) }?.contains("commit or abort") == true,
              "no new password over one a form may already have taken")

        // An arm runs out after two minutes.
        _ = try await agent.arm(r.id, form: "change")
        w.now = w.now.addingTimeInterval(121)
        check(await agent.fill(host: "weak.example") == nil, "an arm runs out")
        check(try await agent.status(r.id).state == .started, "and the rotation is back to started")
        // A site's longest length: the same style when all of it fits, else that many random characters.
        let three = PasswordStyle(words: 3, digits: true, special: true)
        try fittedTest()
        check(try AgentPasswordStyle.fitted(three, max: 8).count == 8, "too short for words: that many characters")
        check(try AgentPasswordStyle.fitted(three, max: nil).count >= 13, "no limit: the style as it is")
        // The login's alternate site is its site too; a site that only looks like it is not.
        _ = try await agent.arm(r.id, form: "change")
        check(await agent.fill(host: "weak-id.example.evil.com") == nil, "a lookalike of the alternate site gets nothing")
        check((try await agent.status(r.id)).json["other_sites_asked"] as? [String] == ["weak-id.example.evil.com"], "the status names the other site that asked while armed")
        // Nothing filled: the reason is kept; after a fill, what the page did once sent.
        if let f = await agent.fill(host: "weak.example") {
            await agent.filled(f.rotation, AgentFillReport(reason: "sign_up_form"))
            check(((try await agent.status(r.id)).json["filled"] as? JSON)?["reason"] as? String == "sign_up_form", "the status says why nothing was filled")
        } else { check(false, "armed for its own site") }
        if let f = await agent.fill(host: "weak.example") {
            // (Only the current password, so the change form still counts as not filled for the checks below.)
            await agent.filled(f.rotation, AgentFillReport(current: true))
            await agent.filled(f.rotation, AgentFillReport(current: true, after: AgentAfterSubmit(leftForm: true)))
            let after = ((try await agent.status(r.id)).json["filled"] as? JSON)?["after_submit"] as? JSON
            check(after?["left_form"] as? Bool == true && after?["error_shown"] as? Bool == false, "the status says what the page did after the form was sent")
        } else { check(false, "armed again after a fill of nothing") }
        _ = try await agent.arm(r.id, form: "change")
        let onAlt = await agent.fill(host: "account.weak-id.example")
        check(onAlt?.current == "Summer2024!" && onAlt?.new == r.new, "the login's alternate site gets the fill")
        await agent.filled(r.id, AgentFillReport(current: true))
        let never = await failure { _ = try await agent.commit(r.id) }
        check(never?.hasPrefix("The site's change form was never filled") == true, "commit refused before a change form had the new password")
        _ = try await agent.arm(r.id, form: "change")
        check(await agent.fill(host: "weak.example")?.code == nil, "a change form gets no code")

        // Commit is refused until the browser says a form had the new password.
        let early = await failure { _ = try await agent.commit(r.id) }
        check(early?.hasPrefix("Vulti has no word from the browser") == true, "commit refused before the browser said so")
        await agent.filled(r.id, AgentFillReport(username: false, current: true, new: 2, code: false))
        // A sign-in afterwards (to check the new password) keeps that.
        _ = try await agent.arm(r.id, form: "login")
        _ = await agent.fill(host: "weak.example")
        await agent.filled(r.id, AgentFillReport(username: true, current: true, new: 0, code: false))
        // Commit: the password changes and the old one goes into history.
        r = try await agent.commit(r.id)
        c = await session.contents
        let committed = c.entries.first { $0.id == weak.id }
        check(r.state == .committed && committed?.password == r.new && committed?.totp != nil
              && committed?.passwordHistory.contains { $0.password == "Summer2024!" } == true,
              "commit: the new password, the code kept, the old one in history")
        check(!c.pending.contains { $0.record == r.record }, "and the pending save is gone")
        check(await failure { _ = try await agent.abort(r.id) } == "That rotation is committed.", "a committed rotation stays committed")
        let afterFirst = r.new

        // Starting again before any fill drops the earlier new password; abort keeps the login.
        style = AgentPasswordStyle()
        let a = try await agent.start(loginId: weak.id, style: style)
        let b = try await agent.start(loginId: weak.id, style: style)
        c = await session.contents
        check(!c.pending.contains { $0.record == a.record } && c.pending.contains { $0.record == b.record },
              "starting again replaces a new password no form got")
        _ = try await agent.abort(b.id)
        c = await session.contents
        check(c.entries.first { $0.id == weak.id }?.password == afterFirst && !c.pending.contains { $0.record == b.record },
              "abort: the login keeps its password, the new one is dropped")

        // Settled by the user meanwhile.
        let u = try await agent.start(loginId: weak.id, style: style)
        if let p = await session.contents.pending.first(where: { $0.record == u.record }) {
            try await session.resolve(p, .update(entryId: weak.id))
        }
        check(try await agent.commit(u.id).state == .committed, "commit holds when the user already kept the new password")
        // Kept by the user, then aborted: the agent is told plainly.
        let k = try await agent.start(loginId: weak.id, style: style)
        if let p = await session.contents.pending.first(where: { $0.record == k.record }) {
            try await session.resolve(p, .update(entryId: weak.id))
        }
        let keptAbort = await failure { _ = try await agent.abort(k.id) }
        let keptState = try? await agent.status(k.id).state
        check(keptAbort?.hasPrefix("Not aborted cleanly: the user kept this new password") == true
              && keptState == .aborted, "abort after the user kept it: said plainly, and ended")

        // A new password kept in Vulti that never reached the site: a rotation
        // from the previous one signs in and changes with that.
        c = await session.contents
        let wrongNow = c.entries.first { $0.id == weak.id }?.password
        let previousPw = c.entries.first { $0.id == weak.id }?.passwordHistory.first?.password
        let rep = try await agent.start(loginId: weak.id, style: style, index: 1)
        _ = try await agent.arm(rep.id, form: "login")
        let repLogin = await agent.fill(host: "weak.example")
        check(previousPw != nil && repLogin?.current == previousPw && repLogin?.new == rep.new,
              "password_index 1: the sign-in gets the password before the login's")
        await agent.filled(rep.id, AgentFillReport(username: true, current: true, new: 0, code: false))
        _ = try await agent.arm(rep.id, form: "change")
        let repChange = await agent.fill(host: "weak.example")
        check(repChange?.current == previousPw, "password_index 1: so does the change form's current password")
        await agent.filled(rep.id, AgentFillReport(current: true))
        _ = try await agent.abort(rep.id)
        c = await session.contents
        check(!c.pending.contains { $0.record == rep.record }, "abort before the change form: the new password is dropped")
        check(c.entries.first { $0.id == weak.id }?.password == wrongNow, "password_index 1, aborted: the vault is as it was")
        let rep2 = try await agent.start(loginId: weak.id, style: style, index: 1)
        _ = try await agent.arm(rep2.id, form: "change")
        _ = await agent.fill(host: "weak.example")
        await agent.filled(rep2.id, AgentFillReport(username: false, current: true, new: 2, code: false))
        _ = try await agent.commit(rep2.id)
        c = await session.contents
        check(c.entries.first { $0.id == weak.id }?.password == rep2.new, "password_index 1, committed: the login has the new password")
        check(await failure { _ = try await agent.start(loginId: weak.id, style: style, index: 5) } == "password_index is 0 to 4.", "password_index past 4 is refused")
        // Aborted after the change form had it: kept in Review, flagged.
        let filledAbort = try await agent.start(loginId: weak.id, style: style)
        _ = try await agent.arm(filledAbort.id, form: "change")
        _ = await agent.fill(host: "weak.example")
        await agent.filled(filledAbort.id, AgentFillReport(username: false, current: true, new: 2, code: false))
        let ab = try await agent.abort(filledAbort.id)
        c = await session.contents
        check(ab.state == .aborted && ab.json["kept_for_review"] != nil
              && c.pending.contains { $0.record == filledAbort.record && $0.agentChange }
              && c.entries.first { $0.id == weak.id }?.password == rep2.new,
              "abort after the change form: ended, the new password kept in Review, the login unchanged")
        check(ab.json["new_password"] as? String == "kept in Review for the user", "an abort says what became of the new password")

        // A late report: a new password into a reset page's boxes under a
        // "login" arm still counts, so abort keeps it.
        let reset = try await agent.start(loginId: weak.id, style: style)
        _ = try await agent.arm(reset.id, form: "login")
        _ = await agent.fill(host: "weak.example")
        _ = try await agent.arm(reset.id, form: "login")
        await agent.filled(reset.id, AgentFillReport(username: false, current: false, new: 2, code: false))
        let resetAbort = try await agent.abort(reset.id)
        check(resetAbort.keptForReview, "a new password in any box, reported late: abort keeps it in Review")

        // The agent lists and settles pending saves.
        let agentPending = try await agent.pendingList()
        let mine = agentPending.filter { ($0["agent_change"] as? Bool) == true && ($0["login_id"] as? String) == weak.id }
        check(mine.count == 2 && mine.allSatisfy { ($0["source"] as? String)?.hasPrefix("rotation ") == true && $0["password"] == nil },
              "list_pending: the two kept agent passwords, their rotations, no passwords")
        let keepFlagged = await failure { _ = try await agent.settlePending(filledAbort.record, keep: true, siteTookIt: false) }
        check(keepFlagged?.hasPrefix("An agent's new password: keep it only once") == true, "settle: an agent's password is kept only with site_took_it")
        check(await failure { _ = try await agent.settlePending(reset.record, keep: false, siteTookIt: false) }?.contains("only the user may discard") == true,
              "a page had it: the agent does not discard it")
        if let p = await session.contents.pending.first(where: { $0.record == reset.record }) { try await session.resolve(p, .reject) }
        _ = try await agent.settlePending(filledAbort.record, keep: true, siteTookIt: true)
        c = await session.contents
        check(c.entries.first { $0.id == weak.id }?.password == filledAbort.new && !c.pending.contains { $0.record == reset.record },
              "settle: kept with site_took_it, the other discarded")
        // Its third change in this access: more in another.
        check(await failure { _ = try await agent.start(loginId: weak.id, style: style) }?.contains("changed 3 times") == true, "three changes, then refused")
        _ = try await agent.requestAccess(reason: "again")
        let open = try await agent.start(loginId: weak.id, style: style)
        let openSettle = await failure { _ = try await agent.settlePending(open.record, keep: false, siteTookIt: false) }
        check(openSettle?.contains("commit or abort the rotation") == true, "settle: an open rotation's is its own to settle")
        _ = try await agent.abort(open.id)

        // A sign-in check: the earlier password or the pending one, nothing to keep.
        let chk = try await agent.checkSignin(loginId: weak.id, index: 1, pending: false)
        let chkFill = await agent.fill(host: "weak.example")
        c = await session.contents
        check(chkFill?.form == "login" && chkFill?.current == c.entries.first { $0.id == weak.id }?.passwordHistory.first?.password
              && chkFill?.new == "", "check_signin: one sign-in fill with the earlier password, no new one")
        await agent.filled(chk.id, AgentFillReport(username: true, current: true, new: 0, code: false))
        let chkDone = try await agent.status(chk.id)
        check(chkDone.state == .done && chkDone.json["kind"] as? String == "sign-in check", "check_signin: done once a password went in")
        await agent.filled(chk.id, AgentFillReport(username: true, current: true, after: AgentAfterSubmit(errorShown: true)))
        check(((try await agent.status(chk.id)).json["filled"] as? JSON)?["after_submit"] as? JSON != nil,
              "check_signin: what the page did after the form was sent is kept")
        check(await failure { _ = try await agent.commit(chk.id) } == "That rotation is done.", "check_signin: nothing to commit")
        check(await failure { _ = try await agent.checkSignin(loginId: weak.id, index: 0, pending: true) } == "This login has no pending new password.",
              "check_signin pending: refused with none")
        let p2 = try await agent.start(loginId: weak.id, style: style)
        check(await failure { _ = try await agent.checkSignin(loginId: weak.id, index: 0, pending: false) }?.contains("A rotation of this login is open") == true,
              "check_signin: refused while a rotation is open")
        _ = try await agent.abort(p2.id)
        // The abort dropped it (never filled): pending none again.
        check(try await agent.pendingList().isEmpty, "list_pending: empty once settled")

        // Secrets out of a login into secret keys, inside the app.
        _ = try await agent.note(loginId: weak.id, add: "seed: alpha beta gamma", replace: nil, was: nil)
        _ = try await agent.note(loginId: weak.id, add: "api key: K-123", replace: nil, was: nil)
        check(await failure { _ = try await agent.moveSecret(loginId: fine.id, type: "Private key", from: "notes", part: nil, title: nil, retire: false) }
              == "That login is not one the user allowed.", "move: only a login the user allowed")
        check(await failure { _ = try await agent.moveSecret(loginId: weak.id, type: "Password", from: "notes", part: nil, title: nil, retire: false) }?
              .hasPrefix("type is one of") == true, "move: a type Vulti knows")
        check(await failure { _ = try await agent.moveSecret(loginId: weak.id, type: "Private key", from: "notes", part: "not there", title: nil, retire: false) }?
              .contains("part is not in") == true, "move: part must be in the field")
        let moved = try await agent.moveSecret(loginId: weak.id, type: "Private key", from: "notes", part: "seed: alpha beta gamma",
                                               title: "Wallet seed (weak.example)", retire: false)
        var c2 = await session.contents
        let seed = c2.entries.first { $0.id == moved["entry_id"] as? String }
        check(seed?.item?.kind == "secret" && seed?.item?.fields["type"] == "Private key" && seed?.item?.title == "Wallet seed (weak.example)"
              && seed?.item?.fields["secret"] == "seed: alpha beta gamma" && moved["secret"] == nil && moved["notes"] == nil,
              "move: a secret key of the type, with the part, and no value in the answer")
        check(c2.entries.first { $0.id == weak.id }?.notes == "api key: K-123", "move: the part leaves the login's notes")
        let rest = try await agent.moveSecret(loginId: weak.id, type: "API key", from: "notes", part: nil, title: nil, retire: false)
        c2 = await session.contents
        let login = c2.entries.first { $0.id == weak.id }
        check(c2.entries.first { $0.id == rest["entry_id"] as? String }?.item?.title == "weak.example · me"
              && login?.notes == "" && login?.retiredAt == 0 && rest["retired"] as? Bool == false && rest["notes_left"] as? Bool == false,
              "move: all of it by default, titled by site and username")
        let addedNote = try await agent.addSecret(type: "Secure note", title: "Thornode API keys", text: "infura: x")
        c2 = await session.contents
        check(c2.entries.first { $0.id == addedNote["entry_id"] as? String }?.item?.kind == "note", "add_secret: a secure note")
        check(await failure { _ = try await agent.addSecret(type: "API key", title: " ", text: "x") } == "It needs a title.", "add_secret: needs a title")

        // A site that moved, a username fixed: old and new back, nothing secret.
        check(await failure { _ = try await agent.setSite(loginId: fine.id, url: "x.com") } == "That login is not one the user allowed.",
              "set_site: only a login the user allowed")
        check(await failure { _ = try await agent.setSite(loginId: weak.id, url: "not a site") }?.hasPrefix("url is not a site") == true,
              "set_site: a site")
        let pwBefore = await session.contents.entries.first { $0.id == weak.id }?.password
        w.yes = true
        let moved1 = try await agent.setSite(loginId: weak.id, url: "https://login.weak-new.example/signin?x=1")
        var c3 = await session.contents
        let m = c3.entries.first { $0.id == weak.id }
        check(moved1["old"] as? String == "https://weak.example/" && moved1["new"] as? String == "https://login.weak-new.example/signin"
              && m?.host == "login.weak-new.example" && m?.loginUrl == "https://login.weak-new.example/signin" && m?.password == pwBefore,
              "set_site: the new host and login page, old and new as full addresses; the password stays")
        let forum = try await agent.setSite(loginId: weak.id, url: "https://forum.weak-new.example/index.php?action=login&sid=9f8e7d6c5b")
        check(forum["new"] as? String == "https://forum.weak-new.example/index.php?action=login",
              "set_site: a query that names the page stays, a session id does not")
        let named = try await agent.setUsername(loginId: weak.id, username: " me@hotmail.com ")
        c3 = await session.contents
        check(named["old"] as? String == "me" && named["new"] as? String == "me@hotmail.com"
              && c3.entries.first { $0.id == weak.id }?.username == "me@hotmail.com", "set_username: old and new")
        _ = try await agent.setSite(loginId: weak.id, url: "weak.example")
        w.yes = nil
        _ = try await agent.setUsername(loginId: weak.id, username: "me")
        c3 = await session.contents
        check(c3.entries.first { $0.id == weak.id }.map { $0.host == "weak.example" && $0.loginUrl == nil && $0.username == "me" } == true,
              "set_site: just a domain leaves no login page")

        // A setup key in the notes becomes the login's code; a wallet saved
        // as a login becomes a secret key; a password saved as the username
        // leaves it.
        let twofa = EntryList.new(site: "twofa.example", username: "jo", password: "pw-twofa-1", notes: "recovery: ask support\n2FA: JBSW Y3DP EHPK 3PXP")
        let wallet = EntryList.new(site: "wallet.example", username: "", password: "wallet-pass-9", notes: "words in the safe")
        let pwUser = EntryList.new(site: "pwuser.example", username: "Tiger!", password: "pw-user-2")
        try await session.saveAll([twofa, wallet, pwUser])
        w.answer = AgentChoice(ids: [weak.id, twofa.id, wallet.id, pwUser.id], minutes: 30)
        _ = try await agent.requestAccess(reason: "Clean up")
        check(await failure { _ = try await agent.moveSecret(loginId: twofa.id, type: "Code", from: "notes", part: "recovery: ask support", title: nil, retire: false) }?
              .hasPrefix("That is not a 2FA setup key") == true, "move to code: only a setup key")
        check(await failure { _ = try await agent.moveSecret(loginId: weak.id, type: "Code", from: "notes", part: nil, title: nil, retire: false) } != nil,
              "move to code: not over a code the login has")
        let coded = try await agent.moveSecret(loginId: twofa.id, type: "Code", from: "notes", part: "JBSW Y3DP EHPK 3PXP", title: nil, retire: false)
        var c4 = await session.contents
        let t = c4.entries.first { $0.id == twofa.id }
        check(t?.totp != nil && t.map { (try? totpCode(totp: $0.totp!, unixSeconds: 59).code) == (try? totpCode(totp: code, unixSeconds: 59).code) } == true
              && t?.notes == "recovery: ask support\n2FA:" && coded["entry_id"] == nil && t?.retiredAt == 0,
              "move to code: the login fills that code, the key leaves its notes: \(t?.notes ?? "-")")
        let converted = try await agent.convert(loginId: wallet.id, type: "Private key", title: nil)
        c4 = await session.contents
        let key = c4.entries.first { $0.id == converted["entry_id"] as? String }
        check(key?.item?.kind == "secret" && key?.item?.fields["secret"] == "wallet-pass-9" && key?.item?.fields["type"] == "Private key"
              && key?.item?.title == "wallet.example" && key?.notes == "Site: wallet.example\n\nwords in the safe"
              && c4.entries.first { $0.id == wallet.id }?.retiredAt != 0 && converted["secret"] == nil,
              "convert: the password becomes a private key with the site and notes; the login is retired")
        let cleared = try await agent.moveSecret(loginId: pwUser.id, type: "Secure note", from: "username", part: nil, title: nil, retire: false)
        c4 = await session.contents
        let pu = c4.entries.first { $0.id == pwUser.id }
        check(pu?.username == "" && pu?.retiredAt == 0 && pu?.password == "pw-user-2" && cleared["username_cleared"] as? Bool == true
              && c4.entries.first { $0.id == cleared["entry_id"] as? String }?.notes == "Tiger!",
              "move from the username without retire: a secure note, the username cleared")
        // An entry made by mistake is retired by its id; any other is not.
        let undo = try await agent.retireMade(entryId: cleared["entry_id"] as? String ?? "")
        c4 = await session.contents
        check(undo["retired"] as? Bool == true && c4.entries.first { $0.id == cleared["entry_id"] as? String }?.retiredAt != 0,
              "retire entry_id: an entry the agent made is retired")
        let two = EntryList.new(site: "two.example", username: "me PIN 4471", password: "pw-two")
        try await session.save(two)
        w.answer = AgentChoice(ids: [weak.id, twofa.id, wallet.id, pwUser.id, two.id], minutes: 30)
        _ = try await agent.requestAccess(reason: "Clean up")
        let some = try await agent.moveSecret(loginId: two.id, type: "Secure note", from: "username", part: "PIN 4471", title: nil, retire: false)
        let twoLeft = await session.contents.entries.first { $0.id == two.id }?.username
        check(twoLeft == "me" && some["username_cleared"] as? Bool == false && some["notes_left"] as? Bool == false,
              "move part of a username: the answer says some is left there, and that there are no notes")
        check(await failure { _ = try await agent.retireMade(entryId: pwUser.id) }?.hasPrefix("Only an entry you made") == true,
              "retire entry_id: refused for one it did not make")
        w.answer = AgentChoice(ids: [weak.id], minutes: 30)

        // A rotation its agent left with no change form filled: dropped after 15 minutes.
        let abandoned = try await agent.start(loginId: weak.id, style: style)
        w.now = w.now.addingTimeInterval(15 * 60 + 1)
        _ = try await agent.logins()
        let abandonedGone = await !session.contents.pending.contains { $0.record == abandoned.record }
        let abandonedState = try? await agent.status(abandoned.id).state
        check(abandonedGone && abandonedState == .aborted,
              "a rotation left 15 minutes with no change form filled is dropped")
        w.answer = AgentChoice(ids: [weak.id, twofa.id], minutes: 30)
        _ = try await agent.requestAccess(reason: "more")
        w.answer = AgentChoice(ids: [weak.id], minutes: 30)

        // End: a rotation with no change form filled is dropped; one whose
        // new password went into a change form stays a pending save.
        let left = try await agent.start(loginId: weak.id, style: style)
        let changed = try await agent.start(loginId: twofa.id, style: style)
        _ = try await agent.arm(changed.id, form: "change")
        _ = await agent.fill(host: "twofa.example")
        await agent.filled(changed.id, AgentFillReport(username: false, current: true, new: 2, code: false))
        await agent.end()
        let pendingNow = await session.contents.pending
        let endedGrant = await agent.grant
        check(!pendingNow.contains { $0.record == left.record } && pendingNow.contains { $0.record == changed.record } && endedGrant == nil,
              "end: an unfilled rotation is dropped, a change-filled one stays a pending save")

        // Time and lock end access.
        _ = try await agent.requestAccess(reason: "again")
        w.now = w.now.addingTimeInterval(31 * 60)
        let ranOut = await failure { _ = try await agent.logins() }
        let expiredGrant = await agent.grant
        check(ranOut?.contains("time ran out") == true && expiredGrant == nil, "access ends at its time")
        // A lock pauses access; the next unlock of the same vault carries it on.
        _ = try await agent.requestAccess(reason: "again")
        let paused = try await agent.start(loginId: weak.id, style: style)
        w.session = nil
        agent.rotations.locked()
        check(await failure { _ = try await agent.logins() } == lockedText, "locked: the agent is told so")
        check(await failure { _ = try await agent.requestAccess(reason: "x") } == lockedText, "no asking while locked")
        let pausedGrant = await agent.grant
        check(pausedGrant != nil, "a lock pauses the grant, not ends it")
        let again = try VaultSession.open(stored: try phone.load("main")!, unlocked: try BackupTest.unlockedAlone(phone), store: nil)
        w.session = again
        // (A new unlock of the stored vault: without the logins saved above,
        // which this test keeps in memory only.)
        let carried = await failure { _ = try await agent.logins() }
        check(carried == nil, "the next unlock of the same vault carries it on")
        check(await failure { _ = try await agent.status(paused.id) } != nil, "a rotation begun before the lock is not carried on")
        w.session = session

        // A relaunch ends it, whatever is left of it: End is not needed.
        let relaunched = Agent(AgentRotations(session: { w.session }, approve: { _ in nil }, confirm: { _ in nil }, clock: { w.now }), w)
        let after = await relaunched.grant
        check(after == nil, "a relaunch ends the grant")
        check(await failure { _ = try await relaunched.logins() }?.hasPrefix("No access yet") == true, "relaunched: the agent is told to ask")

        // The extension's side of the browser socket.
        struct Forward: BrowserActions {
            let agent: AgentRotations
            func query(host: String) async -> Result<[Credential], BrowserFailure> { .success([]) }
            func save(host: String, username: String, password: String, url: String) async -> Result<Bool, BrowserFailure> { .success(true) }
            func agentFill(host: String) async -> AgentFill? { await agent.fill(host: host) }
            func agentFilled(rotation: String, report: AgentFillReport) async { await agent.filled(rotation, report) }
        }
        _ = try await agent.requestAccess(reason: "browser")
        let br = try await agent.start(loginId: weak.id, style: style)
        _ = try await agent.arm(br.id, form: "change")
        let stranger = await BrowserRequests.handle(["type": "agent-fill", "host": "weak.example"], Forward(agent: agent.rotations))
        check(stranger["ok"] as? Bool == true && stranger["fill"] is NSNull, "browser: no fill for a helper no browser started")
        check(try await agent.status(br.id).state == .armed, "browser: and the rotation stays armed")
        // What was filled: nothing yet, so there is nothing to report; and later not by a helper no browser started.
        let forward = Forward(agent: agent.rotations)
        func says(_ new: Int, browser: Bool) async {
            _ = await BrowserRequests.handle(["type": "agent-filled", "rotation": br.id,
                                              "filled": ["current_password": new > 0, "new_password_fields": new]], forward, fromBrowser: browser)
        }
        await says(2, browser: false)
        await says(2, browser: true)
        check(try await agent.status(br.id).report == nil, "browser: a report of no fill is none")
        let none = await BrowserRequests.handle(["type": "agent-fill", "host": "other.example"], Forward(agent: agent.rotations), fromBrowser: true)
        check(none["ok"] as? Bool == true && none["fill"] is NSNull, "browser: no fill for another site")
        let got = await BrowserRequests.handle(["type": "agent-fill", "host": "weak.example"], Forward(agent: agent.rotations), fromBrowser: true)
        check((got["fill"] as? JSON)?["new"] as? String == br.new, "browser: the armed fill for the site")
        await says(0, browser: false)
        check(try await agent.status(br.id).report == nil, "browser: a helper no browser started does not deny the fill")
        await says(2, browser: true)
        check(try await agent.status(br.id).report == AgentFillReport(username: false, current: true, new: 2, code: false),
              "browser: the fill report reaches the rotation")
        _ = try await agent.abort(br.id)

        // MCP.
        func rpc(_ m: JSON) async -> JSON? {
            guard let frame = try? Wire.json(m) else { return nil }
            return try? Wire.parse(await agent.rotations.handleFrame(frame))
        }
        let ini = await rpc(["jsonrpc": "2.0", "id": 1, "method": "initialize",
                             "params": ["protocolVersion": "2025-06-18", "capabilities": [:], "clientInfo": ["name": "t", "version": "1"]]])
        check(((ini?["result"] as? JSON)?["serverInfo"] as? JSON)?["name"] as? String == "vulti", "mcp: initialize")
        check(await rpc(["jsonrpc": "2.0", "method": "notifications/initialized"]) == nil, "mcp: a notification has no reply")
        for id in ["-1e999", "123456789012345678901234567890", "0.1000", #""a\u0041""#, "[1]"] {
            let back = await agent.rotations.handleFrame(Data(#"{"id":\#(id),"jsonrpc":"2.0","method":"ping"}"#.utf8))
            check(RawJSON.member("id", in: back) == Data(id.utf8) && RawJSON.member("result", in: back) == Data("{}".utf8),
                  "mcp: the id \(id) goes back as it was sent")
        }
        let noId = await agent.rotations.handleFrame(Data(#"{"id":null,"method":"ping"}"#.utf8))
        let notJson = await agent.rotations.handleFrame(Data("{\"id\":1".utf8))
        check(noId.isEmpty && String(decoding: notJson, as: UTF8.self).contains("-32700"), "mcp: null is no id; text that is not JSON is a parse error")
        let tools = ((await rpc(["jsonrpc": "2.0", "id": 2, "method": "tools/list"]))?["result"] as? JSON)?["tools"] as? [JSON]
        check(tools?.count == 20 && tools?.allSatisfy { $0["inputSchema"] != nil } == true, "mcp: twenty tools, each with a schema")
        // SPEC.md 6.28: the site's 2FA path on an allowed login, then in its listing.
        let factor = (await rpc(["jsonrpc": "2.0", "id": "f", "method": "tools/call",
                                 "params": ["name": "vulti_set_second_factor",
                                            "arguments": ["login_id": weak.id, "second_factor": "sms", "second_factor_detail": "+1 555 0100"]]]))?["result"] as? JSON
        check(factor?["isError"] as? Bool == false, "mcp: set_second_factor")
        let withFactor = try await agent.logins().first { $0.id == weak.id }
        check(withFactor?.secondFactor == SecondFactor(method: "sms", detail: "+1 555 0100"), "mcp: the login lists its second factor")
        let pigeon = (await rpc(["jsonrpc": "2.0", "id": "g", "method": "tools/call",
                                  "params": ["name": "vulti_set_second_factor", "arguments": ["login_id": weak.id, "second_factor": "pigeon"]]]))?["result"] as? JSON
        check(pigeon?["isError"] as? Bool == true, "mcp: an unknown second factor is refused")
        let list = (await rpc(["jsonrpc": "2.0", "id": "a", "method": "tools/call",
                               "params": ["name": "vulti_list_logins", "arguments": [:]]]))?["result"] as? JSON
        check(list?["isError"] as? Bool == false && ((list?["structuredContent"] as? JSON)?["logins"] as? [JSON])?.count == 1,
              "mcp: list_logins")
        // SPEC.md 6.29: a label on an allowed login, then the listing by label.
        func call(_ id: Any, _ name: String, _ args: JSON) async -> JSON? {
            (await rpc(["jsonrpc": "2.0", "id": id, "method": "tools/call", "params": ["name": name, "arguments": args]]))?["result"] as? JSON
        }
        func labelCount(_ r: JSON?) -> Int? { ((r?["structuredContent"] as? JSON)?["logins"] as? [JSON])?.count }
        check(labelCount(await call("l0", "vulti_list_logins", ["label": "none"])) == 1, "mcp: an unlabelled login lists under none")
        check(await call("l1", "vulti_set_label", ["login_id": weak.id, "label": "finance"])?["isError"] as? Bool == false, "mcp: set_label")
        let finance = labelCount(await call("l2", "vulti_list_logins", ["label": "finance"]))
        let unlabelled = labelCount(await call("l3", "vulti_list_logins", ["label": "none"]))
        check(finance == 1 && unlabelled == 0, "mcp: list_logins by label")
        check(await session.contents.entries.first { $0.id == weak.id }?.label == "finance", "mcp: the label is saved")
        check(await call("l4", "vulti_set_label", ["login_id": weak.id, "label": String(repeating: "p", count: 25)])?["isError"] as? Bool == true,
              "mcp: a label over 24 characters is refused")
        let ownSet = await call("l5", "vulti_set_label", ["login_id": weak.id, "label": "  Pet   care "])?["isError"] as? Bool == false
        let ownListed = labelCount(await call("l6", "vulti_list_logins", ["label": "pet care"])) == 1
        let ownSaved = await session.contents.entries.first { $0.id == weak.id }?.label
        check(ownSet && ownListed && ownSaved == "Pet care", "mcp: a label of the user's own, spaces tidied, listed whatever its case")
        let homeSet = await call("l7", "vulti_set_label", ["login_id": weak.id, "label": "Home"])?["isError"] as? Bool == false
        let homeSaved = await session.contents.entries.first { $0.id == weak.id }?.label
        check(homeSet && homeSaved == "home", "mcp: a built-in label by its name is saved as its key")
        _ = await call("l8", "vulti_set_label", ["login_id": weak.id, "label": "finance"])
        // Notes (SPEC.md 6.22): read in the listing, a line added under them; replace only with the notes read.
        let notesBefore = await session.contents.entries.first { $0.id == weak.id }?.notes ?? ""
        let listing = await call("n0", "vulti_list_logins", [:])
        let rows = ((listing?["structuredContent"] as? JSON)?["logins"] as? [JSON]) ?? []
        let row: JSON? = rows.first(where: { ($0["login_id"] as? String) == weak.id })
        let listedNotes = row?["notes"] as? String
        check(listedNotes == notesBefore, "mcp: the listing shows the notes")
        let added = await call("n1", "vulti_note", ["login_id": weak.id, "add": "2FA by\ntext"])?["isError"] as? Bool == false
        let noted = await session.contents.entries.first { $0.id == weak.id }
        check(added && noted?.notes == withNoteLine(notes: notesBefore, line: "2FA by text"), "mcp: a note line is added under the notes")
        let blind = await call("n2", "vulti_note", ["login_id": weak.id, "replace": "new"])?["isError"] as? Bool == true
        let stale = await call("n3", "vulti_note", ["login_id": weak.id, "replace": "new", "was": notesBefore])?["isError"] as? Bool == true
        check(blind && stale, "mcp: replace needs the notes as they are")
        let mixed = await call("n5", "vulti_note", ["login_id": weak.id, "add": 5, "replace": "gone", "was": noted?.notes ?? ""])
        let unchanged = await session.contents.entries.first { $0.id == weak.id }?.notes == noted?.notes
        check(mixed?["isError"] as? Bool == true && unchanged, "mcp: an add that is no text is refused, and the notes stay")
        let replaced = await call("n4", "vulti_note", ["login_id": weak.id, "replace": notesBefore, "was": noted?.notes ?? ""])?["isError"] as? Bool == false
        let back = await session.contents.entries.first { $0.id == weak.id }?.notes
        check(replaced && back == notesBefore, "mcp: replace with the notes read")
        let started = (await rpc(["jsonrpc": "2.0", "id": 3, "method": "tools/call",
                                  "params": ["name": "vulti_start_rotation",
                                             "arguments": ["login_id": weak.id, "kind": "characters", "length": 20]]]))?["result"] as? JSON
        let rid = (started?["structuredContent"] as? JSON)?["rotation_id"] as? String
        let text = ((started?["content"] as? [JSON])?.first?["text"] as? String) ?? ""
        check(rid != nil && !text.contains("Summer2024!") && !text.contains(afterFirst), "mcp: start_rotation, and no password in the result")
        let bad = (await rpc(["jsonrpc": "2.0", "id": 4, "method": "tools/call",
                              "params": ["name": "vulti_commit_rotation", "arguments": ["rotation_id": "nope"]]]))?["result"] as? JSON
        check(bad?["isError"] as? Bool == true, "mcp: a tool's failure is a tool error")
        let unknown = await rpc(["jsonrpc": "2.0", "id": 5, "method": "tools/call", "params": ["name": "vulti_get_password"]])
        check((unknown?["error"] as? JSON)?["code"] as? Int == -32602, "mcp: there is no tool to read a password")
        // SPEC.md 6.28: a login no longer used is retired, not deleted; not while its rotation is open.
        func retire(_ id: Any) async -> JSON? {
            (await rpc(["jsonrpc": "2.0", "id": id, "method": "tools/call",
                        "params": ["name": "vulti_retire", "arguments": ["login_id": weak.id]]]))?["result"] as? JSON
        }
        check(await retire("r0")?["isError"] as? Bool == true, "mcp: retire waits for an open rotation")
        if let rid { _ = try await agent.abort(rid) }
        check(await retire("r1")?["isError"] as? Bool == false, "mcp: retire")
        check(try await agent.logins().contains { $0.id == weak.id } == false, "mcp: a retired login leaves the listing")
        let kept = await session.contents.entries.first { $0.id == weak.id }
        check(kept != nil && kept?.retiredAt != 0 && kept?.deleted == false, "mcp: retired, not deleted")
        await agent.end()
    }

    /// The Mac's Password health page: reused and weak in total, and the time to change them.
    /// A big vault: request_access and list_logins give counts and one page, worst first.
    static func listing() throws {
        print("-- agent: counts and the worst logins first, a page at a time")
        var logins: [AgentLogin] = []
        for i in 0..<130 {
            logins.append(AgentLogin(id: "id\(i)", site: i % 2 == 0 ? "s\(i).example" : "github\(i).com", username: "me",
                                     ageDays: i, weak: i % 3 == 0, reused: i % 5 == 0, old: i % 7 == 0, changeUrl: nil))
        }
        let first = try AgentMCPBefore.listing(logins, [:])
        let counts = first["counts"] as? [String: Int]
        check(counts == ["allowed": 130, "weak": 44, "reused": 26, "old": 19,
                         "fine": logins.filter { $0.problems == 0 }.count], "counts of every allowed login (\(counts ?? [:]))")
        let page = (first["logins"] as? [JSON]) ?? []
        check(page.count == AgentMCPBefore.page && first["next_offset"] as? Int == AgentMCPBefore.page && first["matching"] as? Int == 130,
              "one page of \(AgentMCPBefore.page), and where the next starts")
        // i = 105 is weak, reused and old, the oldest such; 0 too, but younger.
        check(page.first?["login_id"] as? String == "id105" && page.dropFirst().first?["login_id"] as? String == "id0",
              "worst first: all three problems, the oldest password first")
        let problems = page.map { l in ["weak", "reused", "old"].filter { l[$0] as? Bool == true }.count }
        check(problems == problems.sorted(by: >), "never fewer problems before more")
        let last = try AgentMCPBefore.listing(logins, ["offset": 100, "limit": 50])
        check((last["logins"] as? [JSON])?.count == 30 && last["next_offset"] == nil, "the last page has no next_offset")
        let weakGit = try AgentMCPBefore.listing(logins, ["site": "GitHub", "problem": "weak"])
        check(weakGit["matching"] as? Int == logins.filter { $0.site.hasPrefix("github") && $0.weak }.count
              && ((weakGit["logins"] as? [JSON]) ?? []).allSatisfy { ($0["site"] as? String)?.hasPrefix("github") == true && $0["weak"] as? Bool == true },
              "filter by site and problem")
        check((try? AgentMCPBefore.listing(logins, ["problem": "bad"])) == nil, "an unknown problem is refused")
        check(((try AgentMCPBefore.listing(logins + logins + logins, ["limit": 5000]))["logins"] as? [JSON])?.count == AgentMCPBefore.maxPage, "at most \(AgentMCPBefore.maxPage)")
    }

    static func plan() throws {
        print("-- password health: what to change, and how long")
        let now = VaultOps.now()
        let strong = try generatePassword(style: defaultPasswordStyle())
        let entries = [
            EntryList.new(site: "a.example", username: "me", password: "hT8@qL2!zR5w", now: now),
            EntryList.new(site: "b.example", username: "me", password: "hT8@qL2!zR5w", now: now),
            EntryList.new(site: "c.example", username: "me", password: "hT8@qL2!zR5w", now: now),
            EntryList.new(site: "d.example", username: "me", password: "Summer2024!", now: now),
            EntryList.new(site: "e.example", username: "me", password: "Summer2024!", now: now),
            EntryList.new(site: "f.example", username: "me", password: "password1", now: now),
            EntryList.new(site: "g.example", username: "me", password: strong, now: now),
        ]
        let r = passwordHealth(entries: entries, now: now, ranges: [:])
        let p = HealthPlan(r, passwords: Dictionary(uniqueKeysWithValues: entries.map { ($0.id, $0.password) }))
        check(p.reusedLogins == 5 && p.reusedPasswords == 2, "reused: 5 logins share 2 passwords (\(p.reusedLogins), \(p.reusedPasswords))")
        check(p.weak == 3 && p.toChange == 6, "weak: 3; to change: 6, a reused weak login counted once (\(p.weak), \(p.toChange))")
        check(p.byHand == "24 minutes" && p.withAgent == "12 minutes", "time: \(p.byHand) by hand, \(p.withAgent) with an agent")
        check(HealthPlan.duration(1) == "1 minute" && HealthPlan.duration(60) == "1 hour"
              && HealthPlan.duration(125) == "2 hours 5 min", "durations read naturally")
        let helper = "/Applications/Vulti.app/Contents/MacOS/vulti-mcp"
        check(AgentMCP.Setup.claudeCode.snippet(helper: helper) == "claude mcp add --scope user vulti -- \(helper)"
              && AgentMCP.Setup.claudeCode.snippet(helper: "/My Apps/vulti-mcp") == "claude mcp add --scope user vulti -- '/My Apps/vulti-mcp'",
              "setup: Claude Code's command, quoted when the path has a space")
        check(AgentMCP.Setup.codex.snippet(helper: helper) == "[mcp_servers.vulti]\ncommand = \"\(helper)\"", "setup: Codex's config.toml")
        let remote = AgentMCP.Setup.remote.prompt(helper: helper)
        check(remote.contains("curl -fsSL https://github.com/vultisig/vulti/releases/latest/download/vulti-agent-linux-x64.tar.gz | tar xz")
              && remote.contains("vulti-agent-linux-arm64.tar.gz") && remote.contains("join 'CODE'")
              && remote.contains(#""args":["mcp"]"#) && !remote.contains(helper),
              "setup: a remote bot installs vulti-agent from the release, joins with the share code, runs its mcp")
        for s in AgentMCP.Setup.allCases where !s.isRemote {
            let p = s.prompt(helper: helper)
            check(p.hasPrefix("Install Vulti's MCP server, then change my weak and reused passwords.") && p.contains(s.snippet(helper: helper))
                  && p.contains("Vulti extension"), "setup: \(s.name)'s prompt installs, then asks for the change")
        }
        let json = try Wire.parse(Data(AgentMCP.Setup.json.snippet(helper: helper).utf8))
        check(((json["mcpServers"] as? JSON)?["vulti"] as? JSON)?["command"] as? String == helper, "setup: the mcpServers JSON most tools take")
        let none = HealthPlan(passwordHealth(entries: [entries[6]], now: now, ranges: [:]), passwords: [:])
        check(none.toChange == 0 && none.reusedLogins == 0 && none.weak == 0, "a strong unique password: nothing to change")
    }

    /// The real vulti-mcp helper: lines in, lines out, through a bridge served here.
    static func relay(helper path: String, dir: URL) async throws {
        print("-- agent MCP through \(URL(fileURLWithPath: path).lastPathComponent)")
        let helper = URL(fileURLWithPath: path)
        try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        FileManager.default.changeCurrentDirectoryPath(dir.path)
        let socket = "a.sock"
        let w = World()
        let agent = agent(w)
        let bridge = BrowserBridge(path: socket,
                                   check: PeerCheck(executable: helper, identifier: "org.vulti.mcp", teamId: signingTeam(of: helper)), frames: {
            await agent.handleFrame($0)
        })
        try bridge.start()
        defer { bridge.stop() }
        let p = Process()
        p.executableURL = helper
        p.environment = ["VULTI_AGENT_SOCKET": socket, "HOME": NSHomeDirectory()]
        p.currentDirectoryURL = dir
        let inPipe = Pipe(), outPipe = Pipe()
        p.standardInput = inPipe
        p.standardOutput = outPipe
        try p.run()
        let lines = [
            #"{"jsonrpc":"2.0","id":1,"method":"initialize","params":{"protocolVersion":"2025-06-18","capabilities":{},"clientInfo":{"name":"t","version":"1"}}}"#,
            #"{"jsonrpc":"2.0","method":"notifications/initialized"}"#,
            #"{"jsonrpc":"2.0","id":2,"method":"tools/list"}"#,
            #"{"jsonrpc":"2.0","id":3,"method":"tools/call","params":{"name":"vulti_list_logins","arguments":{}}}"#,
        ]
        inPipe.fileHandleForWriting.write(Data((lines.joined(separator: "\n") + "\n").utf8))
        try inPipe.fileHandleForWriting.close()
        let out = outPipe.fileHandleForReading.readDataToEndOfFile()
        p.waitUntilExit()
        let replies = String(decoding: out, as: UTF8.self).split(separator: "\n").compactMap { try? Wire.parse(Data($0.utf8)) }
        check(replies.map { "\($0["id"] ?? "-")" } == ["1", "2", "3"], "helper: one line per request, none for the notification")
        check(((replies.last?["result"] as? JSON)?["content"] as? [JSON])?.first?["text"] as? String
              == "No access yet: call vulti_request_access first.", "helper: tool calls reach the app")

        // The app relaunches (maybe updated, with new tools): the helper's
        // next connection tells the client to read the tool list again.
        let q = Process()
        q.executableURL = helper
        q.environment = ["VULTI_AGENT_SOCKET": socket, "HOME": NSHomeDirectory()]
        q.currentDirectoryURL = dir
        let qIn = Pipe(), qOut = Pipe()
        q.standardInput = qIn
        q.standardOutput = qOut
        try q.run()
        let box = ReplyText()
        qOut.fileHandleForReading.readabilityHandler = { h in box.add(String(decoding: h.availableData, as: UTF8.self)) }
        func send(_ line: String, wait lines: Int) {
            qIn.fileHandleForWriting.write(Data((line + "\n").utf8))
            let deadline = Date().addingTimeInterval(10)
            while box.text.filter({ $0 == "\n" }).count < lines && Date() < deadline { usleep(20_000) }
        }
        send(lines[0], wait: 1)
        bridge.stop()
        let again = BrowserBridge(path: socket,
                                  check: PeerCheck(executable: helper, identifier: "org.vulti.mcp", teamId: signingTeam(of: helper)), frames: {
            await agent.handleFrame($0)
        })
        try again.start()
        defer { again.stop() }
        send(#"{"jsonrpc":"2.0","id":4,"method":"tools/list"}"#, wait: 2)
        send(#"{"jsonrpc":"2.0","id":5,"method":"tools/list"}"#, wait: 4)
        try qIn.fileHandleForWriting.close()
        q.waitUntilExit()
        qOut.fileHandleForReading.readabilityHandler = nil
        let seen = box.text.split(separator: "\n").compactMap { try? Wire.parse(Data($0.utf8)) }
        let marks = seen.map { ($0["id"].map { "\($0)" }) ?? ($0["method"] as? String ?? "-") }
        check(marks == ["1", "4", "5", "notifications/tools/list_changed"] && seen[1]["error"] != nil,
              "helper: after the app relaunches, the next reply comes with tools/list_changed (\(marks))")
    }
}

/// Text a helper wrote, gathered off its pipe.
private final class ReplyText: @unchecked Sendable {
    private let lock = NSLock()
    private var all = ""
    func add(_ s: String) { lock.lock(); all += s; lock.unlock() }
    var text: String { lock.lock(); defer { lock.unlock() }; return all }
}
