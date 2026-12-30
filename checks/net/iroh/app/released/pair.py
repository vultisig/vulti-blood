"""An app of ours and the released app's engine as two devices of one vault, over iroh and tailcat alone:
../pair.sh IROH_RELAY python3 pair.py VULTI_UI WALK_FOLDER PEER_JAR JNA_JAR LIBS GO_PEER NEW_FOLDER iroh|both|tailcat|switch ours|theirs
near.sh python3 pair.py VULTI_UI WALK_FOLDER PEER_JAR JARS LIBS - NEW_FOLDER near|taken ours|theirs
LIBS: folders with the released libvulti_ffi, libvulti_net (../released.sh) and libtailcat, with colons. A code goes from one to the other as
the picture that a person would scan (zxing-cpp). `iroh`: tailcat's relay goes away once the released engine has its address, so every session
after that is iroh's. `both`: it stays, and whichever is first carries it. `tailcat`: our app
has no iroh. `switch`: as `iroh`, and our app's switch is turned off in the first session, which goes on; the next start has no iroh, so it opens
nothing. `near`: the local network alone, under the released app's own service name, each with a machine of its own (near.sh). `taken`: the
same, with 47823 taken on both, so each has to follow the port that the other says. `ours`: our app made the vault and
the released one is added; `theirs`: the other way round. CROWD=vn-iroh (../../src): 128 strangers hold our app's places
for iroh while the released one, a device of the vault by then, scans its code."""
import json
import os
import pathlib
import shutil
import subprocess
import sys
import threading
import time

import numpy
import zxingcpp
from PIL import Image

ui, walk, jar, jna, libs, go_peer, new, mode, whose = sys.argv[1:10]
NAMES = "use1-1 usw1-1 euc1-1 aps1-1".split()
CA = "/etc/ssl/certs/ca-certificates.crt"
V = "blood test one"
d = pathlib.Path(new).absolute()
d.mkdir()
bad = 0


def ok(what, good, why=""):
    global bad
    bad += not good
    print(("ok    " if good else "FAIL  ") + what + ("" if good and not why else f" ({why})"), flush=True)
    return good


local = mode in ("near", "taken")
if local:
    env_ours = {"VULTI_NET": "l", "VULTI_KIND": "_vulti._tcp", "VULTI_PORT": "47823"}
else:
    relay = subprocess.Popen([os.path.abspath(go_peer), "serve", "-file", str(d / "real.json")], stdin=subprocess.PIPE, stdout=open(d / "relay.txt", "wb"), stderr=subprocess.STDOUT)
    while not (d / "real.json").exists() or not (d / "real.json").read_bytes():
        time.sleep(0.1)
    real = json.load(open(d / "real.json"))
    (d / "root.pem").write_text(real["derp_tls_cert"])
    (d / "area.json").write_text(json.dumps({"RegionID": 900, "RegionCode": "test", "RegionName": "Test", "Nodes": [
        {"Name": "900a", "RegionID": 900, "HostName": "127.0.0.1", "IPv4": "127.0.0.1", "IPv6": "none", "STUNPort": -1, "DERPPort": real["derp_tls_port"]}]}))
    env_ours = {"VULTI_NET": "t" if mode == "tailcat" else "ti", "VULTI_AREA": str(d / "area.json"), "VULTI_ROOTS": str(d / "root.pem")}

# Both machines: a listener that has the port first, and counts who comes.
BLOCK = "import socket\ns = socket.create_server(('0.0.0.0', 47823))\nprint('up', flush=True)\nwhile True: s.accept(); print('came', flush=True)"
there = ["ip", "netns", "exec", "theirs"] if local else []
blocks = [subprocess.Popen([*w, sys.executable, "-c", BLOCK], stdout=subprocess.PIPE, text=True) for w in ([], there)] if mode == "taken" else []
for b in blocks:
    assert b.stdout.readline() == "up\n"

env = {k: v for k, v in os.environ.items() if "JAVA" not in k}
released = subprocess.Popen([*there, "java", f"-Djna.library.path={libs}", "-cp", f"{jar}:{jna}", "Peer", str(d / "area.json")], stdin=subprocess.PIPE, stdout=subprocess.PIPE, stderr=open(d / "released.err", "wb"),
                            text=True, env={**env, **({"VB_NEAR": "1"} if local else {}), "SSL_CERT_FILE": str(d / "root.pem"), "VN_CA": CA, "VN_RELAYS": ",".join(f"https://{n}.relay.n0.iroh.link./" for n in NAMES)})


def r(*a):
    released.stdin.write("\t".join(a) + "\n")
    released.stdin.flush()
    return released.stdout.readline().rstrip("\n")


class App:
    """A device of ours, a folder: one start of the app for each script, as its walks are."""

    def __init__(self, name, base=None):
        self.name, self.dir, self.n = name, d / name, 0
        shutil.copytree(base, self.dir) if base else self.dir.mkdir()

    def run(self, script, wait=True):
        self.n += 1
        f = d / f"{self.name}-{self.n}.txt"
        f.write_text(script.strip("\n") + "\n")
        self.log = d / f"{self.name}-{self.n}.log"
        self.p = subprocess.Popen(["timeout", "120", ui, "walk", str(self.dir), str(f)], stdout=open(self.log, "wb"), stderr=subprocess.STDOUT, env={
            **os.environ, "VULTI_NAME": "Ours", "VULTI_XFER": str(self.dir), "VULTI_LINK": str(d / "nobody"), **env_ours})
        return self.done() if wait else None

    def done(self):
        self.p.wait()
        t = self.log.read_text(errors="replace")
        return ok(f"  the app's own {t.count(chr(10) + 'ok  ') + t.startswith('ok  ')} steps", "\nFAIL" not in "\n" + t and "blood trap" not in t and self.p.returncode == 0,
                  "; ".join(x for x in t.splitlines() if x.startswith("FAIL") or "trap" in x)[:400] or (f"exit {self.p.returncode}" if self.p.returncode else ""))

    def code(self, name, limit=40):
        """The code the app shows, read from its picture."""
        end = time.time() + limit
        while time.time() < end:
            try:
                got = zxingcpp.read_barcodes(numpy.array(Image.open(self.dir / name).convert("L")))
                if got:
                    return got[0].text
            except (OSError, SyntaxError):
                pass
            time.sleep(0.05)
        return ""

    def show(self, name, text):
        m = numpy.array(zxingcpp.write_barcode(zxingcpp.BarcodeFormat.QRCode, text, 0, 0, 4))
        m = numpy.pad(numpy.kron(m, numpy.ones((6, 6), numpy.uint8)), 40, constant_values=255)
        Image.fromarray(m).save(self.dir / "x.png")
        os.rename(self.dir / "x.png", self.dir / name)


def crowd(code):
    """128 strangers at the iroh address that is in the code, for as long as the 15 s they are given."""
    vn = r("where", code)
    p = subprocess.Popen([os.environ["CROWD"], "crowd", vn, "140", "silent"], stdin=subprocess.PIPE, stdout=subprocess.PIPE, text=True, env={**os.environ, "CA": CA})
    held = p.stdout.readline().strip()
    ok("  128 strangers hold all the places there are for them", held == "held 128", held)
    return p


def by(answer):
    a = answer.split()
    return a[:1] == ["unlocked"] and (a[1] == {"switch": "iroh", "near": "Wi-Fi", "taken": "Wi-Fi"}.get(mode, mode) if mode != "both" else a[1] in ("iroh", "tailcat"))


def together(app, tag, start):
    """Both open: one unlock with each of the two showing the code, and changes both ways in each."""
    host = f"""
wait	locked	8
press	Unlock
wait	namefalse	3
type	Vault name	{V}
press	Unlock
wait	hosting	10
savekey	/x/{tag}h.png
wait	unlocked	40
waitentry	{tag}h-theirs.example	Theirs é 1	30
compare	{tag}h-theirs.example	kim	Theirs é 1	a note ✓
nav	add
sleep	0.7
type	#0	{tag}h-ours.example
type	#1	ada
type	#2	Ours é 1
type	#3	typed here ✓
press	Save
waitentry	{tag}h-ours.example	Ours, changed there	30
sleep	3
press	Lock
wait	locked	5
"""
    guest = f"""
wait	locked	8
waitfile	/x/{tag}g.png	30
drop	/x/{tag}g.png
wait	unlocked	40
waitentry	{tag}g-theirs.example	Theirs é 1	30
compare	{tag}g-theirs.example	kim	Theirs é 1	a note ✓
nav	add
sleep	0.7
type	#0	{tag}g-ours.example
type	#1	ada
type	#2	Ours é 1
type	#3	typed here ✓
press	Save
waitentry	{tag}g-ours.example	Ours, changed there	30
sleep	3
press	Lock
wait	locked	5
"""
    if mode == "switch":
        turn = """nav	settings
expect	iroh: first 	3
press	Use iroh as well as tailcat
nav	back
"""
        host = host.replace("nav	add\n", turn + "nav	add\n")
    n = start
    for who, script in (("h", host), ("g", guest)):
        t = tag + who
        app.run(script, wait=False)
        if who == "h":
            code = app.code(f"{t}.png")
            # A person needs some seconds; the script none, and then the released one may still know the last code's port alone.
            time.sleep(float(os.environ.get("SCAN_AFTER", 3)))
            c = crowd(code) if os.environ.get("CROWD") else None
            r("scan", code)
        else:
            app.show(f"{t}.png", r("host", V))
        a = r("unlocked")
        if mode == "switch" and who == "g":
            ok("the switch is kept", (app.dir / "settings/net.iroh.off").exists())
            app.p.wait()
            t = app.log.read_text(errors="replace")
            ok("the next start has no iroh: neither opens", a.startswith("no: ") and "FAIL wait unlocked" in t, a)
            continue
        if who == "h" and c:
            c.stdin.write("\n"), c.stdin.flush()
            left = c.stdout.readline().strip()
            ok("  they were there all the time", left == "kept 128", left)
        ok(f"{'the released one scans ours' if who == 'h' else 'ours scans the released one'}: both open", by(a), a)
        r("add", f"{t}-theirs.example", "kim", "Theirs é 1", "a note ✓")
        ok("  ours comes there", r("has", f"{t}-ours.example", "ada", "Ours é 1", "typed here ✓") == "true")
        ok("  and is changed there", r("edit", f"{t}-ours.example", "Ours, changed there") == "changed")
        app.done()
        n += 2
        ok(f"  {n} entries there", r("count") == str(n), r("count"))
        r("lock")


try:
    first = released.stdout.readline().strip()
    ok("the released engine is up with both ways", first == "open tailcat=true iroh=true", first)
    if not local:
        a = r("address")
        ok("it has an address with both in it", a == "true true", a)
    if mode in ("iroh", "switch"):
        relay.terminate()
        relay.wait()
        print("      tailcat's relay is gone", flush=True)

    if whose == "ours":
        print("A vault of ours, and the released one is its new device")
        one = App("one", pathlib.Path(walk) / "base")
        scripts = pathlib.Path(__file__).resolve().parents[5]
        one.run((scripts / "reports/handoff/mac/first-build-probe-3/scripts/login.txt").read_text().split("\ncompare")[0] + "\nend")
        one.run((scripts / "blood/ui_app/scripts/second.txt").read_text())
        one.run(f"""
wait	locked	8
press	Unlock
wait	keyopen	3
drop	/x/picture.png
wait	emergencyopen	20
type	Vault name	{V}
press	Open
wait	unlocked	10
waitquick	10
press	Add device
wait	showqr	10
savekey	/x/add.png
wait	emergencyformtrue	60
sleep	1
end
""", wait=False)
        r("scan", one.code("add.png"))
        a = r("made")
        ok("the released one is added", a == "made", a)
        one.done()
        together(one, "a", 2)
    else:
        print("A vault of the released one, and ours is its new device")
        one = App("one")
        one.run("""
wait	locked	8
waitfile	/x/add.png	30
drop	/x/add.png
wait	emergencyformtrue,unlocked,finished,failed	60
sleep	1
state
end
""", wait=False)
        one.show("add.png", r("setup", V))
        a = r("made")
        ok("ours is added", a == "made", a)
        one.done()
        together(one, "b", 0)
    if not local:
        print("      " + r("counts"), flush=True)
    for w, b in zip(("ours", "theirs"), blocks):
        b.kill()
        ok(f"47823 was taken on {w} all the time, and nobody went there", "came" not in (said := b.stdout.read()), said)
finally:
    r("counts") if released.poll() is None else None
    released.stdin.close()
    try:
        released.wait(10)
    except subprocess.TimeoutExpired:
        released.kill()
    for b in blocks:
        b.kill()
    if not local and relay.poll() is None:
        relay.terminate()
print(f"{bad} did not go well")
sys.exit(bad > 0)
