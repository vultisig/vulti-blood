import Foundation

/// The wrappers of the core, the switch on.
func make(_ w: World) -> AgentRotations {
    AgentRotations(session: { w.session }, approve: { ask in
        w.asked.append(["reason": ask.reason, "logins": ask.logins.map(\.json), "suggested": ask.suggested.sorted()] as JSON)
        return w.choice
    }, confirm: { n in
        w.asked.append(["login": n.username, "from": n.oldSite, "to": n.newSite] as JSON)
        return w.yes
    }, clock: { Date(timeIntervalSince1970: Double(Clock.shared.ms) / 1000) })
}

func frame(_ a: AgentRotations, _ body: Data) async -> Data { await a.handleFrame(body) }
func locked(_ a: AgentRotations) { a.locked() }
