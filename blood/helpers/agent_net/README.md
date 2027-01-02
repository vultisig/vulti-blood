# vulti-agent

Vulti for an AI agent on a server of its own. The owner shares logins with it from Vulti; the agent gets them over MCP.

    vulti-agent join '<share code>'      # Vulti, Settings, Sharing, Show share code; then press Share there
    vulti-agent mcp                      # what the agent's client starts: MCP over stdin and stdout
    vulti-agent status
    vulti-agent --version

`--dir DIR`: another folder than `~/.vulti-agent`, which has its keys and what is shared with it. A folder of version 26.9 is taken as it is: no new join.
`--name NAME`: what the owner sees, kept from `join`.

It reaches the owner's devices over the local network, tailcat and iroh, whichever is there first. A save waits in the folder until one of them has it.

An agent that was away while a password changed may hold the old one until its next connection.

After the owner removes it, it tells nothing any more; its files go after about a day. Delete the folder by hand to have them gone at once.

Built by `harness-agent-net/build.sh`, for linux-x64 and linux-arm64. It needs nothing but the C library, glibc 2.34 or later.
