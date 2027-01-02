"""Three devices of one vault on three desktops of this computer, in one closed network; one of them is lost, a fourth takes its place, and the lost one turns up again.
  /usr/bin/python3.12 three.py INSTALLED [x11|wayland]     Lines name their row of reports/linux/released-rows.tsv. The codes go from screen to screen as pictures: no camera."""
import os, shutil, sys, tempfile, time
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__))); from people import One, end, ok, play, wait
APP, HOW = sys.argv[1] + "/bin/vulti-blood", (sys.argv[2:] or ["x11"])[0]; W = tempfile.mkdtemp(prefix="vthree"); NAME = "trio test one"
new = lambda h: One(HOW, f"{W}/{h}", h, APP); A, B, C = map(new, ("anna-pc", "bert-pc", "cleo-pc")); D = None
def make():
    for d in (A, B, C): d.tap("Continue", t=25); time.sleep(.4)
    A.tap("Add vault"); ok(2, "one, two or three devices, and three recommended", A.has("This computer and two phones. Recommended.", "This computer, a phone and an emergency key.", "This computer and a picture key.") and sum("ecommended" in x and x.startswith("This computer") for x in A.names()) == 1, A.names()); A.pick("This computer and two phones"); A.tap("Continue"); A.tap("Vault name"); A.type(NAME); A.tap("Vault name again"); A.type(NAME); A.tap("Create vault")
    ok(7, "the steps: who is here and who is missing", A.has("Step 1 of 3, tester@anna-pc, Joined", "Step 2 of 3, Second device, Waiting to join", "Step 3 of 3, Third device", wait=20)); B.tap("Scan"); B.scan(A)
    ok(7, "the second by its name, on both", A.has("Step 2 of 3, tester@bert-pc, Joined", wait=30) and B.has("Step 2 of 3, tester@bert-pc, Joined", "Step 3 of 3, Third device, Waiting to join", wait=10)); C.tap("Scan"); C.scan(A)
    ok(6, "a vault of three devices, with no key to keep", all(d.has("Filling in browsers", wait=40) for d in (A, B, C)))
def sync():
    ok(57, "each is linked to the two others", A.has("tester@bert-pc, tester@cleo-pc (local)", wait=30)); C.add("www.birch.example", "bob", "Test-2!birch lamp"); ok(166, "a login of one is on both others", A.row("birch.example", 20) and B.row("birch.example", 20))
def replace():
    global D
    C.it.terminate(); C.it.wait(); D = new("dora-pc"); D.tap("Continue", t=25); A.tap("Settings"); A.pick("Devices and activity"); A.tap("Add device"); ok(155, "it says what replacing does", A.says("Cancel") and any(n.startswith("Device. ") and "Replaces a lost device. The lost device can no longer unlock the vault." in n for n in A.names())); A.pick("Device. "); ok(155, "first the other device", A.says("Scan with your other device", 20)); time.sleep(1)
    if not B.there("Choose image", None, 6): B.tap("Scan")
    B.scan(A); ok(155, "then the new one", A.says("Now scan with the new device", 40)); D.tap("Scan"); D.scan(A); ok(156, "the new one is in", D.has("Filling in browsers", wait=60)); D.home(); ok(156, "and has what is in the vault", bool(D.row("birch.example", 30))); D.tap(D.row("birch.example")); ok(156, "its passwords too", D.password() == "Test-2!birch lamp"); A.home()
    A.tap("Settings"); A.pick("Devices and activity"); ok(155, "it stands in the lost one's place", A.has("tester@dora-pc, Synced") and not A.has("cleo-pc", wait=1))
def back():
    for d in (A, B, D): d.lock()
    C.begin(); C.there("Unlock", None, 25); time.sleep(3); C.tap("Unlock"); C.tap("Vault name"); C.type(NAME); C.tap("Unlock"); C.says("Scan with your other device", 20); time.sleep(1)
    if not B.there("Choose image", None, 2): B.tap("Scan")
    B.scan(C); ok(168, "the lost one turns up: it opens nothing any more", B.says("Not one of your devices", 20) and not C.there("Lock", None, 3)); B.home(); C.home()
    B.tap("Unlock"); B.tap("Vault name"); B.type(NAME); B.tap("Unlock"); B.says("Scan with your other device", 20); time.sleep(1)
    if not D.there("Choose image", None, 6): D.tap("Scan")
    D.scan(B); ok(13, "the two that are left open it with each other", B.says("Lock", 40) and D.says("Lock", 20))
play([make, sync, replace, back]); shutil.rmtree(W, True); end()
