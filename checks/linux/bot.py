"""A bot on a server of its own and the owner's running Linux app, in a closed network with a relay: it joins by the share code, asks for logins, gets what was allowed, and loses it.
The bot is the released app's own vulti-agent (26.9), by java from RELEASED/lib/app.
  /usr/bin/python3.12 bot.py INSTALLED RELAY RELEASED [x11|wayland]     As root. RELAY: as for share.py. Lines name their
row of reports/linux/released-rows.tsv."""
import json, os, shutil, subprocess as sp, sys, tempfile, time
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__))); import closed
RUN = closed.enter(sys.argv[2]); from people import Mcp, One, end, ok, play, wait
APP, HOW = sys.argv[1] + "/bin/vulti-blood", (sys.argv[4:] or ["x11"])[0]; W = tempfile.mkdtemp(prefix="vbot"); JAVA = ["java", "-cp", os.path.abspath(sys.argv[3]) + "/lib/app/*", "com.vulti.desktop.agent.AgentMainKt", "--dir", W + "/bot"]
A, B = (One(HOW, f"{W}/{h}", h, APP, own_net=False) for h in ("anna-pc", "bert-pc")); d = A; m = None; PW = "Test-2!birch lamp"; NAME = "bot test one"
def make():
    """The owner's vault, of two devices."""
    for x in (A, B): x.tap("Continue", t=25); time.sleep(.5)
    A.tap("Add vault"); A.pick("This computer, a phone and"); A.tap("Continue"); A.tap("Vault name"); A.type(NAME); A.tap("Vault name again"); A.type(NAME); A.tap("Create vault"); A.says("Scan with your other device", 20); time.sleep(.5); B.tap("Scan"); B.scan(A); ok(2, "a vault of two devices", A.has("Make an emergency key", wait=90) and B.has("Make an emergency key", wait=30))
    A.tap("Make key"); A.tap("Coast picture 2", t=30); B.has("Made on", wait=150); A.files(W + "/key.png"); A.tap("Save to Files"); time.sleep(1); A.tap("Check key"); A.files(W + "/key.png"); A.tap("Choose image"); A.has("Emergency key checked", wait=90)
def join():
    d.home(); d.add("www.amber.example", "ada@mail.example", "Test-1!amber lamp"); d.home(); d.add("www.birch.example", "bob", PW); d.home(); d.tap("Settings"); d.pick("Sharing"); d.tap("Show share code"); d.tap("Copy code", t=20); time.sleep(.5); code = d.pasted(); ok(145, "Copy code: the share code as text", len(code) > 40, len(code))
    p = d.start(*JAVA, "--name", "Test bot", "join", code, stdout=sp.PIPE, stderr=sp.STDOUT); ok(206, "the owner is asked, by the bot's name", d.has("Share with Test bot?", wait=60)); d.tap("Share", role="push button"); said = p.communicate(timeout=60)[0]; ok(206, "a bot has joined", "Shared by" in said, said[-400:])
    d.home(); d.tap("Settings"); d.pick("Sharing"); print("     ", d.names())
def share():
    global m
    d.pick("Everything"); time.sleep(1); d.home(); m = Mcp(d, *JAVA, "mcp"); m.hear(m.send("initialize", {"protocolVersion": "2025-06-18", "capabilities": {}, "clientInfo": {"name": "a test", "version": "1"}}), 60); m.send("notifications/initialized", note=True); t0 = time.time()
    ok(206, "the bot sees which logins there are", wait(lambda: "birch.example" in json.dumps(m.call("vulti_list")), 90), m.call("vulti_list")); print(f"      after {time.time() - t0:.0f} s", m.call("vulti_list")); t = m.call("vulti_get", site="birch.example"); ok(206, "and no password before it is allowed", PW not in json.dumps(t), t); print("     ", t)
def need(site, user): return m.ask("vulti_need_logins", logins=[{"site": site, "username": user}], purpose="use", reason="sign in for a test", wait_seconds=60)
def text(n, t=70): return "".join(c.get("text", "") for c in ((m.hear(n, t) or {}).get("result") or {}).get("content", []))
def declined():
    n = need("birch.example", "bob"); ok(206, "the owner sees who asks, for what and why", d.has("Test bot wants 1 login", "sign in for a test", "birch.example", wait=60)); ok(206, "on the other device too", B.has("Test bot wants 1 login", wait=20)); ok(206, "for a day, a week, a month or a year", d.has("1 day", "1 week", "1 month", "1 year")); time.sleep(1.5); d.tap("Decline"); s = text(n); ok(206, "Decline: it hears no", "eclined" in s, s); ok(206, "the other device's question goes", wait(lambda: not B.has("Test bot wants", wait=.1), 20))
    t = m.call("vulti_get", site="birch.example"); ok(206, "and has no password", PW not in json.dumps(t))
def allowed():
    time.sleep(1); n = need("birch.example", "bob"); ok(206, "asked again", d.has("Test bot wants 1 login", wait=60)); time.sleep(1.5); d.tap("1 week"); d.tap("Allow"); s = text(n); ok(206, "Allow: it hears yes", bool(s) and "eclined" not in s, s); print("     ", s[:300]); ok(206, "it has that password", wait(lambda: PW in json.dumps(m.call("vulti_get", site="birch.example")), 30), m.call("vulti_get", site="birch.example")); ok(206, "and not the other one", "Test-1!amber lamp" not in json.dumps(m.call("vulti_get", site="amber.example")))
def low():
    """The page's end in sight."""
    x, y, w, h = d.there("Test bot", "heading")["box"]
    for _ in range(12): d.wheel(x + 60, y + 300, 5)
    time.sleep(.6)
def page(): d.home(); d.tap("Settings"); d.pick("Sharing"); d.pick("Test bot"); time.sleep(.8)
def ended():
    page(); ok(207, "its page: Ask first, and what it uses until when", d.has("Ask first", "Using 1 login until", "End access")); low(); d.pick("End access"); time.sleep(.5); ok(207, "End access: the line goes", wait(lambda: not d.has("Using 1 login", wait=.1), 10)); ok(207, "and the bot has it no more", wait(lambda: PW not in json.dumps(m.call("vulti_get", site="birch.example")), 60), m.call("vulti_get", site="birch.example"))
def always():
    page(); d.pick("Always available, None") if d.has("Always available, None", wait=1) else d.tap("None"); time.sleep(.8); d.tap("amber.example, ada@mail.example"); time.sleep(.5); ok(207, "one login made always available: the bot has it without asking", wait(lambda: "Test-1!amber lamp" in json.dumps(m.call("vulti_get", site="amber.example")), 90), m.call("vulti_get", site="amber.example")); ok(207, "and that one alone", PW not in json.dumps(m.call("vulti_get", site="birch.example")))
    page(); d.tap("Always available", role="radio button"); ok(207, "the bot itself on Always available: every login", wait(lambda: PW in json.dumps(m.call("vulti_get", site="birch.example")), 90), m.call("vulti_get", site="birch.example"))
play([make, join, share, declined, allowed, ended, always], stay=(join,)); RUN.terminate(); shutil.rmtree(W, True); end()
