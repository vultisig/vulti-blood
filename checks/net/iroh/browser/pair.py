"""The wasm app in a browser and another device, one vault, by iroh's relays:
../app/pair.sh IROH_RELAY python3 pair.py PAGE_FOLDER NEW_FOLDER ours VULTI_UI WALK_FOLDER       our app, whose vault it is; `pages`: the page's vault
../app/pair.sh IROH_RELAY python3 pair.py PAGE_FOLDER NEW_FOLDER released PEER_JAR JARS LIBS GO_PEER    the released app's engine (../app/released)
The codes go from one to the other as pictures: the page's is read off its canvas. NODE: node with playwright. PUBLIC=1 ../app/by_proxy.py python3 pair.py ... ours ...:
iroh's own relays, once, and without the part where they say nothing."""
import json
import os
import pathlib
import shutil
import signal
import subprocess
import sys
import time

import numpy
import zxingcpp
from PIL import Image

here = pathlib.Path(__file__).resolve().parent
page_folder, new, who, *rest = sys.argv[1:]
d = pathlib.Path(new).absolute()
d.mkdir()
bad = total = 0
public = os.environ.get("PUBLIC") == "1"


def ok(what, good, why=""):
    global bad, total
    total += 1
    bad += not good
    print(("ok    " if good else "FAIL  ") + what + ("" if good and not why else f" ({str(why)[:500]})"), flush=True)
    return good


class Line:
    """A program that answers each line with one."""

    def __init__(self, args, name, **env):
        self.p = subprocess.Popen(args, stdin=subprocess.PIPE, stdout=subprocess.PIPE, stderr=open(d / f"{name}.err", "wb"), text=True, env={**os.environ, **env})

    def __call__(self, *a):
        self.p.stdin.write("\t".join(a) + "\n")
        self.p.stdin.flush()
        return self.p.stdout.readline().rstrip("\n")

    def end(self):
        self.p.stdin.close()
        try:
            self.p.wait(15)
        except subprocess.TimeoutExpired:
            self.p.kill()


page = Line(["node", str(here / "page.js"), page_folder], "page", **({} if public else {"LOCAL": "1"}))


def to_relays():
    """Connections to port 443 that there are, or were a minute ago: a page's WebSockets are told of by nobody else."""
    return sum(l.split()[2].endswith(":01BB") for f in ("tcp", "tcp6") if os.path.exists(f"/proc/net/{f}") for l in open(f"/proc/net/{f}").readlines()[1:])


def relays(signal):
    """To the relays of this run's own network alone."""
    mine = os.readlink("/proc/self/ns/net")
    for p in pathlib.Path("/proc").glob("[0-9]*"):
        try:
            if (p / "comm").read_text().strip() == "iroh-relay" and os.readlink(p / "ns/net") == mine:
                os.kill(int(p.name), signal)
        except OSError:
            pass


def did(what, *a):
    r = page(*a)
    return ok(what, r.startswith("ok"), "" if r.startswith("ok") else r)


def read(file, limit=30):
    end = time.time() + limit
    while time.time() < end:
        try:
            got = zxingcpp.read_barcodes(numpy.array(Image.open(file).convert("L")))
            if got:
                return got[0].text
        except (OSError, SyntaxError):
            pass
        time.sleep(0.05)
    return ""


def draw(text, file):
    m = numpy.pad(numpy.kron(numpy.array(zxingcpp.write_barcode(zxingcpp.BarcodeFormat.QRCode, text, 0, 0, 4)), numpy.ones((6, 6), numpy.uint8)), 40, constant_values=255)
    Image.fromarray(m).save(str(file) + ".x.png")
    os.rename(str(file) + ".x.png", file)


def page_code(name):
    """The code on the page, or "" with what the page said."""
    r = page("code", str(d / name))
    return read(d / name, 5) if r.startswith("ok") else str(ok("the page shows a code", False, r))[:0]


class Ours:
    """Our app over a test folder: one start for each script, as in ../app/released/pair.py."""

    def __init__(self, ui, base=None):
        self.ui, self.dir, self.n = ui, d / "ours", 0
        shutil.copytree(base, self.dir) if base else self.dir.mkdir()

    def begin(self, script):
        self.n += 1
        f, self.log = d / f"ours-{self.n}.txt", d / f"ours-{self.n}.log"
        f.write_text(script.strip("\n") + "\n")
        self.p = subprocess.Popen(["timeout", "330", self.ui, "walk", str(self.dir), str(f)], stdout=open(self.log, "wb"), stderr=subprocess.STDOUT, env={
            **os.environ, "VULTI_NAME": "Ours", "VULTI_XFER": str(self.dir), "VULTI_LINK": str(d / "nobody"), "VULTI_NET": "i"})

    def done(self):
        self.p.wait()
        t = self.log.read_text(errors="replace")
        ok("  the app's own steps", "\nFAIL" not in "\n" + t and "blood trap" not in t and self.p.returncode == 0, "; ".join(x for x in t.splitlines() if x.startswith("FAIL") or "trap" in x) or f"{t.count('ok  ')}")


V = "blood test one"


def add_login(host):
    did("a login is made on the page", "click", "Add")
    did("  of its kind", "click", "Login")
    for field, text in (("Site", host), ("Username", "eve"), ("Password", "From the page é 1")):
        if not did(f"  {field}", "click", field):
            return
        page("type", text)
    did("  saved", "click", "Save")


def with_ours():
    ui, walk = rest
    repo = here.parents[3]
    o = Ours(ui, pathlib.Path(walk) / "base")
    for s in ((repo / "reports/handoff/mac/first-build-probe-3/scripts/login.txt").read_text().split("\ncompare")[0] + "\nend", (repo / "blood/ui_app/scripts/second.txt").read_text()):
        o.begin(s)
        o.done()

    print("The page is a new device of a vault of ours")
    o.begin(f"""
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
press	Device. 
wait	showqr	10
savekey	/x/add.png
wait	emergencyformtrue	60
sleep	1
end
""")
    read(o.dir / "add.png")
    did("the page has the code", "drop", str(o.dir / "add.png"))
    did("the page is added, and shows the key", "until", "Make an emergency", "60000")
    o.done()
    page("shot", str(d / "added.png"))
    did("the key is with the other device", "click", "Saved on my other device")
    print("     " + page("text")[:300])
    both(o)


def with_ours_of_page():
    o = Ours(rest[0])
    print("Ours is a new device of a vault of the page")
    for what in ("Add vault", "This computer, a phone", "Continue"):
        did(what, "click", what)
    for f in ("Vault name", "Vault name again"):
        did(f, "click", f)
        page("type", V)
    did("Create vault", "click", "Create vault")
    code = page_code("add.png")
    ok("a code of its own", bool(code))
    o.begin("""
wait	locked	8
waitfile	/x/a.png	30
drop	/x/a.png
wait	emergencyformtrue,unlocked,finished,failed	60
sleep	1
state
end
""")
    draw(code, o.dir / "a.png")
    did("the page has made it", "until", "Make an emergency", "60000")
    o.done()
    did("the key is with the other device", "click", "Saved on my other device")
    both(o)


def both(o):
    for who_, script in (("the page scans ours", "savekey	/x/u.png"), ("ours scans the page", "")):
        print(who_)
        h = "h" if script else "g"
        page("click", "Lock")
        did("the page is locked", "until", "locked | ")
        rest_ = f"""
wait	unlocked	60
waitentry	{h}-page.example	From the page é 1	60
nav	add
sleep	0.7
type	#0	{h}-ours.example
type	#1	ada
type	#2	Ours é 1
type	#3	typed here ✓
press	Save
""" + ("sleep	8" if script or public else "waitentry	late-page.example	From the page é 1	200") + """
press	Lock
wait	locked	5
"""
        if script:
            o.begin(f"wait	locked	8\npress	Unlock\nwait	namefalse	3\ntype	Vault name	{V}\npress	Unlock\nwait	hosting	10\n{script}{rest_}")
            read(o.dir / "u.png")
            did("the page has the code", "drop", str(o.dir / "u.png"))
        else:
            did("Unlock", "click", "Unlock")
            page("click", "Vault name")
            page("type", V)
            did("its name", "click", "Unlock")
            code = page_code("page.png")
            ok("a code of its own", bool(code))
            o.begin(f"wait	locked	8\nwaitfile	/x/g.png	30\ndrop	/x/g.png{rest_}")
            draw(code, o.dir / "g.png")
        did("  the page is open", "until", "unlocked | ", "60000")
        did("  and linked to ours", "until", "Linked to Ours", "20000")
        add_login(f"{h}-page.example")
        did("  the login made there comes", "until", f"{h}-ours.example", "60000")
        if not script and not public:
            print("the relays say nothing for 70 s")
            relays(signal.SIGSTOP)
            time.sleep(70)
            add_login("late-page.example")
            relays(signal.SIGCONT)
        o.done()


def with_released():
    jar, jna, libs, go_peer = rest
    relay = subprocess.Popen([os.path.abspath(go_peer), "serve", "-file", str(d / "real.json")], stdin=subprocess.PIPE, stdout=open(d / "relay.txt", "wb"), stderr=subprocess.STDOUT)
    while not (d / "real.json").exists() or not (d / "real.json").read_bytes():
        time.sleep(0.1)
    real = json.load(open(d / "real.json"))
    (d / "root.pem").write_text(real["derp_tls_cert"])
    (d / "area.json").write_text(json.dumps({"RegionID": 900, "RegionCode": "test", "RegionName": "Test", "Nodes": [
        {"Name": "900a", "RegionID": 900, "HostName": "127.0.0.1", "IPv4": "127.0.0.1", "IPv6": "none", "STUNPort": -1, "DERPPort": real["derp_tls_port"]}]}))
    for k in [k for k in os.environ if "JAVA" in k]:
        del os.environ[k]
    r = Line(["java", f"-Djna.library.path={libs}", "-cp", f"{jar}:{jna}", "Peer", str(d / "area.json")], "released", SSL_CERT_FILE=str(d / "root.pem"), VN_CA="/etc/ssl/certs/ca-certificates.crt",
             VN_RELAYS=",".join(f"https://{n}-1.relay.n0.iroh.link./" for n in ("use1", "usw1", "euc1", "aps1")))
    try:
        first = r.p.stdout.readline().strip()
        ok("the released engine is up with both ways", first == "open tailcat=true iroh=true", first)
        ok("it has an address with both in it", (a := r("address")) == "true true", a)
        print("The page is a new device of a vault of the released one")
        draw(r("setup", V), d / "add.png")
        did("the page has the code", "drop", str(d / "add.png"))
        ok("the page is added, says the released one", (a := r("made")) == "made", a)
        did("  and says the page", "until", "Make an emergency", "60000")
        did("the key is with the other device", "click", "Saved on my other device")
        page("click", "Lock")
        did("the page is locked", "until", "locked | ")
        print("The page scans the released one")
        draw(r("host", V), d / "u.png")
        did("the page has the code", "drop", str(d / "u.png"))
        ok("  the released one is open, by iroh", (a := r("unlocked")).startswith("unlocked iroh"), a)
        did("  the page is open", "until", "unlocked | ", "60000")
        r("add", "h-theirs.example", "kim", "Theirs é 1", "a note ✓")
        did("  the login made there comes", "until", "h-theirs.example", "30000")
        add_login("h-page.example")
        ok("  the page's comes there", r("has", "h-page.example", "eve", "From the page é 1", "") == "true")
        ok("  and is changed there", r("edit", "h-page.example", "Changed there") == "changed")
        ok("  2 entries there", (a := r("count")) == "2", a)
        r("lock")
        page("click", "Lock")
        did("the page is locked", "until", "locked | ")
        print("The released one scans the page: its Kotlin takes no address that is iroh's alone (reports/net/iroh/browser.md)")
        did("Unlock", "click", "Unlock")
        page("click", "Vault name")
        page("type", V)
        did("its name", "click", "Unlock")
        code = page_code("page.png")
        ok("a code of its own", bool(code))
        r("scan", code)
        a = r("unlocked")
        ok("  it does not open, as expected", bool(code) and a.startswith("no: ") and "not a Vulti code" not in a, a)
    finally:
        r.end()
        relay.terminate()


try:
    did("the page is there", "load")
    time.sleep(3)
    did("at first it asks nobody but its own server", "asked")
    if not public:
        ok("  nor any relay", to_relays() == 0, to_relays())
    did("linking is turned on", "link", "on")
    did("a relay lets it in", "linked", "up", "20000")
    if not public:
        ok("  and that is seen as connections", to_relays() > 0)
    {"ours": with_ours, "pages": with_ours_of_page, "released": with_released}[who]()
    did("linking is turned off", "link", "off")
    did("  and it says so", "linked", "")
    did("no error and no warning on the page", "wrong")
    page("shot", str(d / "end.png"))
finally:
    page.end()
print(f"{bad} of {total} did not go well")
sys.exit(bad > 0)
