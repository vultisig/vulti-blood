// The agent's password rotation as it was before the core (Rust) had it: what a
// build without VULTI_RUST runs, and what the core's is compared with. The flow
// is told in docs/SPEC.md 6.22.
#if os(macOS)
import Foundation

/// The longest line an agent may add to a login's notes.
let agentNoteLineMax = 500
/// The longest secure note an agent may add.
let agentNoteMax = 20_000

extension AgentLogin {
    var json: JSON {
        var out: JSON = ["login_id": id, "site": site, "username": username, "password_age_days": ageDays,
                         "weak": weak, "reused": reused, "old": old]
        if let changeUrl { out["start_url"] = changeUrl }
        if let f = secondFactor { out["second_factor"] = f.method; out["second_factor_detail"] = f.detail }
        out["label"] = label
        out["notes"] = notes
        return out
    }

    var problems: Int { (weak ? 1 : 0) + (reused ? 1 : 0) + (old ? 1 : 0) }

    /// Worst first: most problems, then weak before reused before old, then the oldest password.
    static func weakestFirst(_ a: AgentLogin, _ b: AgentLogin) -> Bool {
        func key(_ l: AgentLogin) -> (Int, Int, Int, Int, Int) {
            (-l.problems, l.weak ? 0 : 1, l.reused ? 0 : 1, l.old ? 0 : 1, -l.ageDays)
        }
        let (ka, kb) = (key(a), key(b))
        if ka != kb { return ka < kb }
        return (a.site, a.username, a.id) < (b.site, b.username, b.id)
    }
}

extension AgentFillReport {
    var json: JSON {
        var out: JSON = ["username": username, "current_password": current, "new_password_fields": new, "code": code]
        if let reason { out["reason"] = reason }
        if let after { out["after_submit"] = after.json }
        return out
    }
}

extension AgentAfterSubmit {
    var json: JSON { ["left_form": leftForm, "error_shown": errorShown, "asks_code": asksCode] }
}

actor AgentRotationsBefore {
    enum State: String, Sendable { case started, armed, filled, committed, aborted, done }

    struct Rotation: Sendable, Redacted {
        let id: String
        let entryId: String
        let host: String
        let username: String
        /// Empty once it is over, or the vault has locked.
        var current: String
        var new: String
        /// The pending save's record (`PendingSave.record`).
        let record: String
        var state: State = .started
        var form = "change"
        var armedUntil: Date?
        var report: AgentFillReport?
        /// Hosts of pages that asked for a fill while this was armed and
        /// were not this login's site (a sign-in the site keeps elsewhere).
        var askedFrom: [String] = []
        /// Sites of the login's that asked and that the user has yet to allow.
        var needs: [String] = []
        var startedAt = Date.distantPast
        var open: Bool { state == .started || state == .armed || state == .filled }
        /// Its new password went into a site's change form: the site may
        /// have it now. Until then the site still has the old one. Kept
        /// across later arms (a sign-in to check the new password).
        var changeFilled = false
        /// Fills given to the browser that it has not said anything of yet:
        /// the page may have the new password.
        var unreported = 0
        /// Aborted after its change form had the new password: the pending
        /// save stays in Review for the user (the site may have it).
        var keptForReview = false
        /// A sign-in check (vulti_check_signin): one login fill with a
        /// password Vulti holds, no new password, nothing to commit. Done
        /// once a password went in.
        var check = false
        /// Holds the login: no other change to it while open.
        var holds: Bool { open && !check }
        /// Whether the site may have the new password.
        var siteMayHaveIt: Bool { changeFilled || unreported > 0 }

        /// Ended for good: no form gets its passwords any more, and nothing
        /// is settled with them.
        mutating func over(_ state: State) {
            self.state = state
            armedUntil = nil
            current = ""
            new = ""
        }
    }

    struct Grant: Sendable {
        var logins: [String: AgentAllowed]
        var ids: Set<String> { Set(logins.keys) }
        let until: Date
        /// The vault it was given for (its public key): another vault
        /// unlocked ends it.
        let vault: Data
        /// The unlock it is working in; a lock pauses it, and the next
        /// unlock of the same vault takes it on.
        var session: ObjectIdentifier
        /// Another number for each access given.
        var number = 0
    }

    static let armSeconds: TimeInterval = 120
    static let maxMinutes = 10080
    /// After this many questions about one login's sites with no yes, it is
    /// not asked about again in that access.
    static let mostAsked = 3
    /// An agent changes one login's password this many times in one access:
    /// each change moves the earlier ones on in its history, which is not
    /// endless.
    static let mostChanges = 3
    /// An agent gives one login another username this many times in one access.
    static let mostNames = 3
    /// How many earlier passwords a login keeps (`PASSWORD_HISTORY`, vault.rs).
    static let history = 10
    private static let changedEnough = "This login's password was changed \(mostChanges) times in this access already, the most there can be: each change moves the earlier ones on in its history, which is not endless. A new password that waits stays in Review, where the user can settle it. Tell them which login. If it needs another change, ask for access again."
    private static let historyFull = "This login has had so many passwords since the user gave you access that one more would push one of them out of its history, and it may be the one the site has. (After a lock Vulti cannot tell them from earlier ones, and refuses too.) A new password that waits stays in Review, where the user can settle it. Tell them which login. If it needs another change, ask for access again."
    private static let nameTaken = "Another login you have access to has this username on this site already. With both the same, Vulti can take one for a copy of the other and delete it, so nothing is changed. Tell the user which two."
    private static let codeWaits = "An edit that waits in Review holds a 2FA setup key for this login, and the site may have it. With another site or username Vulti would not know which login it is for, and of two such keys it would drop one. Keep it with vulti_settle_pending if it is the only one and the login has no code; if not, only the user can settle it, in Vulti. Tell them which login, and call this again after that."
    private static let notDone = "Vulti does not make this change to the login, and nothing is changed. It does not say more: it can be one of several reasons, such as how often you have tried. Tell the user what you wanted to change, and go on without it."
    private static let newWaits = "An agent's new password for this login waits in Review, and the site may have taken it. With another site or username Vulti would not know which login it is for, and would drop it. If the site showed that it took it, keep it with vulti_settle_pending; if not, only the user can settle it, in Vulti. Tell them which login, and call this again after that."
    private static let historyYours = "You have changed this login's password so often since the user last did that one more would push theirs out of its history, and it may be the one the site has. A new password that waits stays in Review, where the user can settle it. Tell them which login: only they can change it now. Once they have, ask for access again."

    private let session: @Sendable () async -> VaultSession?
    private let approve: @Sendable (AgentAsk) async -> AgentChoice?
    /// Asks whether a login may be filled on a new site (nil: no answer).
    private let confirm: @Sendable (AgentNewSite) async -> Bool?
    private let clock: @Sendable () -> Date
    /// Told when the grant starts or ends (the app's banner).
    private let changed: @Sendable (Grant?) -> Void
    private(set) var grant: Grant?
    private var rotations: [String: Rotation] = [:]
    /// Entries this grant's agent made: it may retire them (a mistake).
    private var made: Set<String> = []
    /// Logins an agent moved to another site, as the user had them: a later
    /// access does not take the new site for one of theirs.
    private var moved: [String: AgentAllowed] = [:]
    /// Usernames an agent gave, by login, for as long as it has them: the
    /// user's own, and the agent's. A later access goes by the user's.
    private var named: [String: (users: String, given: String)] = [:]
    /// Pending saves that hold a rotation's new password, and the login each
    /// was made for. They outlive the rotation (a lock, the end of the
    /// access), so that no other login can be made to look like theirs.
    private(set) var madeFor: [String: String] = [:]
    /// The passwords in each allowed login's history when the user gave the
    /// access, or the first of those since they set its password: an agent's
    /// change pushes out no other. Not there after a lock.
    private var past: [String: Set<String>] = [:]
    /// How many passwords agents gave a login since the user last did, over
    /// several accesses, and the last of them: with another one there, the
    /// user has set theirs. That one is gone after a lock or the end of the
    /// access, as a rotation's passwords are; then it is the one the login has
    /// at the next look.
    private var changedBy: [String: ByAgents] = [:]

    /// `dates`: those of its history when `last` was last seen there.
    private struct ByAgents {
        var count: Int
        var last: String?
        var dates: [UInt64]?

        /// Whether `e` was given another password since, and nothing else
        /// happened to it: those dates are there under new ones. Not when they
        /// are in another way, as after a merge, which can come of an agent's
        /// password too. They tell only whether it is the same list as before.
        func setSince(_ e: Entry) -> Bool {
            guard let was = dates else { return false }
            let now = AgentRotationsBefore.dates(of: e)
            // With two of one second there is no telling which are new.
            guard now.count > 1, Set(now).count == now.count else { return false }
            return (1..<now.count).contains { new in
                now.count == min(AgentRotationsBefore.history, was.count + new) && was.starts(with: now[new...])
            }
        }
    }

    private static func dates(of e: Entry) -> [UInt64] { e.passwordHistory.map(\.replacedAt) }
    /// The user is being asked: one question on the screen at a time.
    private var asking = false
    /// How often the vault locked. A lock wipes the passwords here, and none a
    /// call has read before it is remembered after it.
    private var locks = 0
    /// A tool is moving a login: where it is, is not yet what the tools know.
    private var moving = false
    /// How many accesses were given.
    private var given = 0

    init(session: @escaping @Sendable () async -> VaultSession?,
         approve: @escaping @Sendable (AgentAsk) async -> AgentChoice?,
         confirm: @escaping @Sendable (AgentNewSite) async -> Bool?,
         clock: @escaping @Sendable () -> Date = { Date() },
         changed: @escaping @Sendable (Grant?) -> Void = { _ in }) {
        self.session = session
        self.approve = approve
        self.confirm = confirm
        self.clock = clock
        self.changed = changed
    }

    // MARK: grant

    /// Asks the user, in the app, which logins the agent may change.
    func requestAccess(reason: String) async throws -> (logins: [AgentLogin], until: Date) {
        guard let s = await session() else { throw AgentFailure(Self.lockedText) }
        let entries = await s.contents.entries
        let all = Self.logins(entries, now: clock(), known: known(entries))
        guard !all.isEmpty else { throw AgentFailure("This vault has no logins with a password.") }
        let suggested = Set(all.filter { $0.weak || $0.reused || $0.old }.map(\.id))
        let ask = AgentAsk(reason: String(reason.prefix(500)), logins: all, suggested: suggested)
        guard !asking else { throw AgentFailure("The user did not allow it.") }
        asking = true
        let answer = await approve(ask)
        asking = false
        guard let choice = answer, !choice.ids.isEmpty else {
            throw AgentFailure("The user did not allow it.")
        }
        // The vault may have locked while the user looked.
        let seen = locks
        guard let now = await session(), now === s else { throw AgentFailure(Self.lockedText) }
        let after = await s.contents.entries
        try stillUnlocked(seen)
        let minutes = min(max(choice.minutes, 1), Self.maxMinutes)
        let picked = choice.ids.intersection(all.map(\.id))
        // As the user saw them: before the question, not after it.
        keepPast(entries.filter { picked.contains($0.id) }, after)
        var logins: [String: AgentAllowed] = [:]
        for e in entries where picked.contains(e.id) { logins[e.id] = allow(e, after: after.first { $0.id == e.id && !$0.deleted }) }
        // The rotations of the logins picked again go on. The others end, and
        // so do those from before a lock.
        let sameUnlock = grant?.session == ObjectIdentifier(s)
        let over = rotations.values.filter { !sameUnlock || !picked.contains($0.entryId) }
        for r in over { rotations[r.id] = nil }
        let g = Grant(logins: logins, until: clock().addingTimeInterval(Double(minutes * 60)),
                      vault: s.stored.vaultPublicKey, session: ObjectIdentifier(s), number: given + 1)
        given = g.number
        grant = g
        made = []
        changed(g)
        for r in over where r.open && !r.siteMayHaveIt { await throwAway(r.record, in: s) }
        return (all.filter { g.ids.contains($0.id) }, g.until)
    }

    /// Ends the grant. An open rotation whose new password never went into
    /// a change form is discarded (the site still has the old one); one
    /// that did stays a pending save for the user.
    func end() async {
        guard grant != nil || !rotations.isEmpty else { return }
        let s = await session()
        // Nothing waits from here until all is ended: a page that asks while
        // the saves are thrown away gets nothing.
        let away = endUnfilled()
        grant = nil
        rotations = [:]
        made = []
        forgetPasswords()
        changed(nil)
        if let s { for record in away { await throwAway(record, in: s) } }
    }

    /// The vault locked: the rotations let go of their passwords. What has to
    /// be thrown away is, at the next unlock, which ends them all; one that
    /// came before this could run has nothing here left to let go of.
    func locked() async {
        locks += 1
        let unlock = grant?.session
        guard await session() == nil, grant?.session == unlock else { return }
        for id in rotations.keys {
            rotations[id]?.current = ""
            rotations[id]?.new = ""
        }
        forgetPasswords()
    }

    private static func alternateSites(_ e: Entry) -> Set<String> {
        Set(e.altHosts.compactMap { try? normalizeHost(host: $0) })
    }

    /// The sites a login is filled on: its own, and its alternate sites.
    private static func sites(of e: Entry) -> Set<String> {
        alternateSites(e).union(Sites.ofLogin(e.host).map { [$0] } ?? [])
    }

    /// Changes what is known of an allowed login, while this access holds.
    private func update(_ login: String, _ change: (inout AgentAllowed) -> Void) {
        guard var a = grant?.logins[login] else { return }
        change(&a)
        grant?.logins[login] = a
    }

    /// Login `e` is on the site the user had it on: no agent has moved it any
    /// more.
    private func atHome(_ e: Entry) {
        if moved[e.id]?.site == e.host { moved[e.id] = nil }
    }

    /// The logins as they are now, but while a tool moves one.
    private func look(_ entries: [Entry]) {
        guard !moving, let logins = grant?.logins else { return }
        for e in entries where !e.deleted {
            let now = Self.sites(of: e)
            if let a = logins[e.id], a.at != now { update(e.id) { $0.look(now) } }
            // Back where the user had it: what they do from there is theirs.
            if logins[e.id] != nil { atHome(e) }
        }
    }

    /// The logins as the user had them, before an agent changed any.
    private func known(_ entries: [Entry]) -> [String: AgentAllowed] {
        var out: [String: AgentAllowed] = [:]
        for e in entries { if let users = usersName(e) { out[e.id] = AgentAllowed(site: e.host, username: users, sites: []) } }
        return out.merging(moved) { _, now in now }.merging(grant?.logins ?? [:]) { _, now in now }
    }

    /// The user's name for `e`, if the one it has is an agent's.
    private func usersName(_ e: Entry) -> String? {
        guard let n = named[e.id], n.given == e.username else { return nil }
        return n.users
    }

    /// An agent changed login `id`'s name from `was` to `given`.
    private func name(_ id: String, was: String, given: String) {
        let users: String
        if let n = named[id], n.given == was { users = n.users } else { users = was }
        setName(id, users: users, given: given)
    }

    /// Login `id` is `given` by an agent, and was the user's `users`.
    private func setName(_ id: String, users: String, given: String) {
        named[id] = users == given ? nil : (users, given)
    }

    /// The agent changes where the login is: how the user had it is kept.
    private func remember(_ login: String) {
        if moved[login] == nil { moved[login] = grant?.logins[login] }
    }

    /// Whether `e` is where the user had it.
    private static func had(_ a: AgentAllowed, _ e: Entry) -> Bool {
        e.host == a.site || Sites.ofLogin(e.host).map(a.sites.contains) == true
    }

    /// `e` as the user allows it now, `after` it as it is once they have
    /// answered: an agent can move it while they read.
    private func allow(_ e: Entry, after: Entry?) -> AgentAllowed {
        let users = usersName(e)
        if users == nil { named[e.id] = nil }
        if let before = moved[e.id], !Self.had(before, e) || after.map({ Self.had(before, $0) }) == false {
            return AgentAllowed(site: before.site, username: before.username, sites: before.sites,
                                known: before.known.union(Self.alternateSites(e)), at: Self.sites(of: e))
        }
        moved[e.id] = nil
        // Not its alternate sites: any program could add one in a released
        // version, and the vault does not say who did.
        return AgentAllowed(site: e.host, username: users ?? e.username, sites: Set([Sites.ofLogin(e.host)].compactMap { $0 }),
                            known: Self.sites(of: e), at: Self.sites(of: e))
    }

    /// The password that leaves `e`'s history when it is given `new` (nil: one
    /// it never had). Said by the passwords themselves: a merge dates and
    /// sorts the history anew.
    private static func pushedOut(_ e: Entry, _ new: String?) -> String? {
        var kept: [String] = []
        for p in [e.password] + e.passwordHistory.map(\.password) where !p.isEmpty && p != new && !kept.contains(p) { kept.append(p) }
        return kept.count > history ? kept[history] : nil
    }

    /// An agent gives login `id` the password `new`: counted before the wait,
    /// so that no other call takes the same place. What there was, for `undo`.
    private func passwordChanges(_ id: String, _ new: String) -> String? {
        let was = changedBy[id]
        changedBy[id] = ByAgents(count: (was?.count ?? 0) + 1, last: new, dates: nil)
        update(id) { $0.changed += 1 }
        return was?.last
    }

    /// It was not saved.
    private func undo(_ id: String, _ was: String?) {
        update(id) { $0.changed -= 1 }
        guard let c = changedBy[id] else { return }
        // Not back after a lock.
        changedBy[id] = c.count > 1 ? ByAgents(count: c.count - 1, last: c.last == nil ? nil : was, dates: nil) : nil
    }

    /// How login `id`'s history looks with the agent's password in it. Not
    /// after a lock.
    private func seenChanged(_ id: String, _ entries: [Entry]) {
        guard let last = changedBy[id]?.last, let e = entries.first(where: { $0.id == id && $0.password == last }) else { return }
        changedBy[id]?.dates = Self.dates(of: e)
    }

    /// How many passwords agents have given `e`, as it is now, since the user
    /// last did.
    private func byAgents(_ e: Entry) -> Int {
        guard let c = changedBy[e.id] else { return 0 }
        if c.last.map({ $0 != e.password }) ?? c.setSince(e) { changedBy[e.id] = nil; return 0 }
        changedBy[e.id] = ByAgents(count: c.count, last: e.password, dates: Self.dates(of: e))
        return c.count
    }

    /// A new access to these logins, as the user saw them and as they are now.
    private func keepPast(_ seen: [Entry], _ now: [Entry]) {
        var next: [String: Set<String>] = [:]
        for e in seen {
            let agents = byAgents(now.first { $0.id == e.id && !$0.deleted } ?? e) > 0
            next[e.id] = (agents ? past[e.id] : nil) ?? Set(e.passwordHistory.map(\.password))
        }
        past = next
        for id in changedBy.keys where next[id] == nil { changedBy[id]?.last = nil }
    }

    /// No password is kept that no page is to get.
    private func forgetPasswords() {
        past = [:]
        for id in changedBy.keys { changedBy[id]?.last = nil }
    }

    /// Whether an agent may change `e`'s password once more in this access.
    /// Its history is all there is of the password the site has, if it took
    /// none of the new ones; and it may have taken any of them.
    private func stillUnlocked(_ seen: Int) throws {
        guard locks == seen else { throw AgentFailure(Self.lockedText) }
    }

    private func mayChange(_ e: Entry, _ new: String?, _ seen: Int) throws {
        try stillUnlocked(seen)
        guard let a = grant?.logins[e.id] else { throw AgentFailure("That login is not one the user allowed.") }
        guard a.changed < Self.mostChanges else { throw AgentFailure(Self.changedEnough) }
        guard byAgents(e) < Self.history else { throw AgentFailure(Self.historyYours) }
        if let out = Self.pushedOut(e, new), past[e.id]?.contains(out) != true { throw AgentFailure(Self.historyFull) }
    }

    /// The new entry is there and the login is as it was: called again as if
    /// nothing had been done, the tool would make a second one.
    private static func halfDone(_ made: String) -> AgentFailure {
        AgentFailure("Half done: the new entry was saved (entry_id \(made)), but then the login could not be changed (it was changed meanwhile, or Vulti locked) and still holds the same. Retire the new entry with vulti_retire (entry_id), then call this again.")
    }

    private static func askedEnough(_ a: AgentAllowed, on site: String) -> AgentFailure {
        AgentFailure("The user was asked \(mostAsked) times whether this login may be filled on a new site, and has not allowed it: \(a.why(site)). They are not asked about it again in this access, for \(site) or another. Tell them, and leave it.")
    }

    private static func notAllowed(_ a: AgentAllowed, on site: String) -> AgentFailure {
        AgentFailure("The user did not allow this login to be filled on \(site): \(a.why(site)). They are not asked again in this access. Tell them, and leave it.")
    }

    /// The sites of a login whose pages asked while it was armed, and got
    /// nothing because the user has yet to allow them.
    private func newSitesAsked(_ e: Entry) -> [String] {
        let asked = Set(rotations.values.filter { $0.entryId == e.id }.flatMap(\.needs))
        return Self.sites(of: e).intersection(asked).sorted()
    }

    /// Asks the user whether `login` may be on `site`: the access it was asked
    /// in, and their answer. nil: they allowed it already. Throws when they
    /// said no, or were asked often enough.
    private func askAbout(_ login: String, _ site: String, host: String) async throws -> (Grant, Bool?)? {
        guard let g = grant, let a = g.logins[login] else { throw AgentFailure("That login is not one the user allowed.") }
        if a.mayFill(on: site) { return nil }
        if a.refused.contains(site) { throw Self.notAllowed(a, on: site) }
        if a.asked >= Self.mostAsked { throw Self.askedEnough(a, on: site) }
        // Another question is on the screen: this one is not put, nor counted.
        guard !asking else { return (g, nil) }
        asking = true
        let answer = await confirm(AgentNewSite(username: a.username, oldSite: a.left.contains(site) ? host : a.site, newSite: site))
        asking = false
        // Closing a question is an answer in the end: an agent that asks until
        // it gets the one it wants, for the same site or another, is not let to.
        if answer != true, grant?.number == g.number { update(login) { $0.asked += 1 } }
        return (g, answer)
    }

    /// Whether an agent may choose this username for `e`. Which others its site
    /// has is not for it to find out by trying one after the other.
    private func mayName(_ s: VaultSession, _ e: Entry, _ username: String) async throws {
        try await noneWaits(s, e, host: e.host, username: username)
        guard username != e.username else { return }
        guard (grant?.logins[e.id]?.names ?? 0) < Self.mostNames else { throw AgentFailure(Self.notDone) }
        update(e.id) { $0.names += 1 }
        try await notTaken(s, e, host: e.host, username: username)
    }

    /// Whether `e` may get this site and username: its new password that an
    /// agent made is found by those it has, and dropped when no login has them.
    /// So is an edit with a 2FA setup key: of two with no login one key is
    /// left. `but`: not the edit that is being kept.
    private func noneWaits(_ s: VaultSession, _ e: Entry, host: String, username: String, but: String? = nil) async throws {
        guard host != e.host || username != e.username else { return }
        let waiting = await s.contents.pending
        if waiting.contains(where: { $0.agentChange && ($0.matches.contains(e.id) || madeFor[$0.record] == e.id) }) {
            throw AgentFailure(Self.newWaits)
        }
        if waiting.contains(where: { $0.changes.contains("totp") && $0.record != but && $0.matches.contains(e.id) }) {
            throw AgentFailure(Self.codeWaits)
        }
    }

    /// Whether no other login has this site and username: of two with the same
    /// ones the engine can take one for a copy of the other, and delete it. One
    /// that is not in the access is not told of.
    private func notTaken(_ s: VaultSession, _ e: Entry, host: String, username: String) async throws {
        guard let site = Sites.ofLogin(host) else { return }
        func has(_ x: Entry) -> Bool { x.username == username && Sites.ofLogin(x.host) == site }
        let same = await s.contents.entries.filter {
            $0.id != e.id && !$0.deleted && $0.item == nil && $0.file == nil && $0.passkey == nil && has($0)
        }
        guard !has(e), !same.isEmpty else { return }
        let ids = grant?.ids ?? []
        throw AgentFailure(same.allSatisfy { ids.contains($0.id) } ? Self.nameTaken : Self.notDone)
    }

    /// Before a tool moves login `e` to `site`, which it is not on: asks the
    /// user, unless it is one of its own. The user's Get and AutoFill go where
    /// the login goes. The login as it is after the answer.
    private func confirmMove(_ e: Entry, to site: String) async throws -> (VaultSession, Entry) {
        guard let (g, answer) = try await askAbout(e.id, site, host: e.host) else { return try await allowedLogin(e.id) }
        // The question can have taken minutes.
        let now = try await allowedLogin(e.id)
        guard grant?.number == g.number, now.1.host == e.host, let a = grant?.logins[e.id] else {
            throw AgentFailure("The access or the login changed while the user was asked. Ask again.")
        }
        switch answer {
        case true?:
            update(e.id) { $0.confirm(site) }
        case false?:
            update(e.id) { $0.refused.insert(site) }
            throw Self.notAllowed(a, on: site)
        case nil:
            if a.asked >= Self.mostAsked { throw Self.askedEnough(a, on: site) }
            throw AgentFailure("Nothing is moved yet: \(a.why(site)). Only the user can allow it on \(site), in the Vulti app, and they have not. Ask them, then call this again.")
        }
        return now
    }

    /// Whether the password of `login` may go to `host`'s site: asks the
    /// user about it if it is new, and about those of its alternate sites
    /// that `asked`. The question can take minutes: true if there was one,
    /// and everything read before it is to be read again.
    private func confirmSites(_ login: String, host: String, asked: [String]) async throws -> Bool {
        var answered = false
        let own = Sites.ofLogin(host)
        for site in (own.map { [$0] } ?? []) + asked.filter({ $0 != own }) {
            let put: (Grant, Bool?)?
            do { put = try await askAbout(login, site, host: host) } catch {
                if site == own { throw error }
                continue
            }
            guard let (g, answer) = put, let a = g.logins[login] else { continue }
            answered = true
            // The access may have ended meanwhile, and the login moved.
            let (s, _) = try await granted()
            let there = await s.contents.entries.contains { $0.id == login && !$0.deleted && Self.sites(of: $0).contains(site) }
            guard grant?.number == g.number, there else {
                throw AgentFailure("The access or the login changed while the user was asked. Ask again.")
            }
            switch answer {
            case true?:
                if site == own { moved[login] = nil }
                update(login) { $0.confirm(site) }
            case false?:
                update(login) { $0.refused.insert(site) }
                if site == own { throw Self.notAllowed(a, on: site) }
            case nil:
                if site == own {
                    if let now = grant?.logins[login], now.asked >= Self.mostAsked { throw Self.askedEnough(now, on: site) }
                    throw AgentFailure("Nothing is filled yet: this login was on \(a.site) when the user gave you access, and is on \(site) now. Only the user can allow its password on a new site, in the Vulti app, and they have not. Ask them, then call this again.")
                }
            }
        }
        return answered
    }

    /// The session, while the grant holds.
    private func granted() async throws -> (VaultSession, Grant) {
        guard let asked = grant else { throw AgentFailure("No access yet: call vulti_request_access first.") }
        guard clock() < asked.until else { await end(); throw AgentFailure("Access ended: its time ran out. Ask again.") }
        // Locked: the grant waits for the next unlock.
        guard let s = await session() else { throw AgentFailure(Self.lockedText) }
        let entries = await s.contents.entries
        // As it is after the waits, and nothing waits from here until the
        // rotations from before the lock are ended: another call can have
        // taken the grant on meanwhile (a page's question runs beside a
        // tool), and begun a rotation that is not one of those.
        guard var g = grant else { throw AgentFailure("No access yet: call vulti_request_access first.") }
        if ObjectIdentifier(s) != g.session {
            guard s.stored.vaultPublicKey == g.vault else {
                await end()
                throw AgentFailure("Access ended: another vault is open. Ask again.")
            }
            // Unlocked again: rotations begun before the lock end; those
            // that filled a change form stay pending saves for the user.
            g.session = ObjectIdentifier(s)
            grant = g
            let away = endUnfilled()
            rotations = [:]
            for record in away { await throwAway(record, in: s) }
        }
        tidyChecks()
        look(entries)
        g = grant ?? g
        // A rotation left with no change form filled (its agent stopped):
        // its new password goes, so no one keeps it by mistake.
        for record in endUnfilled(startedBefore: clock().addingTimeInterval(-Self.abandonSeconds)) { await throwAway(record, in: s) }
        return (s, g)
    }

    /// An open rotation with no change form filled for this long is dropped.
    static let abandonSeconds: TimeInterval = 15 * 60

    /// Ends `login`'s sign-in checks. Of those that are over, the last one
    /// alone is kept, for its status.
    private func endChecks(_ login: String) {
        let checks = rotations.values.filter { $0.check && $0.entryId == login }
            .sorted { ($0.open ? 1 : 0, $0.startedAt) < ($1.open ? 1 : 0, $1.startedAt) }
        for r in checks.dropLast() { rotations[r.id] = nil }
        if let last = checks.last, last.open { rotations[last.id]?.over(.aborted) }
    }

    /// The checks whose time ran out let go of their password.
    private func tidyChecks() {
        let now = clock()
        for (id, r) in rotations where r.check && (r.armedUntil ?? .distantPast) <= now { rotations[id]?.current = "" }
    }

    /// Ends the open rotations (begun before `startedBefore`) whose new
    /// password no form got, and gives their pending saves, to be thrown away
    /// after: a page that asks meanwhile gets nothing.
    private func endUnfilled(startedBefore: Date = .distantFuture) -> [String] {
        var gone: [String] = []
        for (id, r) in rotations where r.open && !r.siteMayHaveIt && r.startedAt < startedBefore {
            rotations[id]?.over(.aborted)
            gone.append(r.record)
        }
        return gone
    }

    /// Saves `e`, made from `read`, unless the login has changed since.
    private func save(_ e: Entry, over read: Entry, in s: VaultSession) async throws {
        do { try await s.save(e, over: read) } catch is ChangedMeanwhile { throw AgentFailure(Self.meanwhileText) }
    }

    private func throwAway(_ record: String, in s: VaultSession) async {
        guard let p = await s.contents.pending.first(where: { $0.record == record }) else { return }
        // One that cannot be now stays in Review, for the user.
        guard (try? await s.resolve(p, .reject)) != nil else { return }
        madeFor[record] = nil
    }

    static let meanwhileText = "The vault was changed meanwhile, so this change was not made. Call this again."
    static let lockedText = "Vulti is locked. The user needs to unlock it (with a second device) first."

    func logins() async throws -> [AgentLogin] {
        let (s, g) = try await granted()
        let entries = await s.contents.entries
        return Self.logins(entries, now: clock(), known: known(entries)).filter { g.ids.contains($0.id) }
    }

    /// Logins with a site and a password: not files, items, notes, codes alone
    /// or passkeys. A password with a word of the login's own site or username
    /// in it is weaker, and the agent can change both: scored with those it
    /// chose, `weak` would tell it what is in the password. So one the user
    /// allowed is scored with the names they had for it (`known`).
    static func logins(_ entries: [Entry], now: Date, known: [String: AgentAllowed] = [:]) -> [AgentLogin] {
        let live = entries.filter { $0.isLive && $0.file == nil && $0.item == nil && $0.passkey == nil
            && !$0.host.isEmpty && !$0.password.isEmpty }
        let t = UInt64(now.timeIntervalSince1970)
        let scored = live.map { e in
            guard let a = known[e.id] else { return e }
            var e = e
            e.host = a.site
            e.username = a.username
            return e
        }
        let health = Dictionary(passwordHealth(entries: scored, now: t, ranges: [:]).logins.map { ($0.id, $0) },
                                uniquingKeysWith: { a, _ in a })
        return live.map { e in
            let h = health[e.id]
            return AgentLogin(id: e.id, site: e.host, username: e.username,
                              ageDays: Int((t > e.updatedAt ? t - e.updatedAt : 0) / 86_400),
                              weak: h?.weak != nil, reused: (h?.reused ?? 0) > 1, old: h?.old ?? false,
                              changeUrl: EntryList.agentPage(e), secondFactor: e.secondFactor, label: e.label,
                              notes: e.notes, alternateSites: e.altHosts)
        }.sorted { ($0.site, $0.username, $0.id) < ($1.site, $1.username, $1.id) }
    }

    /// The 2FA a site uses when it is not a code Vulti holds (SPEC.md 6.28):
    /// set on an allowed login; an empty method clears it.
    func setSecondFactor(loginId: String, method: String, detail: String) async throws -> JSON {
        let (s, g) = try await granted()
        guard g.ids.contains(loginId) else { throw AgentFailure("That login is not one the user allowed.") }
        guard var e = await s.contents.entries.first(where: { $0.id == loginId && !$0.deleted }) else {
            throw AgentFailure("No such login.")
        }
        let read = e
        if method.isEmpty {
            e.secondFactor = nil
        } else {
            guard secondFactorMethods().contains(method) else {
                throw AgentFailure("second_factor is one of " + secondFactorMethods().joined(separator: ", "))
            }
            e.secondFactor = SecondFactor(method: method, detail: detail.trimmingCharacters(in: .whitespaces))
        }
        e.updatedAt = max(UInt64(clock().timeIntervalSince1970), e.updatedAt + 1)
        try await save(e, over: read, in: s)
        var out: JSON = ["login_id": loginId]
        if let f = e.secondFactor { out["second_factor"] = f.method; out["second_factor_detail"] = f.detail }
        return out
    }

    /// Label an allowed login (SPEC.md 6.29): a built-in label or one of the
    /// user's own (`cleanLabel`), or "" to clear it.
    func setLabel(loginId: String, label: String) async throws -> JSON {
        let (s, g) = try await granted()
        guard g.ids.contains(loginId) else { throw AgentFailure("That login is not one the user allowed.") }
        guard let label = cleanLabel(text: label) else {
            throw AgentFailure("label is one of " + loginLabels().joined(separator: ", ") + ", one of the user's own (24 characters at most), or empty to clear it")
        }
        guard var e = await s.contents.entries.first(where: { $0.id == loginId && !$0.deleted }) else {
            throw AgentFailure("No such login.")
        }
        let read = e
        if e.label != label {
            e.label = label
            e.updatedAt = max(UInt64(clock().timeIntervalSince1970), e.updatedAt + 1)
            try await save(e, over: read, in: s)
        }
        return ["login_id": loginId, "label": label]
    }

    /// A note on an allowed login. `add`: one line added under its notes
    /// (spaces for newlines, at most `agentNoteLineMax`). `replace`: all of
    /// the notes, only with `was` the notes as vulti_list_logins gave them,
    /// so nothing the agent has not read is lost.
    func note(loginId: String, add: String?, replace: String?, was: String?) async throws -> JSON {
        let (s, g) = try await granted()
        guard g.ids.contains(loginId) else { throw AgentFailure("That login is not one the user allowed.") }
        guard (add == nil) != (replace == nil) else { throw AgentFailure("Give add (a line to append) or replace, not both.") }
        guard var e = await s.contents.entries.first(where: { $0.id == loginId && !$0.deleted }) else {
            throw AgentFailure("No such login.")
        }
        let read = e
        let notes: String
        if let add {
            let line = add.split(whereSeparator: \.isWhitespace).joined(separator: " ")
            guard !line.isEmpty else { throw AgentFailure("Empty note.") }
            guard line.count <= agentNoteLineMax else { throw AgentFailure("A note line is \(agentNoteLineMax) characters at most.") }
            notes = withNoteLine(notes: e.notes, line: line)
        } else {
            guard let was, was == e.notes else {
                throw AgentFailure("Read the notes with vulti_list_logins first and pass them, unchanged, as was: replace is only for notes you have read.")
            }
            notes = replace ?? ""
        }
        if notes != e.notes {
            e.notes = notes
            e.updatedAt = max(UInt64(clock().timeIntervalSince1970), e.updatedAt + 1)
            try await save(e, over: read, in: s)
        }
        return ["login_id": loginId, "notes": notes]
    }

    /// Retire an allowed login that is no longer used (SPEC.md 6.28): set
    /// aside on every device, not deleted; the user can Restore it.
    /// What an agent's secret becomes: a secret key of one of its types
    /// (SPEC.md 6.16), or a secure note.
    static let secretTypes = (Items.kind("secret")?.types ?? []) + ["Secure note"]

    /// A new secret key or secure note: the entry for `text` titled `title`.
    static func secretEntry(type: String, title: String, text: String, now: UInt64) throws -> Entry {
        guard secretTypes.contains(type) else {
            throw AgentFailure("type is one of: \(secretTypes.joined(separator: ", ")).")
        }
        if type == "Secure note" { return Items.new(kind: "note", title: title, fields: [:], notes: text, now: now) }
        return Items.new(kind: "secret", title: title, fields: ["type": type, "secret": text], notes: "", now: now)
    }

    /// A new secret key or secure note (SPEC.md 6.22). Not part of the
    /// grant: the agent cannot read or change it afterwards.
    func addSecret(type: String, title: String, text: String) async throws -> JSON {
        let (s, _) = try await granted()
        let title = title.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !title.isEmpty else { throw AgentFailure("It needs a title.") }
        guard title.count <= 200 else { throw AgentFailure("A title is 200 characters at most.") }
        guard !text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else { throw AgentFailure("Empty note.") }
        guard text.count <= agentNoteMax else { throw AgentFailure("A note is \(agentNoteMax) characters at most.") }
        let entry = try Self.secretEntry(type: type, title: title, text: text, now: UInt64(clock().timeIntervalSince1970))
        try await s.save(entry)
        return ["entry_id": entry.id, "title": title, "type": type]
    }

    /// Moves what a login the user allowed holds in its notes (or its
    /// username) into a new secret key (or secure note), all of it or
    /// `part`, then takes it out of the login's notes, or retires the login.
    /// The secret goes from the login to the new entry inside the app: the
    /// agent passes no value (`part` is text it already read with
    /// vulti_list_logins).
    func moveSecret(loginId: String, type: String, from: String, part: String?, title: String?, retire: Bool) async throws -> JSON {
        let (s, g) = try await granted()
        guard Self.secretTypes.contains(type) || type == "Code" else {
            throw AgentFailure("type is one of: \((Self.secretTypes + ["Code"]).joined(separator: ", ")).")
        }
        guard g.ids.contains(loginId) else { throw AgentFailure("That login is not one the user allowed.") }
        guard var e = await s.contents.entries.first(where: { $0.id == loginId && !$0.deleted }) else {
            throw AgentFailure("No such login.")
        }
        let read = e
        guard e.item == nil, e.file == nil else { throw AgentFailure("That is not a login.") }
        guard from == "notes" || from == "username" else { throw AgentFailure("from is notes or username.") }
        if rotations.values.contains(where: { $0.entryId == loginId && $0.holds }) {
            throw AgentFailure("A rotation of this login is open: commit or abort it first.")
        }
        let field = from == "notes" ? e.notes : e.username
        let moved: String
        if let part, !part.isEmpty {
            guard field.contains(part) else {
                throw AgentFailure("part is not in the login's \(from): pass text exactly as vulti_list_logins gave it.")
            }
            moved = part
        } else {
            moved = field
        }
        guard !moved.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else { throw AgentFailure("Nothing to move: the \(from) is empty.") }
        let now = UInt64(clock().timeIntervalSince1970)
        // A 2FA setup key in the notes becomes the login's own code, which
        // Vulti then fills.
        if type == "Code" {
            guard from == "notes" else { throw AgentFailure("A code is moved from the notes.") }
            guard !retire else { throw AgentFailure("A code stays with its login: retire is not taken with Code.") }
            guard e.totp == nil else { throw AgentFailure("The login has a code already: nothing was moved.") }
            guard let code = Self.setupKey(moved, issuer: Sites.ofLogin(Sites.clean(e.host)) ?? e.host, account: e.username) else {
                throw AgentFailure("That is not a 2FA setup key (base32, 16 characters or more, or an otpauth:// address): nothing was moved.")
            }
            e.totp = code
            e.notes = Self.notes(e.notes, without: moved)
            e.updatedAt = max(now, e.updatedAt + 1)
            try await save(e, over: read, in: s)
            return ["login_id": loginId, "type": type, "moved_characters": moved.count, "notes_left": !e.notes.isEmpty]
        }
        // A password saved as the username: it leaves the username, which is
        // then empty until the user puts the real one in.
        let username = from == "notes" || retire ? e.username
            : moved == field ? "" : field.replacingOccurrences(of: moved, with: "").trimmingCharacters(in: .whitespaces)
        try await mayName(s, e, username)
        // Default title: the login's site, and its username when the secret
        // was not in the username.
        let name = (title ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
        let fallback = [e.host, from == "notes" ? e.username : ""].filter { !$0.isEmpty }.joined(separator: " · ")
        let noteTitle = !name.isEmpty ? String(name.prefix(200)) : fallback.isEmpty ? "Moved from a login" : fallback
        let note = try Self.secretEntry(type: type, title: noteTitle, text: moved, now: now)
        try await s.save(note)
        made.insert(note.id)
        let t = max(now, e.updatedAt + 1)
        var changed = false
        if from == "notes" {
            let left = Self.notes(field, without: moved)
            if left != e.notes { e.notes = left; changed = true }
        } else if username != e.username {
            e.username = username
            changed = true
        }
        if retire, e.retiredAt == 0 { e.retiredAt = t; changed = true }
        if changed {
            e.updatedAt = t
            // The user's own name is not remembered: a secret was in it.
            let users = usersName(read) ?? ""
            do { try await save(e, over: read, in: s) } catch { throw Self.halfDone(note.id) }
            if e.username != read.username { setName(loginId, users: users, given: e.username) }
        }
        return ["entry_id": note.id, "title": noteTitle, "type": type, "moved_characters": moved.count,
                "notes_left": !e.notes.isEmpty, "retired": e.retiredAt != 0,
                "username_cleared": from == "username" && !retire && e.username.isEmpty]
    }

    /// `notes` without `moved`, and without the blank lines it leaves.
    static func notes(_ notes: String, without moved: String) -> String {
        var left = moved == notes ? "" : notes.replacingOccurrences(of: moved, with: "")
        while left.contains("\n\n\n") { left = left.replacingOccurrences(of: "\n\n\n", with: "\n\n") }
        return left.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    /// A 2FA setup key as an agent found it in a login's notes: an
    /// otpauth:// address, or a base32 key of 16 characters or more
    /// (spaces, dashes and padding taken out). Nil for anything else, so a
    /// password or a word never becomes a code.
    static func setupKey(_ text: String, issuer: String, account: String) -> Totp? {
        let t = text.trimmingCharacters(in: .whitespacesAndNewlines)
        if t.lowercased().hasPrefix("otpauth://") { return try? parseOtpauth(uri: t) }
        let key = t.uppercased().filter { $0 != " " && $0 != "-" }.trimmingCharacters(in: CharacterSet(charactersIn: "="))
        guard key.count >= 16, key.allSatisfy({ ("A"..."Z").contains($0) || ("2"..."7").contains($0) }) else { return nil }
        return try? totpFromSecret(secret: key, issuer: issuer, account: account)
    }

    /// A login that is not a web account (a wallet's or a network's
    /// password) as a secret key or secure note (SPEC.md 6.22): its
    /// password, username, site and notes go into the new entry, inside
    /// Vulti, and the login is retired.
    func convert(loginId: String, type: String, title: String?) async throws -> JSON {
        guard Self.secretTypes.contains(type) else {
            throw AgentFailure("type is one of: \(Self.secretTypes.joined(separator: ", ")).")
        }
        let (s, e0) = try await allowedLogin(loginId)
        var e = e0
        guard !e.password.isEmpty else { throw AgentFailure("The login has no password to convert.") }
        let name = (title ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
        let fallback = !e.label.isEmpty ? e.label : [e.host, e.username].filter { !$0.isEmpty }.joined(separator: " · ")
        let entryTitle = !name.isEmpty ? String(name.prefix(200)) : fallback.isEmpty ? "Converted login" : fallback
        let about = [e.username.isEmpty ? nil : "Username: \(e.username)", e.host.isEmpty ? nil : "Site: \(e.host)"]
            .compactMap { $0 }.joined(separator: "\n")
        let rest = [about, e.notes].filter { !$0.isEmpty }.joined(separator: "\n\n")
        let now = UInt64(clock().timeIntervalSince1970)
        let made = type == "Secure note"
            ? Items.new(kind: "note", title: entryTitle, fields: [:],
                        notes: ["Password: \(e.password)", rest].filter { !$0.isEmpty }.joined(separator: "\n\n"), now: now)
            : Items.new(kind: "secret", title: entryTitle, fields: ["type": type, "secret": e.password], notes: rest, now: now)
        try await s.save(made)
        self.made.insert(made.id)
        let t = max(now, e.updatedAt + 1)
        e.retiredAt = t
        e.updatedAt = t
        do { try await save(e, over: e0, in: s) } catch { throw Self.halfDone(made.id) }
        return ["entry_id": made.id, "title": entryTitle, "type": type, "login_id": loginId, "retired": true]
    }

    /// An allowed login's site, for a site that moved (SPEC.md 6.22): the
    /// address as the Edit form takes it, its host the new site and a page
    /// with a path its login page. Returns the old and new site.
    func setSite(loginId: String, url: String) async throws -> JSON {
        var (s, e0) = try await allowedLogin(loginId)
        let host = Sites.site(url)
        guard !host.isEmpty, !Sites.has(host, " "), Sites.has(host, ".") || host == "localhost" else {
            throw AgentFailure("url is not a site: give an address like https://login.example.com/ or example.com.")
        }
        let to = Sites.ofLogin(host)
        if host != e0.host, to == nil || to != Sites.ofLogin(e0.host) {
            try await noneWaits(s, e0, host: host, username: e0.username)
            (s, e0) = try await confirmMove(e0, to: to ?? host)
        }
        try await noneWaits(s, e0, host: host, username: e0.username)
        do { try await notTaken(s, e0, host: host, username: e0.username) } catch {
            // Asked about again, and counted as a question with no yes: this
            // tells that the user has a login there.
            update(loginId) { if $0.confirmed.remove(to ?? host) != nil { $0.asked += 1 } }
            throw error
        }
        var e = e0
        let old = EntryList.agentPage(e) ?? "https://\(e.host)/"
        e.host = host
        e.loginUrl = normalizeLoginUrl(address: url, site: host)
        e.altHosts.removeAll { $0 == host }
        if e.host != e0.host || e.loginUrl != e0.loginUrl {
            // An address with no site of its own (one with a port) is left too.
            let left = Sites.ofLogin(e0.host)
            if left != Sites.ofLogin(e.host) {
                remember(loginId)
                // A yes is for as long as the login is there.
                if let left { update(loginId) { $0.confirmed.remove(left) } }
            }
            e.updatedAt = max(UInt64(clock().timeIntervalSince1970), e.updatedAt + 1)
            moving = true
            defer { moving = false }
            try await save(e, over: e0, in: s)
            let at = Self.sites(of: e)
            update(loginId) { $0.at = at }
            atHome(e)
            // Where the user allowed it to be: theirs, at the next access too.
            if grant?.logins[loginId]?.confirmed.contains(to ?? host) == true { moved[loginId] = nil }
        }
        return ["login_id": loginId, "old": old, "new": e.loginUrl ?? "https://\(host)/"]
    }

    /// An allowed login's username: a truncated, mistyped or placeholder one
    /// fixed. Returns the old and new username.
    func setUsername(loginId: String, username: String) async throws -> JSON {
        let (s, e0) = try await allowedLogin(loginId)
        var e = e0
        let u = username.trimmingCharacters(in: .whitespacesAndNewlines)
        guard u.count <= 500, !u.contains("\n") else { throw AgentFailure("A username is one line, 500 characters at most.") }
        e.username = u
        if u != e0.username {
            try await mayName(s, e0, u)
            e.updatedAt = max(UInt64(clock().timeIntervalSince1970), e.updatedAt + 1)
            try await save(e, over: e0, in: s)
            name(loginId, was: e0.username, given: u)
        }
        return ["login_id": loginId, "old": e0.username, "new": u]
    }

    /// A live login the grant allows, with no rotation open (it would save
    /// the old site and username back).
    private func allowedLogin(_ loginId: String) async throws -> (VaultSession, Entry) {
        let (s, g) = try await granted()
        guard g.ids.contains(loginId) else { throw AgentFailure("That login is not one the user allowed.") }
        guard let e = await s.contents.entries.first(where: { $0.id == loginId && !$0.deleted }),
              e.item == nil, e.file == nil else { throw AgentFailure("No such login.") }
        if rotations.values.contains(where: { $0.entryId == loginId && $0.holds }) {
            throw AgentFailure("A rotation of this login is open: commit or abort it first.")
        }
        return (s, e)
    }

    func retire(loginId: String) async throws -> JSON {
        let (s, g) = try await granted()
        guard g.ids.contains(loginId) else { throw AgentFailure("That login is not one the user allowed.") }
        guard var e = await s.contents.entries.first(where: { $0.id == loginId && !$0.deleted }) else {
            throw AgentFailure("No such login.")
        }
        let read = e
        guard e.retiredAt == 0 else { return ["login_id": loginId, "retired": true] }
        if rotations.values.contains(where: { $0.entryId == loginId && $0.holds }) {
            throw AgentFailure("A rotation of this login is open: commit or abort it first.")
        }
        let t = max(UInt64(clock().timeIntervalSince1970), e.updatedAt + 1)
        e.retiredAt = t
        e.updatedAt = t
        try await save(e, over: read, in: s)
        return ["login_id": loginId, "retired": true]
    }

    // MARK: rotation

    /// `index`: which password the site still has, 0 the login's, 1 the one
    /// before it (as when a new one was kept in Vulti but never reached the
    /// site), up to 4. The fills use that one as the current password.
    func start(loginId: String, style: AgentPasswordStyle, index: Int = 0) async throws -> Rotation {
        guard (0...4).contains(index) else { throw AgentFailure("password_index is 0 to 4.") }
        let seen = locks
        let (s, g) = try await granted()
        guard g.ids.contains(loginId) else { throw AgentFailure("That login is not one the user allowed.") }
        guard let entry = await s.contents.entries.first(where: { $0.id == loginId && !$0.deleted }),
              !entry.host.isEmpty, !entry.password.isEmpty else { throw AgentFailure("No such login.") }
        let access = grant?.number
        let all = [entry.password] + entry.passwordHistory.map(\.password)
        guard index < all.count, !all[index].isEmpty else { throw AgentFailure("This login has no password at that index in its history.") }
        let current = all[index]
        try mayChange(entry, nil, seen)
        endChecks(loginId)
        for (id, _) in rotations.filter({ $0.value.entryId == loginId && $0.value.holds }) {
            // A form was filled: the site may have the new password already.
            // (As it is now: a page can have asked while an earlier one was settled.)
            guard let now = rotations[id], now.state != .filled, !now.siteMayHaveIt else {
                throw AgentFailure("Rotation \(id) for this login has filled a form: commit or abort it first.")
            }
            rotations[id]?.state = .aborted
            rotations[id]?.armedUntil = nil
            try await settle(id, .reject, in: s)
        }
        let password = try style.generate()
        var proposal = EntryList.new(site: entry.host, username: entry.username, password: password, quick: entry.quick)
        proposal.host = entry.host
        proposal.username = entry.username
        // Flagged on every device: the site has not taken it yet.
        proposal.agentChange = true
        let contents = try await s.propose(proposal)
        guard let pending = contents.pending.first(where: { $0.password == password && $0.matches.contains(entry.id) }) else {
            throw AgentFailure("Vulti could not hold the new password; nothing was changed.")
        }
        var r = Rotation(id: Wire.hex(Wire.random(8)), entryId: entry.id, host: entry.host, username: entry.username,
                         current: current, new: password, record: pending.record)
        r.startedAt = clock()
        // Meanwhile the access may have ended, or another call begun one.
        let still = await session() === s
        guard still, locks == seen, grant?.number == access, grant?.logins[loginId] != nil,
              !rotations.values.contains(where: { $0.entryId == loginId && $0.holds }) else {
            await throwAway(r.record, in: s)
            throw AgentFailure("The access or the login changed meanwhile; nothing was started. Ask again.")
        }
        rotations[r.id] = r
        madeFor[r.record] = loginId
        // Review learns whose the save is.
        changed(grant)
        return r
    }

    // MARK: sign-in checks and pending saves

    /// The login and the password a sign-in check fills.
    private func passwordFor(_ loginId: String, index: Int, pending: Bool) async throws -> (Entry, String) {
        let (s, g) = try await granted()
        guard g.ids.contains(loginId) else { throw AgentFailure("That login is not one the user allowed.") }
        let contents = await s.contents
        guard let entry = contents.entries.first(where: { $0.id == loginId && !$0.deleted }),
              !entry.host.isEmpty, entry.item == nil, entry.file == nil else { throw AgentFailure("No such login.") }
        if rotations.values.contains(where: { $0.entryId == loginId && $0.holds }) {
            throw AgentFailure("A rotation of this login is open: use its own vulti_arm_fill.")
        }
        let password: String
        if pending {
            let saves = contents.pending.filter { login(of: $0, in: contents.entries) == loginId && !$0.retire && !$0.password.isEmpty }
            guard let p = saves.max(by: { $0.savedAt < $1.savedAt }) else {
                throw AgentFailure("This login has no pending new password.")
            }
            password = p.password
        } else {
            let all = [entry.password] + entry.passwordHistory.map(\.password)
            guard index < all.count, !all[index].isEmpty else {
                throw AgentFailure("This login has no password at that index in its history.")
            }
            password = all[index]
        }
        return (entry, password)
    }

    /// One sign-in fill on the login's site in the next two minutes, with a
    /// password Vulti holds: `index` 0 the login's, 1 the one before it, up
    /// to 4; or `pending`, the newest pending save's for it. No new
    /// password, nothing to commit: it tells which one the site takes.
    func checkSignin(loginId: String, index: Int, pending: Bool) async throws -> Rotation {
        guard (0...4).contains(index) else { throw AgentFailure("password_index is 0 to 4.") }
        var seen = locks
        var (entry, password) = try await passwordFor(loginId, index: index, pending: pending)
        if try await confirmSites(loginId, host: entry.host, asked: newSitesAsked(entry)) {
            seen = locks
            (entry, password) = try await passwordFor(loginId, index: index, pending: pending)
        }
        try stillUnlocked(seen)
        endChecks(loginId)
        var r = Rotation(id: Wire.hex(Wire.random(8)), entryId: entry.id, host: entry.host, username: entry.username,
                         current: password, new: "", record: "")
        r.check = true
        r.form = "login"
        r.state = .armed
        r.startedAt = clock()
        r.armedUntil = clock().addingTimeInterval(Self.armSeconds)
        rotations[r.id] = r
        return r
    }

    /// The login a pending save is for, if the user allowed it: an agent can
    /// make a login look like another one (vulti_set_site, vulti_set_username).
    private func login(of p: PendingSave, in entries: [Entry]) -> String? {
        guard let g = grant else { return nil }
        // A rotation's is its login's, whatever either looks like now.
        if let login = madeFor[p.record] { return g.ids.contains(login) ? login : nil }
        // One that is for another login too is not the agent's to settle.
        guard let login = p.matches.first, p.matches.allSatisfy(g.ids.contains), let a = g.logins[login],
              let e = entries.first(where: { $0.id == login && !$0.deleted }) else { return nil }
        // Nor is one made for the name or the site the login has only since
        // the user gave the access: a browser's, or an agent's that the app
        // no longer knows the login of (it was started again since, or
        // another device's agent made it).
        let asItWas = e.username == a.username && Sites.ofLogin(e.host) == Sites.ofLogin(a.site)
        let asKnown = p.username == a.username && Sites.ofLogin(p.host).map(a.known.contains) == true
        return asItWas || asKnown ? login : nil
    }

    /// The pending saves for logins the user allowed (no passwords).
    func pendingList() async throws -> [JSON] {
        let (s, _) = try await granted()
        let contents = await s.contents
        return contents.pending.compactMap { p -> JSON? in
            guard let login = login(of: p, in: contents.entries) else { return nil }
            let rot = rotations.values.first { $0.record == p.record }
            let source: String
            if let rot { source = "rotation \(rot.id) (\(rot.state.rawValue))" }
            else if p.agentChange { source = "an agent's rotation (ended)" }
            else if p.retire { source = "a retire" }
            else if p.editOf != nil { source = "an edit" }
            else { source = "a sign-in or sign-up in the browser" }
            return ["pending_id": p.record, "login_id": login, "site": p.host, "username": p.username,
                    "agent_change": p.agentChange, "source": source, "saved_at": p.savedAt,
                    "kind": p.retire ? "retire" : p.editOf != nil ? "edit" : "password"]
        }
    }

    /// Keeps or discards a pending save for a login the user allowed. An
    /// agent's new password is kept only with `siteTookIt` (the site showed
    /// it took it); an open rotation's is settled by commit or abort.
    func settlePending(_ pendingId: String, keep: Bool, siteTookIt: Bool) async throws -> JSON {
        let seen = locks
        let (s, _) = try await granted()
        let contents = await s.contents
        guard let p = contents.pending.first(where: { $0.record == pendingId }) else {
            throw AgentFailure("No such pending save.")
        }
        guard let login = login(of: p, in: contents.entries) else {
            throw AgentFailure("That pending save is not for a login the user allowed.")
        }
        if let r = rotations.values.first(where: { $0.record == pendingId && $0.open }) {
            throw AgentFailure("That is rotation \(r.id)'s new password: commit or abort the rotation.")
        }
        // Discarded, it would be nowhere: an agent does not do that to one a
        // page had. The browser's were typed into one, and an edit's goes from
        // the extension into the page's form; an agent's was in none only if
        // its rotation is known still and says so. Nor to an edit that leaves
        // the password as it is: a 2FA setup key saved while locked is one.
        if !keep, p.editOf != nil, p.keepsPassword, !p.retire {
            throw AgentFailure("The user made this edit, and what it holds may be nowhere else, such as a 2FA setup key a site has by now: only the user may discard it, in Vulti's Review, where it stays. Tell the user which login.")
        }
        if !keep, !p.retire, rotations.values.first(where: { $0.record == pendingId })?.siteMayHaveIt != false {
            throw AgentFailure("A page may have had this password, and the site may have taken it: only the user may discard it, in Vulti's Review, where it stays. Tell the user which login.")
        }
        if keep && p.agentChange && !siteTookIt {
            throw AgentFailure("An agent's new password: keep it only once the site showed it took it (site_took_it: true); otherwise discard it.")
        }
        let e = contents.entries.first { $0.id == login && !$0.deleted }
        // A code has no history: the one written over would be nowhere.
        if keep, !p.retire, let e, p.changes.contains("totp"),
           e.totp != nil || contents.pending.contains(where: { $0.record != p.record && $0.matches.contains(login) && $0.changes.contains("totp") }) {
            throw AgentFailure("This edit holds a 2FA setup key, and the login has one already or another waits. Only one of them works on the site, and Vulti does not know which: only the user may choose, in Vulti's Review, where it stays. Tell the user which login.")
        }
        if keep, p.editOf != nil, !p.retire, let e {
            try await noneWaits(s, e, host: p.host, username: p.username, but: p.record)
            try await notTaken(s, e, host: p.host, username: p.username)
        }
        let changes = keep && !p.retire && !p.keepsPassword && e != nil && e?.password != p.password
        if changes, let e { try mayChange(e, p.password, seen) }
        // An edit may name another site.
        if keep, p.editOf != nil { remember(login) }
        let was = changes ? passwordChanges(login, p.password) : nil
        do {
            let after = try await s.resolve(p, keep ? .update(entryId: login) : .reject)
            if changes { seenChanged(login, after.entries) }
        } catch {
            if changes { undo(login, was) }
            throw error
        }
        madeFor[pendingId] = nil
        return ["pending_id": pendingId, "login_id": login, "settled": keep ? "kept" : "discarded"]
    }

    /// Retires an entry this grant's agent made (a secret key or note made
    /// by mistake). Nothing is deleted; the user can restore it.
    func retireMade(entryId: String) async throws -> JSON {
        let (s, _) = try await granted()
        guard made.contains(entryId) else {
            throw AgentFailure("Only an entry you made in this access (vulti_move_secret, vulti_convert) can be retired this way.")
        }
        guard var e = await s.contents.entries.first(where: { $0.id == entryId && !$0.deleted }) else {
            throw AgentFailure("No such entry.")
        }
        let read = e
        guard e.retiredAt == 0 else { return ["entry_id": entryId, "retired": true] }
        let t = max(UInt64(clock().timeIntervalSince1970), e.updatedAt + 1)
        e.retiredAt = t
        e.updatedAt = t
        try await save(e, over: read, in: s)
        return ["entry_id": entryId, "retired": true]
    }

    /// For the tests.
    var all: [Rotation] { Array(rotations.values) }

    private func rotation(_ id: String) throws -> Rotation {
        guard let r = rotations[id] else { throw AgentFailure("No such rotation.") }
        return r
    }

    /// The next form on the login's site gets filled, once, within two minutes.
    func arm(_ id: String, form: String) async throws -> Rotation {
        func ready() throws -> Rotation {
            let r = try rotation(id)
            guard r.open else { throw AgentFailure("That rotation is \(r.state.rawValue).") }
            guard !r.check else { throw AgentFailure("That is a sign-in check: call vulti_check_signin again.") }
            guard form == "login" || form == "change" else { throw AgentFailure("form is \"login\" or \"change\".") }
            return r
        }
        let (s, _) = try await granted()
        let entries = await s.contents.entries
        let asks = try ready()
        let entry = entries.first { $0.id == asks.entryId && !$0.deleted }
        _ = try await confirmSites(asks.entryId, host: asks.host, asked: entry.map(newSitesAsked) ?? [])
        var r = try ready()
        r.form = form
        r.state = .armed
        r.armedUntil = clock().addingTimeInterval(Self.armSeconds)
        r.report = nil
        r.askedFrom = []
        r.needs = []
        rotations[id] = r
        return r
    }

    /// From the extension: a page on `host` has a password form. The armed
    /// rotation for that site, if any; it is disarmed by this. The login's
    /// alternate sites count as its site (SPEC.md 6.32: a vendor's sign-in
    /// or account pages on another domain): the user's list, read now,
    /// which no agent tool can change. One the login did not have when the
    /// user gave the access is theirs to allow first (`confirmSites`).
    func fill(host: String) async -> AgentFill? {
        guard let (s, _) = try? await granted(), let site = try? normalizeHost(host: host) else { return nil }
        let entries = await s.contents.entries
        let now = clock()
        let logins = grant?.logins ?? [:]
        func onSite(_ r: Rotation) -> Bool {
            if Sites.ofLogin(r.host) == site { return true }
            let alt = entries.first(where: { $0.id == r.entryId && !$0.deleted })?.altHosts ?? []
            return alt.contains { (try? normalizeHost(host: $0)) == site }
        }
        // Two armed on one site: the one begun first.
        guard var r = rotations.values.sorted(by: { ($0.startedAt, $0.id) < ($1.startedAt, $1.id) }).first(where: {
            $0.state == .armed && ($0.armedUntil ?? .distantPast) > now && onSite($0)
                && logins[$0.entryId]?.mayFill(on: site) == true
        }) else {
            // Armed, and a page of another site asked: told in the status,
            // so the agent learns the sign-in is on a site not on the login's list.
            for var other in rotations.values where other.state == .armed && (other.armedUntil ?? .distantPast) > now {
                if !other.askedFrom.contains(host), other.askedFrom.count < 3 { other.askedFrom.append(host) }
                if onSite(other), logins[other.entryId]?.refused.contains(site) != true,
                   !other.needs.contains(site), other.needs.count < 3 { other.needs.append(site) }
                rotations[other.id] = other
            }
            return nil
        }
        // The arm stays until the extension says a password went in
        // (`filled`): a step with no usable password field yet (one still
        // drawing in, a username-first sign-in) does not spend it.
        r.state = .filled
        if !r.check { r.unreported += 1 }
        rotations[r.id] = r
        var code: String?
        if r.form == "login", let totp = entries.first(where: { $0.id == r.entryId })?.totp {
            code = try? totpCode(totp: totp, unixSeconds: UInt64(now.timeIntervalSince1970)).code
        }
        return AgentFill(rotation: r.id, form: r.form, username: r.username,
                         current: r.current, new: r.new, code: code)
    }

    /// From the extension: what it filled.
    func filled(_ id: String, _ report: AgentFillReport) {
        guard var r = rotations[id] else { return }
        // A sign-in check is done once a password went in; what the page did
        // after it was sent comes later, and is kept.
        if r.check, r.state == .done, report.after != nil {
            r.report = report
            rotations[id] = r
            return
        }
        // Of a fill it gave. What the page did after the form was sent comes
        // once more, after the report of its fill.
        guard r.open, r.check || r.unreported > 0 || (report.after != nil && r.report != nil) else { return }
        // A new password went into a box (a change form, or a reset page's
        // new-password boxes), whenever the report comes: the site may have it.
        if report.new > 0 && !r.check { r.changeFilled = true }
        if report.after == nil { r.unreported = max(0, r.unreported - 1) }
        guard r.state == .filled else { rotations[id] = r; return }
        r.report = report
        if r.check, report.current {
            r.over(.done)
            rotations[id] = r
            return
        }
        // No password went in: armed again for the rest of its two minutes,
        // for the sign-in's next step.
        if !report.current, report.new == 0, let until = r.armedUntil, until > clock() {
            r.state = .armed
        } else {
            r.armedUntil = nil
        }
        rotations[id] = r
    }

    func status(_ id: String) async throws -> Rotation {
        _ = try await granted()
        var r = try rotation(id)
        if r.state == .armed, let until = r.armedUntil, until <= clock() {
            r.state = .started
            r.armedUntil = nil
            rotations[id] = r
        }
        return r
    }

    func commit(_ id: String) async throws -> Rotation {
        let seen = locks
        let (s, _) = try await granted()
        let r = try rotation(id)
        guard r.open else { throw AgentFailure("That rotation is \(r.state.rawValue).") }
        guard !r.check else { throw AgentFailure("A sign-in check has nothing to commit.") }
        // Kept only once the site's change form had it, unless the user kept it already.
        let kept = await s.contents.entries.first { $0.id == r.entryId }?.password == r.new
        guard r.changeFilled || kept || r.unreported == 0 else {
            throw AgentFailure("Vulti has no word from the browser that a form took this new password. If the site confirmed the change, abort this rotation: the new password then stays in Review, and is kept with vulti_settle_pending or by the user. If not, arm a \"change\" fill and reload the change form.")
        }
        guard r.changeFilled || kept else { throw AgentFailure("The site's change form was never filled with this new password, so the site still has the old one. Arm a \"change\" fill and fill the change form first, or abort.") }
        let now = await s.contents
        if now.pending.contains(where: { $0.record == r.record }), let e = now.entries.first(where: { $0.id == r.entryId && !$0.deleted }) {
            try mayChange(e, r.new, seen)
        }
        try await settle(id, .update(entryId: r.entryId), in: s)
        return try rotation(id)
    }

    func abort(_ id: String) async throws -> Rotation {
        let (s, _) = try await granted()
        let waiting = await s.contents.pending
        var r = try rotation(id)
        guard r.open else { throw AgentFailure("That rotation is \(r.state.rawValue).") }
        // Ended before its save is thrown away, and nothing waits in between:
        // a page that asks meanwhile gets nothing.
        r.state = .aborted
        r.armedUntil = nil
        // The change form had it: the site may have it, so it is not dropped.
        r.keptForReview = !r.check && r.siteMayHaveIt && waiting.contains { $0.record == r.record }
        if r.check || r.keptForReview { r.over(.aborted) }
        rotations[id] = r
        if r.check || r.keptForReview { return r }
        try await settle(id, .reject, in: s)
        return try rotation(id)
    }

    /// Resolves the rotation's pending save. Already settled (by the user,
    /// or on another device): commit holds if the login now has the new
    /// password, abort if it does not. One to abort is ended already, and is
    /// as it was started when its save could not be thrown away.
    private func settle(_ id: String, _ how: SaveResolution, in s: VaultSession) async throws {
        guard var r = rotations[id] else { return }
        let commit = how != .reject
        if let p = await s.contents.pending.first(where: { $0.record == r.record }) {
            let was = commit ? passwordChanges(r.entryId, r.new) : nil
            do {
                let after = try await s.resolve(p, how)
                if commit { seenChanged(r.entryId, after.entries) }
            } catch {
                if commit { undo(r.entryId, was) } else { rotations[id]?.state = .started }
                throw error
            }
            madeFor[r.record] = nil
        } else {
            let now = await s.contents.entries.first { $0.id == r.entryId }?.password
            if commit && now != r.new {
                throw AgentFailure("The new password was already settled in Vulti, and not kept. Nothing changed.")
            }
            if !commit && now == r.new {
                // The user pressed Update on it in Review: the rotation ends
                // as aborted, but Vulti now holds a password the site may not have.
                r.over(.aborted)
                rotations[id] = r
                throw AgentFailure("Not aborted cleanly: the user kept this new password in Vulti before you finished, so Vulti now holds it while the site may still have the old one. Tell the user which login, so they can sign in with the old password and set this one, or put the old one back in Vulti.")
            }
        }
        r.over(commit ? .committed : .aborted)
        rotations[id] = r
    }
}

extension AgentRotationsBefore.Rotation {
    var json: JSON {
        var out: JSON = ["rotation_id": id, "login_id": entryId, "site": host, "username": username,
                         "state": state.rawValue, "form": form]
        if let report { out["filled"] = report.json }
        if check { out["kind"] = "sign-in check" }
        if state == .aborted && !check {
            out["new_password"] = keptForReview ? "kept in Review for the user" : "dropped"
        }
        if !askedFrom.isEmpty { out["other_sites_asked"] = askedFrom }
        if !needs.isEmpty { out["needs_confirmation"] = needs }
        if keptForReview { out["kept_for_review"] = "The site's change form had this new password, so the site may have it: Vulti keeps it in Review for the user to settle (Discard, or The site took it). Tell the user which login." }
        if let start = changePasswordUrl(host: host) { out["start_url"] = start }
        return out
    }
}
#endif
