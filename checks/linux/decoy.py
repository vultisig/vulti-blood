"""The decoy vault and a new key, on the running Linux app: each line names its row of reports/linux/released-rows.tsv.
  /usr/bin/python3.12 decoy.py INSTALLED VAULT [x11|wayland]     VAULT: the folder of vault.py, of which a copy is used. Test words alone, no network"""
from daily import *
import daily
REAL, OTHER = daily.NAME, "some other name"
def opened(*yes, no=()): return all(row(s, 4) for s in yes) and not any(row(s, .3) for s in no)
def held(q):
    """Get, held for longer than half a second."""
    if d.there("Clear", None, .4): d.tap("Clear")
    d.tap("Site, App or File"); d.type(q); x, y, w, h = at("Get"); d.move(x + w // 2, y + h // 2); time.sleep(.1)
    if HOW == "x11": d.run("xdotool", "mousedown", "1"); time.sleep(.9); d.run("xdotool", "mouseup", "1")
    else: d.tell("down 1"); time.sleep(.9); d.tell("up 1")
    time.sleep(1.2)
def new_key(to):
    """Make a new key, from Settings to its end: the picture in two copies, one of them tried. The pages that it went through."""
    os.makedirs(to); seen = []; page = lambda: seen.append([n for n in names() if "blood test" not in n and OTHER not in n]); there = lambda f: d.wait(lambda: os.path.exists(f) and os.path.getsize(f), f)
    settings("Backup and export"); d.tap("Make a new key"); d.there("Dunes picture 3", None, 20); page(); d.tap("Dunes picture 3")
    d.files(to + "/picture.png"); d.tap("Save to Files", t=90); there(to + "/picture.png"); d.there("Save a second copy", None, 10); page(); d.files(to + "/second.png"); d.tap("Save a second copy"); there(to + "/second.png"); d.tap("Next"); d.there("Choose image", None, 10); page()
    d.files(to + "/second.png"); d.tap("Choose image"); d.wait(lambda: not d.there("Choose image", None, 0), "the check", 60); time.sleep(1.5); page(); return seen
def with_key(name, picture): d.tap("Unlock"); d.files(picture); d.tap("Choose your key"); d.tap("Vault name", t=40); d.type(name); d.tap("Open"); d.wait(lambda: d.there("Lock", None, 0), "the vault", 40); time.sleep(.8)
PAGES = ("Devices and activity", "Backup and export", "Decoy", "Sharing", "AutoFill")
def look_at():
    """What each page of Settings says, but for the vault's name and what differs by the trial's own counters."""
    got = {}; settings(); got["Settings"] = names()
    for p in PAGES: pick(p); time.sleep(.8); got[p] = names(); d.tap("Back"); time.sleep(.5)
    home(); return {k: [n.replace(REAL, "NAME").replace(OTHER, "NAME") for n in v] for k, v in got.items()}

def shown():
    login("www.birch.example", "bob", "Birch pass 5!"); home(); d.tap(row("birch.example")); d.tap("Show in decoy"); time.sleep(.6); ok(138, "a login's page: shown in the decoy", "checked" in state("Show in decoy")); home()
    login("www.elder.example", "eve", "Elder pass 5!"); home(); d.tap(row("elder.example")); d.tap("Retire"); time.sleep(.8); home()
    right(row("amber.example")); d.tap("Add to decoy", role="menu item"); time.sleep(.6); d.tap("decoy", role="radio button"); time.sleep(.5); ok(53, "a row's menu puts it into the decoy", opened("amber.example")); right(row("amber.example")); d.tap("Remove from decoy", role="menu item"); time.sleep(.6); ok(53, "and takes it out", opened("birch.example", no=["amber.example"])); d.tap(REAL, role="radio button"); time.sleep(.5)
    lock(); held("birch"); ok(30, "Get held: what the decoy shows is found", says("bob")); held("amber"); plain = lambda q: [n.replace(q, "QUERY") for n in names()]; no = plain("amber"); ok(30, "Get held: what it does not show is not", says("None found", 3) and USER not in repr(no)); held("zebra"); ok(30, "and it says the same as of a word that is nowhere", plain("zebra") == no, (no, names())); get("amber"); ok(30, "Get pressed finds it", says(USER)); d.tap("Clear")
def looks():
    unlock(); real = look_at(); lock(); unlock(OTHER); ok(140, "any other name opens a vault, with what the decoy shows", opened("birch.example", no=["amber.example"]) and says(OTHER, 1)); mine = look_at()
    for p in real: ok(140, f"{p}: the same words as in the vault", real[p] == mine[p], [x for x in real[p] + mine[p] if (x in real[p]) != (x in mine[p])])
    lock(); unlock("a third name"); ok(140, "a third name the same", opened("birch.example", no=["amber.example"])); lock()
def retired():
    unlock(OTHER); pick("Sort"); on = any(x == "Retired (1)" or x.startswith("Retired") for x in names()); d.key("Escape"); time.sleep(.4); ok(139, "a retired login is in the decoy without a word", on or row("elder.example", 1)); lock()
    unlock(); settings("Decoy"); S = [x for x in names() if x.startswith("Use retired logins as decoy")][0]; ok(139, "on by itself", "checked" in state(S)); d.tap(S); time.sleep(.6); ok(139, "turned off", "checked" not in state(S)); home(); lock(); unlock(OTHER); pick("Sort"); on = any(x.startswith("Retired") for x in names()); d.key("Escape"); ok(139, "then the decoy has it no more", not on and not row("elder.example", .5)); lock()
def activity():
    """As crates/vulti-core/src/activity.rs has it: a Get in the vault's list, and in the decoy's when the decoy shows that login; what is done in the decoy in its own, and in the vault's under "In the decoy vault"."""
    unlock(OTHER); login("www.fig.example", "flo", "Fig pass 5!"); home(); ok(141, "a login added in the decoy is there", opened("fig.example")); d.tap(row("fig.example")); d.tap("Show in decoy"); time.sleep(.6); home()
    settings("Devices and activity", "Activity"); n = names(); ok(141, "its own activity has what was done in it, and the Get of a login that it shows", "Decoy now shows 1 login" in n and "Get for birch" in n, n); ok(141, "and nothing of a login that it does not show, nor a word of another vault", not any("amber" in x or "In the decoy" in x or "3 logins" in x for x in n), n); home(); lock(); unlock(OTHER); ok(141, "kept over a lock", opened("fig.example", "birch.example")); lock()
    unlock(); ok(141, "the vault has not that login in its list", opened("amber.example", no=["fig.example"])); settings("Devices and activity", "Activity"); n = names(); ok(141, "and says what was done there as the decoy's", any(x.startswith("In the decoy vault: ") for x in n) and "Get for amber" in n, n); ok(141, "without the site", "fig" not in repr(n), n); home(); lock()
def owed():
    """After a new key the vault asks for a backup before anything else."""
    if not d.there("Save a backup…", None, 1.5): return False
    b = f"{W}/owed-{time.time()}.backup"; d.files(b); d.tap("Save a backup…"); d.wait(lambda: os.path.exists(b) and os.path.getsize(b), "the backup"); time.sleep(1)
    for x in ("Got it", "Not now", "Done", "Got it"):
        if d.there(x, None, .8): d.tap(x)
    return True
def for_show():
    global shown_pages; unlock(OTHER); shown_pages = new_key(W + "/show"); print("     ", shown_pages[-1]); ok(137, "in the decoy a new key takes its steps to the end", os.path.getsize(W + "/show/picture.png") > 1000); home(); lock()
    unlock(); ok(137, "the vault's own picture opens it as before", opened("amber.example")); lock()
    d.tap("Unlock"); d.files(W + "/show/picture.png"); d.tap("Choose your key"); time.sleep(6)
    if d.there("Vault name", None, 1): d.tap("Vault name"); d.type(REAL); d.tap("Open"); time.sleep(8)
    ok(137, "the picture made in the decoy does not open the vault", not row("amber.example", 1)); print("     ", names()); [d.key("Escape") for _ in (1, 2)]; home()
    if d.there("Lock", None, .5): lock()
def made_new():
    unlock(); mine = new_key(W + "/new"); ok(137, "the steps in the decoy were the same, word for word", mine == shown_pages, [(a, b) for a, b in zip(mine, shown_pages) if a != b]); print("     ", mine[-1]); home(); lock()
    with_key(OTHER, W + "/new/picture.png"); ok(140, "the decoy asks for the owed backup as the vault does", says("Save a backup…", 3)); lock()
    with_key(REAL, W + "/new/picture.png"); ok(131, "a backup is owed before anything else", owed()); ok(131, "the new picture opens the vault", opened("amber.example")); lock()
    d.tap("Unlock"); d.files(W + "/keys/picture.png"); d.tap("Choose your key"); time.sleep(6)
    if d.there("Vault name", None, 1): d.tap("Vault name"); d.type(REAL); d.tap("Open"); time.sleep(8)
    ok(131, "the old one opens it no more", not row("amber.example", 1)); print("     ", names()); d.key("Escape")
    for _ in range(4):
        if d.there("Get", None, .5): break
        b = next((x for x in ("Got it", "Cancel", "Back", "Lock") if d.there(x, None, .2)), None); d.tap(b) if b else d.key("Escape"); time.sleep(.5)
def gone():
    with_key(OTHER, W + "/new/picture.png"); owed(); before = files_of(); settings("Devices and activity"); d.tap("Delete vault"); time.sleep(.6); e = [n for n in d.tree() if n["role"] == "entry"]; d.tap(e[-1]["name"]); d.type("DELETE"); b = [n["name"] for n in d.tree() if n["role"] == "push button" and "elete" in n["name"]]; d.tap(b[-1], role="push button"); time.sleep(3)
    ok(142, "deleted from the decoy: no vault is left on this computer", says("Add vault", 8) and not d.there("Unlock", None, .3)); after = files_of(); own = [f for f in before if not f.endswith(".lock") and not any(x in f for x in ("Vulti Extension", "/settings/", "get.throttle", "main/device-name"))]; same = [f for f in own if before[f] == after.get(f)]; ok(142, "no file of the vault is as it was", len(own) > 5 and not same, (len(own), same)); print(f"      {len(own)} files of the vault before; of them there still, with other bytes:", [f for f in own if f in after])
    global a; a.terminate(); a.wait(); a = d.app(APP); good = says("Welcome to Vulti", 25) and not d.there("Unlock", None, .5); good or d.look("/tmp/decoy-start.png"); ok(142, "nor after another start", good, (a.poll(), names(), open(d.T + "/err").read()[-500:]))
# Not the vault's: locks, the browser extension, the settings, the limit of Gets, the computer's own name.
def files_of():
    """Every file of the app's own, by its bytes."""
    import hashlib; r = {}
    for p, _, fs in os.walk(W + "/made"):
        for f in fs:
            q = os.path.join(p, f)
            if "vulti" in q.lower() and os.path.isfile(q): r[os.path.relpath(q, W + "/made")] = hashlib.sha256(open(q, "rb").read()).hexdigest()
    return r
a = start(); unlock()
for f in (shown, looks, retired, activity, for_show, made_new, gone):
    if ONLY and f.__name__ not in ONLY: continue
    print("--", f.__name__, flush=True)
    try: f()
    except Exception as e: d.look(f"/tmp/decoy-{f.__name__}.png"); ok("-", f"{f.__name__} ran to its end", False, (repr(e)[:300], names())); break
a.terminate(); a.wait(); d.close(); shutil.rmtree(W, True); print(f"{sum(g for _, g in done)} of {len(done)}; rows {sorted({r for r, _ in done if r != '-'})}"); sys.exit(daily.bad > 0)
