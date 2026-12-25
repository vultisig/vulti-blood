// The MCP server's protocol (Model Context Protocol, JSON-RPC 2.0), answered
// by the app. The bundled vulti-mcp helper is only a relay: each line from
// the agent's MCP client (stdin) goes to the app over agent.sock as one
// frame, and the app's reply frame back as one line; an empty frame means
// no reply (a notification). The tools are the core's, through AgentRotations
// (docs/SPEC.md 6.22); here is how to add them to an agent.
#if os(macOS)
import Foundation

enum AgentMCP {
    /// How to add Vulti to an agent: per kind of tool, what to paste
    /// (the Mac's Password health page). `helper`: this copy's vulti-mcp.
    enum Setup: String, CaseIterable, Identifiable {
        /// On this Mac (vulti-mcp, the extension fills); [remote]: a bot on its own server (vulti-agent, docs/REMOTE-AGENT.md).
        case claudeCode, codex, json, remote
        var id: Self { self }
        var name: String {
            switch self {
            case .claudeCode: "Claude Code"
            case .codex: "Codex"
            case .json: "Other"
            case .remote: "Grok bot / remote"
            }
        }
        var isRemote: Bool { self == .remote }

        /// The release asset a remote bot downloads (desktop/build.gradle.kts agentTar, attached to each GitHub release).
        static func agentDownload(_ arch: String) -> String {
            "https://github.com/vultisig/vulti/releases/latest/download/vulti-agent-linux-\(arch).tar.gz"
        }

        /// What the user copies to the agent: install Vulti, then do the job.
        func prompt(helper: String) -> String {
            if isRemote {
                return """
                Install Vulti's agent, join the logins I share with you, then change their weak and reused passwords.

                1. Install it once on your server. Java is included. Keep the extracted folder together.
                curl -fsSL \(Self.agentDownload("x64")) | tar xz
                On an ARM server: \(Self.agentDownload("arm64"))

                2. I will send you a share code. Run this as soon as you get it, while I keep the code on my screen, with your own name and the code:
                vulti-agent/bin/vulti-agent --name "YOUR NAME" join 'CODE'
                Vulti asks me whether to share with you.

                3. Add this local (stdio) MCP server, with the full path to the vulti-agent folder:
                \(snippet(helper: "/full/path/vulti-agent/bin/vulti-agent"))
                If the vulti tools do not show up until you restart, tell me and I will restart you.

                4. vulti_list shows each login and the health of its password. Pick the ones to change, and ask for all of them at once with vulti_need_logins, purpose "change"; I allow it in Vulti. Then for each: sign in with vulti_get, make a new password with vulti_generate_password, save it with vulti_edit BEFORE you submit it on the site, then submit it. When a site asks for a 2FA code, get it with vulti_need_code. Tell me which passwords you changed.
                """
            }
            let install: String
            switch self {
            case .claudeCode: install = "Run this in Terminal: " + snippet(helper: helper)
            case .codex: install = "Add this to ~/.codex/config.toml:\n" + snippet(helper: helper)
            case .json, .remote: install = "Add this local (stdio) MCP server to your MCP settings:\n" + snippet(helper: helper)
            }
            return """
            Install Vulti's MCP server, then change my weak and reused passwords.

            1. Install it (once). \(install)
            If the vulti tools do not show up until you restart, tell me and I will restart you.

            2. Use my Chrome with the Vulti extension in it (Claude in Chrome, or a browser MCP server that attaches to my Chrome, such as Chrome DevTools MCP). A new browser profile has no Vulti extension.

            3. Vulti is unlocked. Use the vulti tools to change my weak and reused passwords. Vulti asks me which logins you may change.
            """
        }

        /// How the agent starts Vulti's MCP server; [helper] is vulti-mcp here, vulti-agent for [remote].
        func snippet(helper: String) -> String {
            switch self {
            case .claudeCode:
                return "claude mcp add --scope user vulti -- " + (helper.contains(" ") ? "'\(helper)'" : helper)
            case .codex:
                return "[mcp_servers.vulti]\ncommand = \"\(helper)\""
            case .json, .remote:
                var server: [String: Any] = ["command": helper]
                if isRemote { server["args"] = ["mcp"] }
                let out = try? JSONSerialization.data(withJSONObject: ["mcpServers": ["vulti": server]],
                                                      options: [.sortedKeys, .withoutEscapingSlashes])
                return out.map { String(decoding: $0, as: UTF8.self) } ?? ""
            }
        }
    }
}
#endif
