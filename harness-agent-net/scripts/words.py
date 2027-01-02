#!/usr/bin/env python3
"""words.py AGENT WORDS.blood: the server's instructions and its tools, as the released vulti-agent AGENT answers them, written into blood/helpers/agent/words.blood."""
import json, re, subprocess, sys, tempfile
agent, path = sys.argv[1:]
with tempfile.TemporaryDirectory() as d:
    p = subprocess.Popen([agent, "--dir", d, "mcp"], stdin=subprocess.PIPE, stdout=subprocess.PIPE, text=True, encoding="utf-8")
    def ask(i, method, params):
        p.stdin.write(json.dumps({"jsonrpc": "2.0", "id": i, "method": method, "params": params}) + "\n"); p.stdin.flush(); return json.loads(p.stdout.readline())["result"]
    said = ask(1, "initialize", {"protocolVersion": "2025-06-18", "capabilities": {}, "clientInfo": {"name": "words", "version": "1"}})["instructions"]
    tools = ask(2, "tools/list", {})["tools"]; p.stdin.close(); p.wait(20)
text = lambda s: '"' + s.replace("\\", "\\\\").replace('"', '\\"').replace("\n", "\\n").replace("$", "\\$") + '"'
s = open(path, encoding="utf-8").read()
s = re.sub(r'^const INSTRUCTIONS: str = .*$', lambda _: "const INSTRUCTIONS: str = " + text(said), s, flags=re.M)
i = s.index("const TOOLS: [str; "); j = s.index("\n]", i)
s = s[:i] + f"const TOOLS: [str; {len(tools)}] = [\n" + "\n".join("    " + text(json.dumps(t, ensure_ascii=False, separators=(",", ":"))) + "," for t in tools) + s[j:]
s = re.sub(r"// The server's instructions.*?\nnamespace", "// The server's instructions and its tools, word for word as the released vulti-agent has them:\n// written by harness-agent-net/scripts/words.py from its answers.\nnamespace", s, flags=re.S)
open(path, "w", encoding="utf-8").write(s)
