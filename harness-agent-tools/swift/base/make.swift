import Foundation

/// The tool layer before the rule on new sites: it asks the user for access, and nothing else.
func make(_ w: World) -> AgentRotations {
    AgentRotations(session: { w.session }, approve: { ask in
        w.asked.append(["reason": ask.reason, "logins": ask.logins.map(\.json), "suggested": ask.suggested.sorted()] as JSON)
        return w.choice
    }, clock: { Date(timeIntervalSince1970: Double(Clock.shared.ms) / 1000) })
}

// The wrappers of the core have these in the class, and are told of a lock.
func frame(_ a: AgentRotations, _ body: Data) async -> Data { await AgentMCP.handleFrame(body, a) }
func locked(_ a: AgentRotations) {}
