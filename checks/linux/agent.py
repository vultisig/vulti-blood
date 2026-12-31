"""An agent at the open vault of the running Linux app, by the bundled vulti-mcp as Claude Code or Codex starts it: asked for, allowed, used, ended.
  /usr/bin/python3.12 agent.py INSTALLED VAULT [x11|wayland]     VAULT: the folder of vault.py, of which a copy is used. Test words alone, no network, no browser: what needs a site's
form is refused, and that is looked at. Lines name their row of reports/linux/released-rows.tsv."""
import json, os, re, select, shutil, subprocess as sp, sys, tempfile, time
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__))); from people import One, end, ok, play, wait
B, VAULT, HOW = sys.argv[1] + "/bin/", sys.argv[2], (sys.argv[3:] or ["x11"])[0]; W = tempfile.mkdtemp(prefix="vagent"); SECRETS = ("Test-1!amber lamp", "Test-2!birch lamp")
shutil.copytree(VAULT, W, dirs_exist_ok=True, ignore=lambda _, f: [x for x in f if x.endswith((".sock", "-x11", "-wayland"))]); d = One(HOW, W + "/made", "anna-pc", B + "vulti-blood"); said = []
class Mcp:
    """The helper on its two pipes; every byte that it says is kept in `said`."""
    def __init__(s): s.p = d.start(B + "vulti-mcp", stdin=sp.PIPE, stdout=sp.PIPE, bufsize=1); s.n = 0; s.left = b""
    def send(s, method, params=None, note=False):
        o = {"jsonrpc": "2.0", "method": method, "params": params or {}}
        if not note: s.n += 1; o["id"] = s.n
        s.p.stdin.write(json.dumps(o) + "\n"); s.p.stdin.flush(); return s.n
    def hear(s, n, t=30):
        stop = time.time() + t
        while time.time() < stop:
            while b"\n" in s.left:
                line, s.left = s.left.split(b"\n", 1); said.append(line.decode()); o = json.loads(line)
                if o.get("id") == n: return o
            if select.select([s.p.stdout], [], [], .5)[0]: s.left += os.read(s.p.stdout.fileno(), 65536)
        return None
    def ask(s, name, **a): return s.send("tools/call", {"name": name, "arguments": a})
    def call(s, name, **a):
        """(what it said as an object or a text, whether it is an error)"""
        r = (s.hear(s.ask(name, **a)) or {}).get("result", {}); t = "".join(c.get("text", "") for c in r.get("content", []))
        try: t = json.loads(t)
        except ValueError: pass
        return t, bool(r.get("isError"))
m = None
def connect():
    global m
    d.with_picture(W + "/keys/picture.png", "blood test one"); d.add("www.birch.example", "bob", SECRETS[1]); d.home(); m = Mcp(); r = m.hear(m.send("initialize", {"protocolVersion": "2025-06-18", "capabilities": {}, "clientInfo": {"name": "a test agent", "version": "1"}})); m.send("notifications/initialized", note=True)
    ok(198, "the bundled helper answers as a server of tools", r["result"]["serverInfo"]["name"] == "vulti"); t = m.hear(m.send("tools/list"))["result"]["tools"]; ok(198, "with its tools", {"vulti_request_access", "vulti_list_logins", "vulti_start_rotation", "vulti_end_session"} <= {x["name"] for x in t}, len(t))
    t, bad = m.call("vulti_list_logins"); ok(199, "before it was allowed it gets nothing", bad and "birch" not in json.dumps(t), t)
def refuse():
    n = m.ask("vulti_request_access", reason="change weak passwords"); ok(199, "the person is asked, in the agent's words, and nothing is ticked", d.has("Let an agent work on your logins?", "change weak passwords", "0 of 2")); time.sleep(1.5); d.tap("Cancel"); r = m.hear(n); ok(199, "Cancel: it is told no", bool(r["result"].get("isError")), r); t, bad = m.call("vulti_list_logins"); ok(199, "and gets nothing still", bad, t)
def allow():
    global I
    n = m.ask("vulti_request_access", reason="change weak passwords"); d.says("Allow", 10); time.sleep(1.5); d.tap("birch.example, bob"); time.sleep(.3); ok(199, "one of two ticked", d.has("1 of 2")); ok(199, "for how long", d.has("For, 1 hour")); d.tap("Allow"); r = m.hear(n); ok(199, "it is told yes", r and not r["result"].get("isError"), r); d.home(); print("     ", d.names())
    t, bad = m.call("vulti_list_logins"); j = json.dumps(t); ok(199, "it sees that one login and no other", not bad and "birch.example" in j and "amber" not in j, t); I = re.search(r'"login_id": "([^"]+)"', j).group(1); ok(200, "the app says that an agent has access, with End", d.has("gent", wait=3) and d.says("End", 1))
def sort():
    t, bad = m.call("vulti_set_label", login_id=I, label="work"); ok(203, "a label", not bad, t); t, bad = m.call("vulti_note", login_id=I, add="seen by the agent"); ok(203, "a line in the notes", not bad, t); t, bad = m.call("vulti_set_second_factor", login_id=I, second_factor="email", second_factor_detail="b...@mail.example"); ok(203, "the other second factor", not bad, t)
    t, bad = m.call("vulti_set_username", login_id=I, username="robert"); ok(203, "the username", not bad, t); d.tap(d.row("birch.example")); ok(203, "all of it is on the login's page", d.has("Label, Work", "seen by the agent", "Email", "robert")); d.home()
    t, bad = m.call("vulti_add_secret", type="API key", title="made by the agent", text="sk-from-the-agent"); ok(204, "a secret key added", not bad, t); ok(204, "it is in the list", bool(d.row("made by the agent")))
def rotate():
    t, bad = m.call("vulti_start_rotation", login_id=I); ok(201, "a new password is made and held, and not said", not bad and "rotation_id" in json.dumps(t) and '"password":' not in json.dumps(t), t); r = t["rotation_id"]; print("     ", json.dumps(t)[:400]); t, bad = m.call("vulti_commit_rotation", rotation_id=r); ok(201, "it cannot be made the login's before a site's form had it", bad, t)
    t, bad = m.call("vulti_arm_fill", rotation_id=r, form="login"); ok(201, "the next sign-in is armed", not bad, t); t, bad = m.call("vulti_rotation_status", rotation_id=r); ok(201, "its state", not bad and "armed" in json.dumps(t), t); t, bad = m.call("vulti_list_pending"); ok(205, "it waits among the pending saves", not bad and "birch" in json.dumps(t), t); t, bad = m.call("vulti_abort_rotation", rotation_id=r); ok(201, "given up", not bad, t)
    d.tap(d.row("birch.example")); ok(201, "the login has its old password", d.password() == SECRETS[1]); d.home(); t, bad = m.call("vulti_start_rotation", login_id="no such login"); ok(199, "a login that was not allowed is not touched", bad, t)
def over():
    d.tap("End"); time.sleep(1); print("     ", [x for x in d.names() if "gent" in x or x == "End"]); t, bad = m.call("vulti_list_logins"); ok(200, "ended by the person: it gets nothing any more", bad, t); every = "".join(said); ok(198, "no password was ever said to it", not any(x in every for x in SECRETS)); d.lock(); t, bad = m.call("vulti_request_access", reason="again"); ok(199, "locked: it is told so and nobody is asked", bad and not d.has("Let an agent", wait=1), t)
play([connect, refuse, allow, sort, rotate, over]); shutil.rmtree(W, True); end()
