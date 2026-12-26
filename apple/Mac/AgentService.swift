// The agents' MCP server (docs/SPEC.md 6.22): serves the bundled vulti-mcp
// helper's socket, and answers MCP with AgentRotations, against the
// unlocked vault. The extension's fills come
// in through BrowserService.
import AppKit
import Foundation

@MainActor
final class AgentService {
    static let helperName = "vulti-mcp"
    static let helperIdentifier = "org.vulti.mcp"

    let rotations: AgentRotations
    private var bridge: BrowserBridge?

    private var helper: URL { Bundle.main.bundleURL.appendingPathComponent("Contents/MacOS/\(Self.helperName)") }

    init(model: AppModel) {
        rotations = AgentRotations(
            session: { [weak model] in await model?.agentSession() },
            approve: { [weak model] ask in
                await Self.comeForward()
                return await model?.askAgent(ask) ?? nil
            },
            confirm: { [weak model] site in
                await Self.comeForward()
                return await model?.askAgentSite(site) ?? nil
            },
            keep: KeychainStore(service: MacShared.appService),
            changed: { [weak model] grant in
                Task { @MainActor in
                    model?.agentGrant = grant.map { AppModel.AgentGrantShown(until: $0.until, count: $0.ids.count) }
                    if let agent = model?.agent { model?.agentMadeFor = await agent.madeFor() }
                }
            })
        model.agent = rotations
    }

    /// The window with the question, in front of the agent's browser.
    private static func comeForward() {
        NSApp.activate()
        NSApp.windows.first { $0.styleMask.contains(.titled) && $0.identifier?.rawValue.hasPrefix("help") != true }?
            .makeKeyAndOrderFront(nil)
    }

    func start() {
        guard FileManager.default.isExecutableFile(atPath: helper.path) else {
            Log.net("agent: helper missing from the app bundle")
            return
        }
        let rotations = self.rotations
        let b = BrowserBridge(path: VaultStore.appSupport().appendingPathComponent("agent.sock").path,
                              check: .forBundledHelper(helper, identifier: Self.helperIdentifier), frames: {
            await rotations.handleFrame($0)
        })
        do {
            try b.start()
            bridge = b
        } catch {
            Log.net("agent: \(error.localizedDescription)")
        }
    }

    func stop() {
        bridge?.stop()
        bridge = nil
    }
}
