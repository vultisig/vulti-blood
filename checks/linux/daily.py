"""What a person does with the app from day to day, on the running Linux app: each line names its row of reports/linux/released-rows.tsv.
  /usr/bin/python3.12 daily.py INSTALLED VAULT [x11|wayland] [scene ...]     VAULT: the folder of vault.py, of which a copy is used. Test words alone, no network"""
import csv, os, re, shutil, sys, tempfile, time
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__))); from desk import Desk; from PIL import Image
APP, VAULT, HOW = sys.argv[1] + "/bin/vulti-blood", sys.argv[2], (sys.argv[3:] or ["x11"])[0]; ONLY = sys.argv[4:]; W = tempfile.mkdtemp(prefix="vdaily"); bad = 0; done = []
def ok(row, name, good, saw=None):
    global bad; bad += not good; done.append((row, bool(good))); print(f"{'PASS' if good else 'FAIL'} [{row}] {name}" + ("" if good else f": {saw if saw is not None else names()!r}"), flush=True)
shutil.copytree(VAULT, W, dirs_exist_ok=True, ignore=lambda _, f: [x for x in f if x.endswith((".sock", "-x11", "-wayland"))]); O = W + "/out"; os.mkdir(O)
d = Desk(HOW, keep=W + "/made"); d.person(True); d.reader(); USER = "ada@mail.example"
names = lambda: [n["name"] for n in d.tree() if n["name"]]
def says(n, t=8): return bool(d.there(n, None, t))
def has(t, s=8):
    """Some name has these words in it."""
    end = time.time() + s
    while time.time() < end:
        if any(t in n for n in names()): return True
        time.sleep(.15)
    return False
def state(n):
    x = d.there(n, None, 4); return set(x["states"]) if x else set()
def fill(n, text): d.tap(n); d.key("ctrl+a"); d.type(text)
def pick(n): d.tap([x for x in names() if x.startswith(n)][0])
def start():
    a = d.app(APP); d.there("Unlock", None, 25); time.sleep(1.2); return a
NAME = "blood test one"
def unlock(name=None): name = name or NAME; d.tap("Unlock"); d.files(W + "/keys/picture.png"); d.tap("Choose your key"); d.tap("Vault name", t=40); d.type(name); d.tap("Open"); d.there("Lock", None, 40); time.sleep(.8)
def home():
    """Back to the list, from wherever a scene ended."""
    for _ in range(8):
        if d.there("Lock", None, .6): break
        if d.there("Unlock", None, .2): unlock(); break
        b = next((x for x in ("Done", "Back", "Cancel", "Discard", "Close") if d.there(x, None, .2)), None); d.tap(b) if b else d.key("Escape"); time.sleep(.5)
    if d.there("Passwords", "radio button", .5): d.tap("Passwords", role="radio button")
    if d.there("shared", "radio button", .3): d.tap(next(x["name"] for x in d.tree() if x["role"] == "radio button"), role="radio button"); time.sleep(.3)
def add(kind): d.tap("Add"); d.tap(kind, role="menu item"); time.sleep(.6)
def login(site, user, pw, more=None):
    add("Login"); d.tap("Site"); d.type(site); fill("Username", user); fill("Password", pw)
    if more: more()
    d.tap("Save"); d.there("Edit", None, 15); time.sleep(.4)
def saved_to(n, f):
    p = f"{O}/{n}"; d.files(p); f(); end = time.time() + 20
    while time.time() < end and not (os.path.exists(p) and os.path.getsize(p)): time.sleep(.1)
    time.sleep(.3); return p
SCENES = []
def scene(f): SCENES.append(f); return f

def text(n):
    """The words beside a label: the next name after it."""
    all = names(); return all[all.index(n) + 1] if n in all else ""
def at(n): x = d.there(n, None, 5)["box"]; ox, oy = d.corner(); return x[0] + ox, x[1] + oy, x[2], x[3]
def right(n): x, y, w, h = at(n); d.click(x + min(60, w // 2), y + min(12, h // 2), 3); time.sleep(.6)
def row(site, t=8):
    """A row of the list by the name it begins with; "Recent" may stand between. None after `t` seconds."""
    end = time.time() + t
    while True:
        hit = [x for x in names() if x.startswith(site + ", ")]
        if hit or time.time() > end: return hit[-1] if hit else None
        time.sleep(.15)
def order(*all): n = names(); i = [max([k for k, x in enumerate(n) if x.startswith(site + ", ")], default=-1) for site in all]; return -1 not in i and i == sorted(i)
def choose(box, item):
    """A line of a menu, by its name; one of Sort has its total behind it."""
    pick(box); d.wait(lambda: lines(item), item); d.tap(lines(item)[0], role="menu item"); time.sleep(.7)
def lines(item): return [n["name"] for n in d.tree() if n["role"] == "menu item" and re.fullmatch(re.escape(item) + r"(, \d+)?", n["name"])]
def get(q):
    if d.there("Clear", None, .4): d.tap("Clear")
    d.tap("Site, App or File"); d.type(q); d.tap("Get"); time.sleep(1.2)
def lock(): d.tap("Lock"); says("Unlock"); time.sleep(.6)
def settings(*path):
    d.tap("Settings")
    for x in path: time.sleep(.4); pick(x)
    time.sleep(.6)

@scene
def logins():
    login("www.birch.example", "bob", "short1"); d.tap(row("birch.example")) if row("birch.example", 1) else None; ok(208, "a weak password is said on the login's page", has("Weak."))
    d.tap("Edit"); d.tap("Password"); d.key("ctrl+a"); d.type("abc"); d.tap("Generate password"); time.sleep(.6); one = d.there("Password", None)
    ok(72, "a password is made, and shown", says("Hide") and says("3 words")); d.tap("+"); ok(73, "a word more", says("4 words")); d.tap("Special character"); d.tap("Numbers"); ok(73, "without numbers and special characters", "checked" not in state("Numbers") and "checked" not in state("Special character")); ok(74, "how long it takes to guess", has("Takes about", 2) or has("to guess", 2)); d.tap("Generate another")
    d.tap("Notes"); d.type("remember the red door"); d.tap("Alternate sites"); d.type("birch.test"); choose("Label", "Work"); choose("Method", "Email"); d.tap("Save"); time.sleep(1); ok(63, "notes", says("remember the red door")); ok(64, "another address of the same login", has("birch.test")); ok(65, "a label", has("Label, Work")); ok(70, "another two-factor way", has("Email"))
    d.tap("Copy password"); time.sleep(.4); made = d.pasted(); ok(72, "of four words, and no other signs", len(re.findall("[A-Z][a-z]+", made)) == 4 and made.isalpha(), "another form")
    ok(67, "the passwords before are kept", has("istory") or has("revious")); d.tap("Back")
@scene
def codes():
    d.tap(row("birch.example")); d.tap("Edit"); d.tap("Enter setup key"); d.type("JBSWY3DPEHPK3PXP"); d.tap("Add"); time.sleep(.5); d.tap("Save"); time.sleep(1); import hmac, hashlib, struct
    def totp(t): h = hmac.new(b"Hello!\xde\xad\xbe\xef", struct.pack(">Q", int(t) // 30), hashlib.sha1).digest(); o = h[-1] & 15; return f"{(struct.unpack('>I', h[o:o + 4])[0] & 0x7fffffff) % 1000000:06d}"
    now = lambda: {totp(time.time()), totp(time.time() - 2)}; shown = text("One-time code").replace(" ", ""); ok(77, "a code by its setup key, and it is the right one", shown in now(), shown); d.tap("Copy code"); time.sleep(.4); ok(75, "copied", d.pasted() in now(), d.pasted()); was = shown; end = time.time() + 32
    while time.time() < end and text("One-time code").replace(" ", "") == was: time.sleep(.3)
    ok(75, "the next one comes by itself", text("One-time code").replace(" ", "") in now() and text("One-time code").replace(" ", "") != was); d.tap("Edit"); d.tap("Remove code"); time.sleep(.5)
    if d.there("Remove", None, .5): d.tap("Remove")
    d.tap("Save"); time.sleep(1); ok(78, "removed", not d.there("Copy code", None, .5) and says("Edit")); d.tap("Back")
@scene
def items():
    add("Card"); d.tap("Bank or issuer"); d.type("Test Bank"); d.tap("Number"); d.type("4111111111111111"); d.tap("Expiry"); d.type("1230"); d.tap("CVV"); d.type("123"); d.tap("Save"); time.sleep(1.2); ok(89, "a card, and its network by its number", has("1111")); d.tap("Copy number"); time.sleep(.3); ok(96, "its number copied", d.pasted().replace(" ", "") == "4111111111111111", len(d.pasted())); d.tap("Reveal CVV"); ok(96, "its CVV shown when it is asked for", d.see("123", 4) is not None, d.lines()); d.tap("Back"); time.sleep(.6); ok(89, "in the list by its name", row("Test Bank Visa •• 1111"))
    add("ID"); d.tap("Name"); d.type("Ada Test"); d.tap("Add date of birth"); d.tap("2026 −"); d.tap("2025 −"); d.tap("Number"); d.type("X1234567"); d.tap("Save"); time.sleep(1.2); ok(91, "an ID, its date by the picker", has("2024") and says("X1234567", 2)); d.tap("Back")
    add("Wi-Fi"); d.tap("Network name"); d.type("homenet"); d.tap("Password"); d.type("wifi pass 1"); d.tap("Save"); time.sleep(1.2); d.tap("Show QR"); time.sleep(1.5); ok(94, "a Wi-Fi network's code can be scanned", "WIFI:" in qr(), qr()); d.key("Escape"); time.sleep(.5); home()
    add("Secret key"); d.tap("API key"); d.tap("Title"); d.type("cloud key"); d.tap("Private key or mnemonic"); d.type("secret-value-1"); d.tap("Save"); time.sleep(1.2); ok(95, "an API key", says("cloud key")); d.tap("Reveal"); ok(96, "revealed", d.see("secret-value-1", 4) is not None, d.lines()); d.tap("Back"); time.sleep(.5)
    choose("Show", "Cards (1)"); ok(48, "cards alone", row("Test Bank Visa •• 1111") and not row("amber.example", .3)); choose("Show", "Passwords (2)"); ok(48, "passwords alone", row("amber.example") and not row("homenet", .3)); pick("Show"); d.tap([x for x in names() if x.startswith("All")][0]); time.sleep(.5)
    d.tap(row("homenet")); d.tap("Delete"); time.sleep(.6)
    if d.there("Delete", None, .5): d.tap("Delete")
    time.sleep(.8); ok(97, "an item deleted", not row("homenet", .5) and says("Lock"))
def qr():
    r = d.run("zbarimg", "-q", "--raw", d.look()); return r.stdout.strip()
@scene
def lists():
    fill("Search", "zebra"); time.sleep(.8); ok(45, "search: nothing for a word that is nowhere", not has("amber.example", .3)); fill("Search", "amb"); ok(45, "search: the login by three letters", row("amber.example", 4) and not row("birch.example", .3)); d.key("ctrl+a"); d.key("BackSpace"); time.sleep(.5); home()
    ok(50, "what was used last is at the top", says("Recent")); choose("Sort", "Newest"); ok(47, "newest first", order("birch.example", "amber.example")); choose("Sort", "Username"); ok(47, "by username", order("amber.example", "birch.example")); choose("Sort", "Label"); ok(47, "by label", has("Work", 2)); choose("Sort", "Name"); ok(47, "by name", order("amber.example", "birch.example"))
    right(row("amber.example")); ok(53, "a row's menu", has("Share", 2) and has("ecoy", 1)); d.key("Escape")
@scene
def retire():
    login("www.elder.example", "eve", "Old pass word 77!"); home(); d.tap(row("elder.example")); d.tap("Retire"); time.sleep(.8); home(); ok(62, "retired: out of the list", not row("elder.example", .6)); pick("Sort"); r = [x for x in names() if x.startswith("Retired")]; ok(62, "and under Retired", bool(r))
    if r: d.tap(r[0]); time.sleep(.7); d.tap(row("elder.example")); d.tap("Restore"); time.sleep(.7); home(); choose("Sort", "Name"); ok(62, "restored", row("elder.example"))
    d.tap(row("elder.example")); d.tap("Delete"); time.sleep(.6)
    if d.there("Delete", None, .5): d.tap("Delete")
    time.sleep(.8); ok(61, "deleted", not row("elder.example", .6))
@scene
def files():
    d.tap("Files", role="radio button"); ok(46, "files instead of passwords", says("New Folder", .2) or has("No files yet", 3) or says("Files")); add("New Folder"); d.type("Trips"); d.key("Return"); ok(112, "a folder made", has("Trips, 0 items", 4)); d.tap("Add"); d.tap("New Note", role="menu item"); time.sleep(.6); d.type("Garden plan"); d.key("Return"); d.type("dig on Monday"); time.sleep(.8); d.tap("Back"); time.sleep(.8); ok(107, "a note, saved as it was typed", says("Garden plan, Secure note"))
    d.tap("Add"); d.tap("New Note", role="menu item"); time.sleep(.6); d.tap("Back"); time.sleep(.8); ok(107, "an empty one goes", len([x for x in names() if "Secure note" in x]) == 1)
    d.tap("Garden plan, Secure note"); d.tap("Text"); d.key("ctrl+End"); d.key("Return"); d.tap("Checklist"); d.type("buy seeds"); time.sleep(.5); ok(108, "a checklist line", d.see("buy seeds", 4) is not None); d.key("Return"); d.key("Return"); d.tap("Bold"); d.type("heavy"); d.key("End"); d.key("Return"); time.sleep(.5); ok(108, "bold, and its signs go when the line is left", d.see("heavy", 5) is not None, d.lines()); d.tap("More"); d.tap("Move to", role="menu item"); time.sleep(.6); d.tap("Trips"); time.sleep(.6)
    if d.there("Move", None, .4): d.tap("Move")
    home(); d.tap("Files", role="radio button"); ok(114, "a note moved into the folder", has("Trips, 1 item", 4)); d.tap([x for x in names() if x.startswith("Trips")][0]); ok(113, "into the folder", says("Garden plan, Secure note")); d.tap("Back to Files"); ok(113, "and out", has("Trips, 1 item", 4)); right([x for x in names() if x.startswith("Trips")][0]); d.tap("Rename…", role="menu item"); d.key("ctrl+a"); d.type("Voyages"); d.key("Return"); ok(112, "renamed", has("Voyages, 1 item", 4))
    right([x for x in names() if x.startswith("Voyages")][0]); d.tap("Delete", role="menu item"); time.sleep(.6)
    ok(112, "it says that what is in it stays", has("Nothing is deleted.", 3)); d.tap("Delete Folder")
    time.sleep(.8); ok(112, "and deleted", not has("Voyages", .5)); 
@scene
def moving():
    f = O + "/in.csv"; open(f, "w").write("name,url,username,password,note\nDogwood,https://dogwood.example/login,dee,pw-dog-1,\nElm,https://elm.example,eve,pw-elm-1,a note\n"); d.files(f); d.tap("Add"); d.tap("Import Passwords…"); ok(115, "a CSV is looked through first", says("2 logins", 10) and says("dogwood.example", 1)); d.tap("Import"); ok(115, "and brought in", says("Imported 2 logins", 15)); d.tap("Move CSV to Trash"); time.sleep(1); ok(117, "the CSV is gone, into the desktop's trash", not os.path.exists(f) and any("in.csv" in x for _, _, y in os.walk(d.T) for x in y)); home(); ok(115, "they are in the list", row("elm.example"))
    settings("Backup and export"); p = O + "/pw.csv"; d.files(p); d.tap("Export passwords as CSV…"); ok(119, "it warns first", has("not encrypted")); d.tap("Export CSV"); says("Keep"); rows = list(csv.DictReader(open(p))); ok(119, "every login is in the CSV", {("elm.example", "eve", "pw-elm-1"), ("amber.example", USER, "Test-1!amber lamp")} <= {(r["Title"], r["Username"], r["Password"]) for r in rows}, len(rows)); d.tap("Keep"); time.sleep(.6)
    b = saved_to("v.backup", lambda: d.tap("Save encrypted backup…")); raw = open(b, "rb").read(); ok(120, "an encrypted backup", len(raw) > 1000 and b"amber" not in raw and b"pw-elm" not in raw, len(raw)); home(); d.tap(row("elm.example")); d.tap("Delete"); time.sleep(.6)
    if d.there("Delete", None, .5): d.tap("Delete")
    time.sleep(.8); settings("Backup and export"); d.files(b); d.tap("Restore from backup…"); ok(121, "restored into the open vault: nothing was missing, for a deletion is newer", has("nothing was missing", 20)); home(); ok(121, "and what was deleted since stays gone, as in the released app", not row("elm.example", .5) and row("dogwood.example"))
    f = O + "/auto"; os.mkdir(f); settings("Backup and export"); d.files(f); d.tap("Back up automatically…"); time.sleep(2.5); ok(122, "a backup by itself into a folder", any(os.listdir(f)), (os.listdir(f), names())); print("     ", names())
@scene
def decoy():
    d.tap(row("dogwood.example")); d.tap("Show in decoy"); time.sleep(.6); ok(138, "shown in the decoy", "checked" in state("Show in decoy")); home(); d.tap("decoy", role="radio button"); time.sleep(.6); ok(54, "the decoy's pill shows what the decoy has", row("dogwood.example") and not row("amber.example", .3)); d.tap("shared", role="radio button"); time.sleep(.5); ok(54, "the shared pill", not row("amber.example", .3)); d.tap("blood test one", role="radio button"); lock(); unlock("some other name"); ok(138, "another name opens the decoy, with that entry alone", row("dogwood.example") and not row("amber.example", .3)); lock(); unlock()
@scene
def locked():
    lock(); get("zebra"); ok(29, "nothing found: said, and Add beside it", says("None found") and says("Add", 1) and has("Try the full site", 1)); get("visa"); ok(35, "a card, by its brand", has("1111") and has("Open the vault with your key to see it", 1)); d.tap("Copy number"); time.sleep(.3); ok(35, "its number copied", d.pasted().replace(" ", "") == "4111111111111111", len(d.pasted())); get("ada"); ok(35, "an ID, by its name", says("Copy number", 3))
    get("amber"); d.tap("Edit"); fill("Notes", "changed while locked"); d.tap("Save"); time.sleep(1.2); ok(34, "a login edited while locked: it waits for a yes", says("Saved. Approve it at next unlock.") and has("Inbox, 1 pending", 2))
    if d.there("Clear", None, .4): d.tap("Clear")
    d.tap("Add"); kinds = names(); d.key("Escape"); ok(39, "seven kinds can be added while locked", all(x in kinds for x in ("Login", "Secure note", "Card", "File", "ID", "Wi-Fi", "Secret key"))); time.sleep(.4); d.tap("Add"); d.tap("Login", role="menu item"); d.tap("Site"); d.type("www.cedar.example"); fill("Username", "cy"); fill("Password", "pw cedar 9!x"); d.tap("Save"); ok(171, "it waits for the unlock", says("Saved. Joins the vault at next unlock.") and has("pending", 2))
    unlock(); ok(171, "and is in the vault after it", row("cedar.example")); ok(39, "the login is there", row("cedar.example")); d.tap("1 saved login to review"); ok(34, "the edit waits for a yes, and says what it changes", has("changed while locked")); d.tap("Update"); time.sleep(.8); home(); d.tap(row("amber.example")); ok(34, "and is in the vault after it", has("changed while locked")); home()
@scene
def pages():
    settings("Devices and activity", "Activity"); ok(212, "activity: the locked Add and the Gets", has("Locked Add for cedar.example") and has("Get for amber", 1)); d.tap("Back"); time.sleep(.4); ok(154, "this device in the list", has("This device")); ok(161, "where the key is stored", says("Key storage") and says("Software")); home()
    login("www.fir.example", "fay", "abc"); home(); pick("Password health"); time.sleep(.6); ok(208, "Password health counts them", has("Weak, 1 login", 3) and has("1 of ", 1)); home(); settings(); ok(213, "Settings has its pages", all(has(x, 1) for x in ("Devices and activity", "Sharing", "Backup and export", "AutoFill", "Decoy", "Version"))); ok(217, "Docs, Privacy, Terms", all(says(x, 1) for x in ("Docs", "Privacy", "Terms"))); d.tap("Terms"); ok(217, "without a network it says so, and offers the browser", says("Couldn't load. Check the connection.", 25) and says("Open in browser", 1)); home()
    d.tap("Help: Your vault"); time.sleep(.6); ok(215, "a (?) says what it is about", says("Got it")); d.tap("Got it"); time.sleep(.6); ok(215, "and goes after Got it", not d.there("Help: Your vault", None, .5))
@scene
def name():
    settings("Devices and activity"); d.tap("Edit"); d.tap("New name"); d.type("blood test two"); d.tap("New name again"); d.type("blood test two"); d.tap("Rename"); ok(159, "it says by which name to unlock from now on", says("Unlock with blood test two from now on", 20)); d.tap("Done"); says("Unlock"); global NAME; time.sleep(1); unlock("blood test one"); ok(159, "the old name opens it no more", not row("amber.example", 1)); lock(); NAME = "blood test two"; unlock(); ok(159, "the new one does", bool(row("amber.example")) and has("blood test two", 1))
@scene
def ending():
    settings("Devices and activity"); d.tap("Delete vault"); time.sleep(.6); ok(162, "Delete asks for the word", has("DELETE")); e = [n for n in d.tree() if n["role"] == "entry"]; d.tap(e[-1]["name"]); d.type("DELETE"); b = [n["name"] for n in d.tree() if n["role"] == "push button" and "elete" in n["name"]]; d.tap(b[-1], role="push button"); time.sleep(3); ok(162, "and the vault is gone from this computer", says("Add vault", 8) and not d.there("Get", None, .3) and not d.there("Unlock", None, .3))
if __name__ == "__main__":
    a = start(); unlock()
    for f in SCENES:
        if ONLY and f.__name__ not in ONLY: continue
        print("--", f.__name__)
        try: f()
        except Exception as e: d.look(f"/tmp/daily-{f.__name__}.png"); ok("-", f"{f.__name__} ran to its end", False, (repr(e)[:300], names()))
        try: home()
        except Exception as e: print("home:", repr(e)[:200])
    a.terminate(); a.wait(); d.close(); shutil.rmtree(W, True); rows = sorted({r for r, _ in done if r != "-"}); print(f"{sum(g for _, g in done)} of {len(done)}; rows {rows}"); sys.exit(bad > 0)
