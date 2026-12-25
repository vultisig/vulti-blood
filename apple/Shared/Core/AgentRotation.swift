// The agent's password rotation (docs/SPEC.md 6.22): an AI agent with a
// browser, through the vulti-mcp helper (an MCP server), changes passwords
// on sites while the vault is unlocked, and Vulti keeps the new ones.
//
// The tools, the access and the rotations are the core's (`agent_tools.rs`):
// it holds them, with their passwords, and says a step at a time what it needs
// of the app. Here is only that: the vault read and changed, the user asked, a
// password made, the access kept over a relaunch. What the agent never gets is
// a password.
#if os(macOS)
import Foundation
import Security

/// A login as the agent sees it: no password.
struct AgentLogin: Sendable, Equatable {
    let id: String
    let site: String
    let username: String
    /// Days since the password last changed.
    let ageDays: Int
    let weak: Bool
    let reused: Bool
    let old: Bool
    let changeUrl: String?
    /// Its 2FA when not a code Vulti holds (SPEC.md 6.28).
    var secondFactor: SecondFactor? = nil
    /// Its label (SPEC.md 6.29), "" when not labelled.
    var label: String = ""
    /// Its notes, for the agent to read before it adds to them (`addNote`).
    var notes: String = ""
}

/// What the app shows the user when the agent asks for access.
struct AgentAsk: Sendable, Identifiable {
    let id = UUID()
    let reason: String
    let logins: [AgentLogin]
    /// Preselected: weak, reused or old.
    let suggested: Set<String>
}

/// The user's answer: these logins, for this long.
struct AgentChoice: Sendable, Equatable {
    let ids: Set<String>
    let minutes: Int
}

/// The question before the first fill of a login on a site it did not have
/// when the user gave the access. It has the names the user knew then: the
/// agent can change a login's. Only the user answers it, in the app.
struct AgentNewSite: Sendable, Equatable, Identifiable {
    let username: String
    let oldSite: String
    let newSite: String
    /// The same question put again is another, and an answer is for one of them.
    let id = UUID()
}

/// A login as it was when the user allowed the agent to use it, and what
/// they said of its sites since. Its password is filled on the sites it had
/// then, and on a new one once the user has said yes to it: the agent, or a
/// page it read, can move a login to any address (vulti_set_site).
struct AgentAllowed: Sendable, Equatable, Codable {
    var site: String
    var username: String
    var sites: Set<String>
    var confirmed: Set<String> = []
    var refused: Set<String> = []
    /// Questions about its sites that the user closed or said no to. Not kept
    /// over a relaunch: what is kept is as it was.
    var asked = 0
    /// The sites it is on as the tools know it (nil: not looked at yet), and
    /// those the user has taken it off since: a tool asks before it goes back
    /// there. Not kept over a relaunch.
    var at: Set<String>?
    var left: Set<String> = []
    /// Changes of its password by an agent. Not kept over a relaunch.
    var changed = 0
    /// The newest entry of its history then, by when it was replaced. Not
    /// kept over a relaunch: looked at again at the next unlock.
    var replaced: UInt64?

    private enum CodingKeys: String, CodingKey { case site, username, sites, confirmed, refused }

    func mayFill(on site: String) -> Bool { !left.contains(site) && (sites.contains(site) || confirmed.contains(site)) }

    /// It is on `now`: what no tool changed in that, the user did.
    /// A yes is for as long as the login is there.
    mutating func look(_ now: Set<String>) {
        let gone = (at ?? sites.union(confirmed)).subtracting(now)
        left = left.subtracting(now).union(gone)
        confirmed.subtract(gone)
        at = now
    }

    /// The user said yes to `site`.
    mutating func confirm(_ site: String) {
        confirmed.insert(site)
        left.remove(site)
    }

    /// Why `on` is asked about.
    func why(_ on: String) -> String {
        left.contains(on) ? "the user has taken this login off \(on) since they gave you access"
            : "this login was on \(site) when the user gave you access"
    }
}

struct AgentFailure: Error, Equatable {
    let message: String
    init(_ message: String) { self.message = message }
}

/// The password the agent asks for. Words: the app's own style. Characters:
/// for sites that limit length or want every kind of character.
struct AgentPasswordStyle: Sendable, Equatable {
    enum Kind: String, Sendable { case words, characters }
    var kind: Kind = .words
    /// Words: 3...10. Characters: 12...64.
    var length: Int?
    var symbols = true

    func generate() throws -> String {
        switch kind {
        case .words:
            var style = defaultPasswordStyle()
            if let length { style.words = UInt8(min(max(length, 3), 10)) }
            style.special = symbols
            return try generatePassword(style: style)
        case .characters:
            return try Self.characters(min(max(length ?? 20, 12), 64), symbols: symbols)
        }
    }

    /// The longest word of the core's list (genpass.rs).
    private static let longestWord = 8

    /// A password in `style` no longer than `max` (a site's limit): in that
    /// style when every password it can make fits, else that many random
    /// characters. Never "make another until one is short enough": that
    /// would pick the short words more often, and the password would be
    /// weaker than its style says.
    static func fitted(_ style: PasswordStyle, max: Int?) throws -> String {
        guard let max else { return try generatePassword(style: style) }
        let limit = Swift.min(Swift.max(max, 8), 64)
        let longest = Int(style.words) * longestWord + (style.digits ? 3 : 0) + (style.special ? 1 : 0)
        return longest <= limit ? try generatePassword(style: style)
            : try characters(limit, symbols: style.special, digits: style.digits)
    }

    static let lower = Array("abcdefghijkmnopqrstuvwxyz")
    static let upper = Array("ABCDEFGHJKLMNPQRSTUVWXYZ")
    static let digits = Array("23456789")
    static let special = Array("!@#$%^&*-_=+?")

    /// Random characters, at least one of each kind asked for.
    static func characters(_ n: Int, symbols: Bool, digits: Bool = true) throws -> String {
        try drawn(n, [lower, upper] + (digits ? [Self.digits] : []) + (symbols ? [special] : []))
    }

    /// `n` characters of `sets`, at least one of each: every such string
    /// equally likely.
    static func drawn(_ n: Int, _ sets: [[Character]]) throws -> String {
        let all = sets.flatMap { $0 }
        while true {
            let chars = try (0..<n).map { _ in all[try uniform(all.count)] }
            if sets.allSatisfy({ set in chars.contains { set.contains($0) } }) { return String(chars) }
        }
    }

    /// 0..<bound from the system's random source, without bias.
    static func uniform(_ bound: Int) throws -> Int {
        let limit = UInt32.max - UInt32.max % UInt32(bound)
        while true {
            var x: UInt32 = 0
            guard SecRandomCopyBytes(kSecRandomDefault, 4, &x) == errSecSuccess else { throw AgentFailure("No randomness") }
            if x < limit { return Int(x % UInt32(bound)) }
        }
    }
}

/// What the extension gets for a page on the login's site.
struct AgentFill: Sendable, Equatable, Redacted {
    let rotation: String
    /// "login" or "change".
    let form: String
    let username: String
    let current: String
    let new: String
    /// The login's one-time code now, for a sign-in form.
    let code: String?

    var json: JSON {
        var out: JSON = ["rotation": rotation, "form": form, "username": username, "current": current, "new": new]
        if let code { out["code"] = code }
        return out
    }
}

/// What the extension says it filled (counts of fields, nothing typed).
struct AgentFillReport: Sendable, Equatable {
    var username = false
    var current = false
    var new = 0
    var code = false
    /// Why nothing was filled, one of `reasons`; nil when something was.
    var reason: String?
    /// What the page did after the filled form was sent, as the extension saw it.
    var after: AgentAfterSubmit?

    /// no_fields: no sign-in or password box to type in. sign_up_form: the
    /// form makes an account. page_moved: the page left the site before the
    /// fill. other_site_frame: the form is in a frame from another site.
    /// box_refused: the box would not keep the value.
    static let reasons: Set<String> = ["no_fields", "sign_up_form", "page_moved", "other_site_frame", "box_refused"]
}

/// The page after the filled form was sent: structure only, no text.
struct AgentAfterSubmit: Sendable, Equatable {
    /// The password box is gone (another page, or the form closed).
    var leftForm = false
    /// The form is still there, or back, with an error marked in it.
    var errorShown = false
    /// The page now asks for a one-time code.
    var asksCode = false
}

/// One call of the agents' at a time: each has a connection of its own, an
/// actor lets the next call in wherever one waits, and an edit saves the
/// whole login as it read it.
private actor Turns {
    private var taken = false
    private var waiting: [CheckedContinuation<Void, Never>] = []

    func take() async {
        if !taken { taken = true; return }
        await withCheckedContinuation { waiting.append($0) }
    }

    func give() {
        if waiting.isEmpty { taken = false } else { waiting.removeFirst().resume() }
    }

    /// A question on the screen holds up nobody: what was read before it is
    /// read again after it.
    nonisolated func aside<T: Sendable>(_ ask: @Sendable () async -> T) async -> T {
        await give()
        let answer = await ask()
        await take()
        return answer
    }
}

actor AgentRotations {
    struct Grant: Sendable, Equatable {
        let ids: Set<String>
        let until: Date
    }

    /// Where the grant is kept so a relaunch (an update) does not end it:
    /// the app's own keychain, which only this app reads or writes.
    static let keptAccount = "agent-grant"

    private struct Kept: Codable {
        let ids: [String]
        let until: Double
        let vault: Data
        /// Entries this grant's agent made.
        var made: [String]? = nil
        /// The logins as the user allowed them; nil from a version that
        /// did not keep them.
        var logins: [String: AgentAllowed]? = nil
    }

    private let session: @Sendable () async -> VaultSession?
    private let approve: @Sendable (AgentAsk) async -> AgentChoice?
    /// Asks whether a login may be filled on a new site (nil: no answer).
    private let confirm: @Sendable (AgentNewSite) async -> Bool?
    private let clock: @Sendable () -> Date
    /// Told when the grant starts or ends (the app's banner).
    private let changed: @Sendable (Grant?) -> Void
    private let keep: SecretStore?
    private let tools: AgentTools
    private let turns: Turns
    private let before: AgentRotationsBefore?

    init(session: @escaping @Sendable () async -> VaultSession?,
         approve: @escaping @Sendable (AgentAsk) async -> AgentChoice?,
         confirm: @escaping @Sendable (AgentNewSite) async -> Bool?,
         clock: @escaping @Sendable () -> Date = { Date() },
         keep: SecretStore? = nil,
         changed: @escaping @Sendable (Grant?) -> Void = { _ in }) {
        self.session = session
        let turns = Turns()
        let approve: @Sendable (AgentAsk) async -> AgentChoice? = { ask in await turns.aside { await approve(ask) } }
        let confirm: @Sendable (AgentNewSite) async -> Bool? = { site in await turns.aside { await confirm(site) } }
        self.turns = turns
        self.approve = approve
        self.confirm = confirm
        self.clock = clock
        self.changed = changed
        self.keep = keep
        tools = AgentTools(version: Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? "?")
        before = RustCore.agent ? nil
            : AgentRotationsBefore(session: session, approve: approve, confirm: confirm, clock: clock, keep: keep,
                                   changed: { g in changed(g.map { Grant(ids: $0.ids, until: $0.until) }) })
        // A grant from before a relaunch carries on at the next unlock of its vault.
        guard RustCore.agent, let data = keep?.get(Self.keptAccount) else { return }
        if let k = try? JSONDecoder().decode(Kept.self, from: data), tools.restore(kept: Self.core(k), now: Self.millis(clock())) {
            _ = tools.takeChanged()
            changed(Self.grant(tools))
        } else {
            keep?.delete(Self.keptAccount)
        }
    }

    var grant: Grant? {
        get async {
            guard let before else { return Self.grant(tools) }
            return await before.grant.map { Grant(ids: $0.ids, until: $0.until) }
        }
    }

    /// The reply to one frame from the agent; empty for a notification (no reply).
    func handleFrame(_ body: Data) async -> Data {
        await turns.take()
        let reply = await answer(body)
        await turns.give()
        return reply
    }

    private func answer(_ body: Data) async -> Data {
        if let before { return await AgentMCPBefore.handleFrame(body, before) }
        guard case .reply(let frame) = await run(tools.frame(body: body)) else { return Data() }
        return frame
    }

    /// From the extension: a page on `host` has a password form. What to fill
    /// in it, if anything.
    func fill(host: String) async -> AgentFill? {
        if let before { return await before.fill(host: host) }
        guard case .fill(let rotation, let change, let username, let current, let new, let code) = await run(tools.fill(host: host)) else { return nil }
        return AgentFill(rotation: rotation, form: change ? "change" : "login", username: username, current: current, new: new, code: code)
    }

    /// From the extension: what it filled.
    func filled(_ id: String, _ report: AgentFillReport) async {
        if let before { return await before.filled(id, report) }
        let after = report.after.map { AgentToolAfter(leftForm: $0.leftForm, errorShown: $0.errorShown, asksCode: $0.asksCode) }
        tools.filled(rotation: id, report: AgentToolReport(username: report.username, current: report.current, new: UInt32(clamping: report.new),
                                                           code: report.code, reason: report.reason, after: after), now: Self.millis(clock()))
    }

    /// The user, or the end of its time, ends the access.
    func end() async {
        if let before { return await before.end() }
        _ = await run(tools.end())
    }

    /// The vault locked: the rotations' passwords go from memory. The access
    /// waits for the next unlock.
    nonisolated func locked() {
        if let before { Task { await before.locked() } } else { tools.locked() }
    }

    /// Takes the core's steps until the call's end, which it returns.
    private func run(_ call: AgentCall) async -> AgentStep {
        var vault: VaultSession?
        var answer = AgentAnswer.done
        // The logins as the core was given them: an edit is saved only over
        // what it was made from.
        var read: [Entry] = []
        while true {
            if case .vault(_, _, let entries, _) = answer { read = entries }
            let step = call.next(answer: answer, now: Self.millis(clock()))
            tell()
            switch step {
            case .read:
                vault = await session()
                answer = .locked
                if let vault { answer = Self.read(vault, await vault.contents) }
            case .ask(let reason, let logins, let suggested):
                let choice = await approve(AgentAsk(reason: reason, logins: logins.map(Self.login), suggested: Set(suggested)))
                answer = .choice(ids: Array(choice?.ids ?? []), minutes: UInt32(clamping: choice?.minutes ?? 0))
            case .confirm(let username, let oldSite, let newSite):
                answer = .confirmed(yes: await confirm(AgentNewSite(username: username, oldSite: oldSite, newSite: newSite)))
            case .newPassword(let characters, let length, let symbols):
                let style = AgentPasswordStyle(kind: characters ? .characters : .words, length: length.map(Int.init), symbols: symbols)
                answer = (try? style.generate()).map { .password(password: $0) } ?? .failed
            case .propose(let entry):
                answer = await Self.changing(vault) { Self.read($0, try await $0.propose(entry)) }
            case .save(let entry):
                let was = read.first { $0.id == entry.id }
                answer = await Self.changing(vault) { try await $0.save(entry, over: was); return .done }
            case .resolve(let record, let keepFor):
                answer = await Self.changing(vault) { v in
                    if let p = await v.contents.pending.first(where: { $0.record == record }) {
                        try await v.resolve(p, keepFor.map { .update(entryId: $0) } ?? .reject)
                    }
                    return .done
                }
            case .reply, .fill, .noFill, .done:
                return step
            }
        }
    }

    private static func changing(_ vault: VaultSession?, _ change: (VaultSession) async throws -> AgentAnswer) async -> AgentAnswer {
        guard let vault else { return .locked }
        do {
            return try await change(vault)
        } catch is ChangedMeanwhile {
            // As it is now: the core tells the agent that nothing was saved.
            return read(vault, await vault.contents)
        } catch {
            return .failed
        }
    }

    private static func read(_ s: VaultSession, _ c: VaultContents) -> AgentAnswer {
        .vault(session: s.unlock, vault: s.stored.vaultPublicKey, entries: c.entries, pending: c.pending)
    }

    private static func login(_ l: AgentToolLogin) -> AgentLogin {
        AgentLogin(id: l.id, site: l.site, username: l.username, ageDays: Int(l.ageDays), weak: l.weak, reused: l.reused, old: l.old,
                   changeUrl: l.startUrl, secondFactor: l.secondFactor, label: l.label, notes: l.notes)
    }

    /// The banner, and the access kept, when it changed.
    private func tell() {
        guard tools.takeChanged() else { return }
        if let k = tools.kept(), let data = try? JSONEncoder().encode(Self.kept(k)) {
            try? keep?.set(Self.keptAccount, data)
        } else {
            keep?.delete(Self.keptAccount)
        }
        changed(Self.grant(tools))
    }

    private static func grant(_ tools: AgentTools) -> Grant? {
        tools.access().map { Grant(ids: Set($0.ids), until: Date(timeIntervalSince1970: Double($0.until) / 1000)) }
    }

    /// Unix milliseconds.
    private static func millis(_ d: Date) -> UInt64 {
        UInt64(max(0, (d.timeIntervalSince1970 * 1000).rounded(.down)))
    }

    private static func kept(_ k: AgentToolKept) -> Kept {
        let logins = k.logins.map {
            ($0.id, AgentAllowed(site: $0.site, username: $0.username, sites: Set($0.sites), confirmed: Set($0.confirmed), refused: Set($0.refused)))
        }
        return Kept(ids: k.logins.map(\.id).sorted(), until: Double(k.until) / 1000, vault: k.vault, made: k.made,
                    logins: Dictionary(logins, uniquingKeysWith: { a, _ in a }))
    }

    private static func core(_ k: Kept) -> AgentToolKept {
        let logins = (k.logins ?? [:]).map { id, a in
            AgentToolKeptLogin(id: id, site: a.site, username: a.username, sites: a.sites.sorted(), confirmed: a.confirmed.sorted(), refused: a.refused.sorted())
        }
        return AgentToolKept(until: millis(Date(timeIntervalSince1970: k.until)), vault: k.vault, made: k.made ?? [], logins: logins)
    }
}
#endif
