"""One person, one device: what daily.py leaves of the kinds: a note's formats and its menu, private and SSH keys, a label of one's own, a reused password, each kind chosen alone, and
each kind saved while the vault is locked and found after the unlock.
  /usr/bin/python3.12 kinds.py INSTALLED VAULT [x11|wayland]     VAULT: the folder of vault.py, of which a copy is used. Test words alone. Lines name their row of
reports/linux/released-rows.tsv."""
import json, os, shutil, sys, tempfile, time
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__))); from people import Mcp, One, end, ok, play, wait
W = tempfile.mkdtemp(prefix="vkinds"); shutil.copytree(sys.argv[2], W, dirs_exist_ok=True, ignore=lambda _, f: [x for x in f if x.endswith((".sock", "-x11", "-wayland"))])
d = One((sys.argv[3:] or ["x11"])[0], W + "/made", "anna-pc", sys.argv[1] + "/bin/vulti-blood"); PW = "Test-1!amber lamp"
def fill(**k):
    for n, x in k.items(): d.tap(n.replace("_", " ")); d.type(x)
def add(kind): d.home(); d.tap("Add"); d.tap(kind, role="menu item"); time.sleep(.6)
def save(): d.tap("Save"); time.sleep(1.2)
def names(): return [x for x in d.names() if ", " in x or "•" in x]
def note():
    d.with_picture(W + "/keys/picture.png", "blood test one"); d.tap("Files", role="radio button"); d.tap("Add"); d.tap("New Note", role="menu item"); time.sleep(.6); d.type("Formats"); d.key("Return")
    for button, word in (("Heading", "head"), ("Bold", "fat"), ("Italic", "slant"), ("Strikethrough", "gone"), ("Checklist", "todo"), ("Bulleted list", "dot"), ("Numbered list", "first"), ("Quote", "said"), ("Code", "print"), ("Table", None)):
        d.tap(button); time.sleep(.3)
        if word: d.type(word); d.key("End"); d.key("Return"); d.key("Return"); time.sleep(.2)
    d.key("ctrl+a"); d.key("ctrl+c"); time.sleep(.4); s = d.pasted(); want = "Formats\n# head\n\n**fat**\n\n*slant*\n\n~~gone~~\n\n- [ ] todo\n- dot\n1. first\n> said\n`print`\n\n| Column | Column |\n| --- | --- |\n|  |  |\n"
    ok(108, "ten formats, each by its button", s == want, s); time.sleep(.6); d.tap("Back"); time.sleep(.8); d.tap("Formats, Secure note"); time.sleep(.6); ok(108, "opened again: the signs are not shown", d.see("head", 4) is not None and "**" not in d.lines(), d.lines())
    d.tap("More"); was = "selected" in d.there("Show in decoy")["states"]; d.tap("Show in decoy", role="menu item"); time.sleep(.6); d.tap("More"); ok(111, "shown in the decoy: the menu has it ticked", not was and "selected" in d.there("Show in decoy")["states"], was); d.key("Escape"); time.sleep(.3); d.tap("More"); d.tap("Delete", role="menu item"); time.sleep(.6)
    if d.there("Delete", None, .5): d.tap("Delete")
    ok(111, "deleted", wait(lambda: "Formats, Secure note" not in d.names(), 5)); d.home(); d.tap("Passwords", role="radio button")
def keys():
    add("Secret key"); fill(Title="cold wallet", Public_key_or_address="0xabc", Private_key_or_mnemonic="test words not a key", Passphrase="one two"); save(); ok(95, "a private key with its address", d.has("cold wallet", "0xabc")); d.home()
def labels():
    d.home(); d.tap(d.row("amber.example")); d.tap("Edit"); d.pick("Label"); d.tap("Your own…"); time.sleep(.6); d.tap("Label", role="entry"); d.type("Boat"); d.tap("Use"); time.sleep(.5)
    save(); ok(65, "a label of one's own", d.has("Boat")); d.home()
def reused():
    d.add("www.twin.example", "ada", PW); d.home(); d.pick("Password health"); time.sleep(1.5); ok(208, "one password at two sites is said, with the count", d.has("eused", wait=10)); helper = os.path.abspath(sys.argv[1]) + "/bin/vulti-mcp"; ok(198, "the text for an agent names this app's own helper by its whole path", d.has(f"claude mcp add --scope user vulti -- {helper}\n"), [x for x in d.names() if "mcp add" in x]); d.tap("Copy prompt"); time.sleep(.5); s = d.pasted(); ok(198, "and is copied whole", helper in s and "Vulti is unlocked." in s, s[:300])
    if shutil.which("claude"):
        # Claude Code itself, in a home of its own, given the very line.
        line = next(x.split("Run this in a terminal: ")[1] for x in s.split("\n") if "Run this in a terminal: " in x); os.makedirs(W + "/claude"); env = dict(HOME=W + "/claude", CLAUDE_CONFIG_DIR=W + "/claude", CLAUDECODE="")
        inside = ("nsenter", "-t", str(One.net), "-n", "env", *[f"{k}={v}" for k, v in env.items()], "sh", "-c"); a = d.run(*inside, line, timeout=60); ok(198, "Claude Code takes the line", a.returncode == 0, (a.stdout, a.stderr[-300:]))
        # It asks a person whether it may start one; so what it wrote down is started here.
        c = json.load(open(W + "/claude/.claude.json"))["mcpServers"]["vulti"]; m = Mcp(d, c["command"], *c.get("args", [])); r = m.hear(m.send("initialize", {"protocolVersion": "2025-06-18", "capabilities": {}, "clientInfo": {"name": "t", "version": "1"}})); ok(198, "and what it will start is answered by the app", bool(r) and r["result"]["serverInfo"]["name"] == "vulti", (c, r)); m.p.terminate()
    d.home()
def locked():
    d.lock()
    for kind, what in (("Secure note", dict(Title="L note", Text="written while locked")), ("Card", dict(Bank_or_issuer="L Bank", Number="5555555555554444", Expiry="1131")), ("ID", dict(Name="L Person", Number="L123")), ("Wi-Fi", dict(Network_name="L net", Password="wifi pass 9")), ("Secret key", dict(Title="L key", Private_key_or_mnemonic="test words"))):
        d.home(); d.tap("Add"); d.tap(kind, role="menu item"); time.sleep(.5); fill(**what); save(); s = d.names(); ok(39, f"{kind}: saved while locked", not d.there("Save", None, .3), s)
    ok(39, "five wait for the unlock, and it says so", d.has("Inbox, 5 pending", "Joins the vault at next unlock.")); d.home(); d.with_picture(W + "/keys/picture.png", "blood test one"); time.sleep(1.5); ok(39, "unlocked: the four are in the list", d.has("L net, Wi-Fi", "L Bank Mastercard •• 4444", "L key, Secret key", "L, ID")); d.tap("Files", role="radio button"); ok(39, "and the note among the files", d.has("L note, Secure note"))
    d.tap("Passwords", role="radio button")
    for kind, there in (("Cards", "L Bank"), ("IDs", "L, ID"), ("Wi-Fi", "L net"), ("Secret keys", "cold wallet")):
        d.tap("Show"); time.sleep(.5); d.pick(kind); time.sleep(.7); s = [x for x in d.names() if ", " in x or "••" in x]; ok(48, f"{kind} alone", any(x.startswith(there) for x in s) and not any("amber.example" in x for x in s), s)
play([note, keys, labels, reused, locked]); shutil.rmtree(W, True); end()
