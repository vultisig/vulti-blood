import Foundation

/// The tool layer with the rule on new sites: a question of its own.
func make(_ w: World) -> AgentRotations {
    AgentRotations(session: { w.session }, approve: { ask in
        w.asked.append(["reason": ask.reason, "logins": ask.logins.map(\.json), "suggested": ask.suggested.sorted()] as JSON)
        return w.choice
    }, confirm: { n in
        w.asked.append(["login": n.username, "from": n.oldSite, "to": n.newSite] as JSON)
        return w.yes
    }, clock: { Date(timeIntervalSince1970: Double(Clock.shared.ms) / 1000) })
}

// The wrappers of the core have these in the class, and are told of a lock.
func frame(_ a: AgentRotations, _ body: Data) async -> Data { await AgentMCP.handleFrame(body, a) }
func locked(_ a: AgentRotations) {}
