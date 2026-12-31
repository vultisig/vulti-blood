"""Two people on two desktops of one computer, in a closed network with a relay: one shares logins, a note and a file with the other, by the code on the screen.
  /usr/bin/python3.12 share.py INSTALLED VAULT VAULT2 RELAY [x11|wayland]     As root. VAULT, VAULT2: folders of vault.py with a vault each, not the same one; copies are used.
RELAY: relay/main.go, built with the go.mod of checks/net/derp. Lines name their row of reports/linux/released-rows.tsv."""
import os, shutil, sys, tempfile, time
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__))); import closed
RUN = closed.enter(sys.argv[4]); from people import One, end, ok, play
APP, HOW = sys.argv[1] + "/bin/vulti-blood", (sys.argv[5:] or ["x11"])[0]; W = tempfile.mkdtemp(prefix="vshare")
def person(host, vault): shutil.copytree(vault, f"{W}/{host}", ignore=lambda _, f: [x for x in f if x.endswith((".sock", "-x11", "-wayland"))]); return One(HOW, f"{W}/{host}/made", host, APP, own_net=False)
A, B = person("anna-pc", sys.argv[2]), person("bert-pc", sys.argv[3])
def unlock(d): d.with_picture(f"{W}/{d.host}/keys/picture.png", "blood test one")
def give():
    unlock(A); A.tap("Add"); A.tap("Login", role="menu item"); A.tap("Site"); A.type("www.birch.example"); A.tap("Username"); A.type("bob"); A.tap("Password"); A.type("Test-2!birch lamp"); A.tap("Save"); time.sleep(1); A.home()
    A.pick("birch.example"); A.tap("Shared"); time.sleep(.5); ok(144, "one login is shared", "checked" in A.there("Shared")["states"]); A.home(); A.tap("Settings"); A.pick("Sharing"); ok(143, "what they get: this one alone", A.has("Logins, 1 of 2 shared") and A.says("Everything", 1)); A.tap("Show share code"); ok(145, "a share code, with Copy and Send", A.says("Scan with their device", 15) and A.says("Copy code", 1) and A.says("Send code…", 1))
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
def remove():
    A.home(); A.tap("Settings"); A.pick("Sharing"); A.pick("tester@bert-pc"); time.sleep(.6); r = [x for x in A.names() if "emove" in x or "top sharing" in x]; A.tap(r[-1]); ok(151, "it says what stays there", A.has("Anything they copied or saved stays"))
    if A.there("Remove", "push button", .5): A.tap("Remove", role="push button")
    time.sleep(2); A.home(); t = time.time(); gone = False
    while time.time() - t < 100 and not gone: time.sleep(12); B.get("birch"); gone = B.says("None found", 1.5)
    ok(151, "removed: Get finds it no more there", gone); print(f"      after {time.time() - t:.0f} s")
SCENES = [give, member, follow, remove]
play(SCENES); RUN.terminate(); shutil.rmtree(W, True); end()
