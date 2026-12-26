"""Who judges the relay for a program in Blood (libtailcat.Trust), the cases of ../libtailcat/judge.py: judge.py WAY RELAY_JSON
(../libtailcat/live.sh ... trust WAY)."""
import glob
import pathlib
import ssl
import subprocess
import sys

sys.path.insert(0, str(pathlib.Path(__file__).resolve().parent / "../libtailcat"))
import live
from live import *
from listen import *

way, relay, roots = sys.argv[1], json.load(open(sys.argv[2])), os.environ["SSL_CERT_FILE"]
port = proxy(relay["derp_tls_port"])
mine = ssl.PEM_cert_to_DER_cert(ssl.get_server_certificate(("127.0.0.1", relay["derp_tls_port"])))


def attempt(who, seconds, **node):
    """Whether frames came back, what `call` said, and what was asked."""
    for f in glob.glob("asked-*") + glob.glob("address"):
        os.unlink(f)
    open("judge", "w").write(who)
    r = region(port)
    r["Nodes"][0].update(node)
    open("region.json", "w").write(json.dumps(r))
    said.clear(), lasted.clear()
    s = subprocess.Popen([way, "serve", "region.json", roots, "address", str(seconds), "relay"], stdout=subprocess.PIPE, text=True)
    while not os.path.exists("address") or not open("address").read():
        time.sleep(0.02)
    c = subprocess.run([way, "call", "address", roots, "3", "30000", "relay"], stdout=subprocess.PIPE, text=True, timeout=70)
    began = time.monotonic()
    s.communicate()
    return c.returncode == 0, c.stdout.strip(), [json.load(open(f)) for f in glob.glob("asked-*")]


good, r, asked = attempt("system", 2)
ok("the system: works, nobody asked", good and asked == [], r)
good, r, asked = attempt("nobody", 1)
ok("nobody, as on iOS without a layer: refused, though the root is a good one, and no connection made", not good and said == [], r)
good, r, asked = attempt("app yes 0", 2)
ok("yes: works, asked once for each connection, with the relay's very certificate, the one with its key, and host",
   good and len(asked) == len(said) == 2 and all(bytes.fromhex(a["chain"][0]) == mine and len(a["chain"]) == 2 and b"derpkey" in bytes.fromhex(a["chain"][1]) and a["host"] == "127.0.0.1" for a in asked), f"{len(asked)} {r}")
good, r, asked = attempt("app no 0", 1)
ok("no: refused, and nothing but the first words went out", not good and asked and silent(), f"{len(said)} tries, {len(asked)} asked")
good, r, asked = attempt("app yes 0", 1, HostName="localhost")
ok("another host than the certificate's: refused without asking", not good and asked == [], r)
good, r, asked = attempt("app yes 1000", 4)
ok("a yes after 1 s: works", good, r)
good, r, asked = attempt("app yes 9500", 1)
ok("a yes after 9.5 s: too late, and nothing went out", not good and silent(), r)
ok("  given up after 8 s", 7.9 < max(lasted) < 8.7, f"{max(lasted):.2f} s")
for f in glob.glob("asked-*"):
    os.unlink(f)
open("judge", "w").write("app yes 500")
open("region.json", "w").write(json.dumps(region(port)))
subprocess.run([way, "crowd", "region.json", roots, "20", "4"], timeout=60, check=True)
asked = [json.load(open(f)) for f in glob.glob("asked-*")]
most = max(sum(b["began"] <= a["began"] < b["ended"] for b in asked) for a in asked)
ok("20 at once: never more than 8 judges, and more came in later", most == 8 and len(asked) >= 20, f"{most}, {len(asked)} asked")
print("all as expected" if live.bad == 0 else f"{live.bad} FAILED", flush=True)
os._exit(live.bad > 0)
