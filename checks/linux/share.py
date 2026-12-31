"""Two people on two desktops of one computer, in a closed network with a relay: one shares logins, a note and a file with the other, by the code on the screen.
  /usr/bin/python3.12 share.py INSTALLED VAULT VAULT2 RELAY [x11|wayland]     As root. VAULT, VAULT2: folders of vault.py with a vault each, not the same one; copies are used.
RELAY: relay/main.go, built with the go.mod of checks/net/derp. Lines name their row of reports/linux/released-rows.tsv."""
import os, shutil, sys, tempfile, time
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__))); import closed
RUN = closed.enter(sys.argv[4]); from people import One, end, ok, play, wait
APP, HOW = sys.argv[1] + "/bin/vulti-blood", (sys.argv[5:] or ["x11"])[0]; W = tempfile.mkdtemp(prefix="vshare")
def person(host, vault): shutil.copytree(vault, f"{W}/{host}", ignore=lambda _, f: [x for x in f if x.endswith((".sock", "-x11", "-wayland"))]); return One(HOW, f"{W}/{host}/made", host, APP, own_net=False)
A, B = person("anna-pc", sys.argv[2]), person("bert-pc", sys.argv[3])
def unlock(d): d.with_picture(f"{W}/{d.host}/keys/picture.png", "blood test one")
def give():
    unlock(A); A.tap("Add"); A.tap("Login", role="menu item"); A.tap("Site"); A.type("www.birch.example"); A.tap("Username"); A.type("bob"); A.tap("Password"); A.type("Test-2!birch lamp"); A.tap("Save"); time.sleep(1); A.home()
    A.pick("birch.example"); A.tap("Shared"); time.sleep(.5); ok(144, "one login is shared", "checked" in A.there("Shared")["states"]); A.home(); A.tap("Settings"); A.pick("Sharing"); ok(143, "what they get: this one alone", A.has("Logins, 1 of 2 shared") and A.says("Everything", 1)); A.tap("Show share code"); ok(145, "a share code, with Copy", A.says("Scan with their device", 15) and A.says("Copy code", 1))
    B.tap("Scan", t=25); B.scan(A); ok(146, "the owner is asked by whom", A.says("Share with tester@bert-pc?", 20) and A.says("Don't", 1)); A.tap("Don't"); ok(146, "Don't: nothing is given", B.has("Not shared", wait=10)); B.home(); A.home()
    A.tap("Settings"); A.pick("Sharing"); A.tap("Show share code"); A.says("Copy code", 15); B.tap("Scan"); B.scan(A); A.tap("Share", t=20); ok(148, "Share: it is there", B.says("Shared by tester@anna-pc", 20) and A.says("Shared with tester@bert-pc", 5))
    B.home(); B.get("birch"); ok(148, "found by Get on a computer that is locked, marked as shared", B.has("birch.example") and B.has("Copy password", wait=3)); B.tap("Copy password"); time.sleep(.4); ok(148, "with its password", B.pasted() == "Test-2!birch lamp"); B.get("amber"); ok(148, "and nothing that was not shared", not B.has("anna", "Shared", wait=1))
def member():
    A.home(); A.tap("shared", role="radio button"); ok(150, "the owner sees who has it, and a screen reader is told", A.has("tester@bert-pc, Device · Up to date")); A.tap("blood test one", role="radio button"); A.tap("Settings"); A.pick("Sharing"); ok(150, "in Settings: one person", A.has("tester@bert-pc")); A.pick("tester@bert-pc"); ok(150, "a page of their own", A.has("What tester@bert-pc gets") and A.says("Remove", 1)); A.home()
    B.home(); unlock(B); ok(54, "a pill of its own for what is shared with one", B.says("with me")); B.tap("with me"); ok(54, "with what it is and by whom", B.has("birch.example", "Shared by tester@anna-pc")); B.home()
def follow():
    A.home(); A.pick("birch.example"); A.tap("Edit"); A.tap("Password"); A.key("ctrl+a"); A.type("a newer one 3!"); A.tap("Save"); time.sleep(.6); A.home(); B.home(); B.tap("Lock"); B.says("Unlock"); t = time.time(); got = ""
    while time.time() - t < 100 and got != "a newer one 3!": time.sleep(10); B.get("birch"); B.has("Copy password", wait=2) and (B.tap("Copy password"), time.sleep(.4)); got = B.pasted()
    ok(147, "a change of the owner's follows by itself", got == "a newer one 3!", "not in 100 s"); print(f"      after {time.time() - t:.0f} s")
    B.get("birch"); B.tap("Edit"); B.tap("Notes"); B.key("ctrl+a"); B.type("from bert"); B.tap("Save"); ok(153, "a member's edit waits for the owner", B.has("tester@anna-pc gets it at their next unlock.")); t = time.time(); A.home(); came = A.has("to review", wait=40); print("      without an unlock:", came)
    if not came: A.tap("Lock"); unlock(A)
    A.tap("1 saved login to review", t=60); print(f"      after {time.time() - t:.0f} s"); ok(152, "it comes back to the owner, who sees what it changes", A.has("from bert")); A.tap("Update"); time.sleep(.8); A.home(); A.pick("birch.example"); ok(152, "and is in the vault after a yes", A.has("from bert"))
    A.home(); B.home(); B.tap("Add"); B.tap("Login", role="menu item"); time.sleep(.6); print("     ", B.names()); B.home()
def until(d, what, f, t=100):
    """What the other did is here after some seconds; said how many."""
    t0 = time.time()
    while time.time() - t0 < t:
        if f(): print(f"      {what}: after {time.time() - t0:.0f} s"); return True
        time.sleep(4)
    return False
def sharing(*page): A.home(); A.tap("Settings"); A.pick("Sharing"); [(time.sleep(.5), A.pick(x)) for x in page]; time.sleep(.5)
def kinds():
    A.home(); A.tap("Files", role="radio button"); A.tap("Add"); A.tap("New Note", role="menu item"); time.sleep(.6); A.type("Shed plan"); A.key("Return"); A.type("paint it red"); time.sleep(.8); A.tap("Back"); time.sleep(.6)
    open(W + "/doc.txt", "w").write("a file for bert\n" * 50); A.files(W + "/doc.txt"); A.tap("Add"); A.tap("File", role="menu item"); A.tap("Save", t=20); time.sleep(1.2); A.home(); A.tap("Passwords", role="radio button")
    sharing(); A.tap("Notes", role="toggle button"); time.sleep(.4); A.tap("Files", role="toggle button"); ok(143, "two kinds switched on: all of each", A.has("Notes, 1 of 1 shared", "Files, 1 of 1 shared", "Logins, 1 of 2 shared")); A.home(); B.home(); B.lock()
    ok(147, "a note is there by itself, on a locked computer", until(B, "the note", lambda: (B.get("Shed"), B.has("Shed plan", wait=2))[1])); ok(147, "and the file", until(B, "the file", lambda: (B.get("doc"), B.has("doc.txt", wait=2))[1])); B.files(W + "/got.txt"); B.tap("Save…"); ok(153, "a shared file saved from there is the owner's, byte for byte", wait(lambda: open(W + "/got.txt").read() == open(W + "/doc.txt").read(), 10))
def back():
    B.home(); B.get("Shed"); B.tap("Edit"); B.tap("Text"); B.key("ctrl+a"); B.type("paint it green"); B.tap("Save"); time.sleep(1); ok(153, "a member's edit of a note waits for the owner", B.has("tester@anna-pc gets it at their next unlock."))
    B.home(); B.tap("Add"); B.tap("Login", role="menu item"); B.tap("Shared by tester@anna-pc"); B.tap("Site"); B.type("www.cedar.example"); B.tap("Username"); B.type("bert"); B.tap("Password"); B.type("from-bert 44!"); B.tap("Save"); time.sleep(1); A.home(); A.lock(); unlock(A)
    ok(152, "a member's new login is the owner's by itself", until(A, "the login", lambda: any(x.startswith("cedar.example, bert") for x in A.names()))); A.pick("cedar.example"); time.sleep(.5); A.tap("Copy password"); time.sleep(.4); ok(152, "with its password, and shared", A.pasted() == "from-bert 44!" and "checked" in A.there("Shared")["states"]); A.home()
    ok(153, "the note's edit waits for a yes", until(A, "the note", lambda: A.has("to review", wait=1))); A.pick("1 saved"); time.sleep(.6); ok(153, "and shows what it changes", A.has("green")); A.tap("Update"); time.sleep(.8); A.home(); A.tap("Files", role="radio button"); A.tap("Shed plan, Secure note") if A.there("Shed plan, Secure note", None, 2) else A.pick("Shed plan"); time.sleep(.6); ok(153, "after the yes it is in the owner's note", A.see("green", 5) is not None, A.lines()); A.tap("Back"); A.tap("Passwords", role="radio button")
def less():
    sharing("tester@bert-pc"); A.pick("Same as everyone else"); time.sleep(.5); A.tap("Files", role="toggle button"); ok(150, "for this one no files, for the others as before", A.has("Files, 0 of 1 shared")); sharing(); ok(150, "the default stays", A.has("Files, 1 of 1 shared")); A.home()
    ok(150, "the file goes there", until(B, "no file", lambda: (B.get("doc"), B.says("None found", 2))[1])); B.get("Shed"); ok(150, "and the note stays", B.has("Shed plan"))
    sharing("tester@bert-pc", "Logins, "); A.pick("birch.example"); time.sleep(.5); A.home(); ok(144, "one login no more shared: it goes there", until(B, "no login", lambda: (B.get("birch"), B.says("None found", 2))[1])); B.get("cedar"); ok(144, "and the other stays", B.has("cedar.example"))
def remove():
    A.home(); A.tap("Settings"); A.pick("Sharing"); A.pick("tester@bert-pc"); time.sleep(.6); r = [x for x in A.names() if "emove" in x or "top sharing" in x]; A.tap(r[-1]); ok(151, "it says what stays there", A.has("Anything they copied or saved stays"))
    if A.there("Remove", "push button", .5): A.tap("Remove", role="push button")
    time.sleep(2); A.home(); t = time.time(); gone = False
    while time.time() - t < 100 and not gone: time.sleep(12); B.get("cedar"); gone = B.says("None found", 1.5)
    ok(151, "removed: Get finds it no more there", gone); print(f"      after {time.time() - t:.0f} s")
SCENES = [give, member, follow, kinds, back, less, remove]
play(SCENES); RUN.terminate(); shutil.rmtree(W, True); end()
