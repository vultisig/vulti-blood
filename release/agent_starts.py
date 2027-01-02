#!/usr/bin/env python3
# release/agent_starts.py HOME VERSION COMMAND...      a packed vulti-agent, without an owner: what `status` says, and an MCP client's first two questions.
import json, os, subprocess, sys
from pathlib import Path

home, version, cmd = Path(sys.argv[1]), sys.argv[2], sys.argv[3:]
home.mkdir(parents=True, exist_ok=True)
env = {"HOME": str(home), "PATH": os.environ["PATH"], "TMPDIR": str(home)}
at = ["--dir", str(home / "agent")]
asks = [{"jsonrpc": "2.0", "id": 1, "method": "initialize", "params": {"protocolVersion": "2025-06-18", "capabilities": {}, "clientInfo": {"name": "start", "version": "1"}}},
        {"jsonrpc": "2.0", "method": "notifications/initialized"}, {"jsonrpc": "2.0", "id": 2, "method": "tools/list"}]
faults = []
said = subprocess.run([*cmd, "status", *at], env=env, capture_output=True, text=True, timeout=60)
if "Nothing shared yet." not in said.stdout + said.stderr: faults.append(f"status says {said.stdout + said.stderr!r}")
got = subprocess.run([*cmd, "mcp", *at], env=env, input="".join(json.dumps(a) + "\n" for a in asks), capture_output=True, text=True, timeout=60)
try: answers = {a["id"]: a for a in map(json.loads, got.stdout.splitlines()) if "id" in a}
except ValueError: answers = {}
server = answers.get(1, {}).get("result", {}).get("serverInfo", {}); tools = answers.get(2, {}).get("result", {}).get("tools", [])
if not server: faults.append(f"mcp, initialize: {got.stdout[:300]!r} {got.stderr[:300]!r}")
elif server.get("version") not in (None, version): faults.append(f"mcp calls itself {server}")
if not tools: faults.append("mcp, tools/list: no tool")
if faults: sys.exit("release: it does not start as it should: " + "; ".join(faults))
print(f"release: it starts: status, and mcp with {len(tools)} tools")
