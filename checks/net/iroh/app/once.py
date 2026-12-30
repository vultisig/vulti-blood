#!/usr/bin/env python3
"""once.py RELAY PROGRAM [ARGUMENT ...]: two devices of ours on one machine, with keys made for this, by one relay: one dials the other, 100 KB go each way at
once, both ends are told, and it is over. Two connections to the relay and two short ones that ask how far it is, no more, and no second try.
RELAY: a URL, or `public` for https://euc1-1.relay.n0.iroh.link./, iroh's own (decision 25: test keys, once or twice, never in a loop).
PROGRAM: iroh_check for the platform (stage.py), and what starts it there: `once.py public iroh_check.exe`; on an Android device or emulator
`once.py public adb shell /data/local/tmp/iroh_check`. It prints no key and no address."""
import os, subprocess, sys, threading, time
sys.dont_write_bytecode = True
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import node
from node import Blood

class There(Blood):
    def __init__(self, relay, command):
        self.p = subprocess.Popen([*command, relay, os.environ.get("ROOTS", "") or ("''" if "adb" in command[0] else "")], stdin=subprocess.PIPE, stdout=subprocess.PIPE, text=True)
        self.lock, self.answers, self.n = threading.Condition(), {}, 0
        threading.Thread(target=self.listen, daemon=True).start()
        self.node = self("start new")

bad = 0
def ok(what, good, seen=""):
    global bad; bad += not good
    print(("ok: " if good else "BAD: ") + what + ("" if good else f"   {seen}"), flush=True); return good

def main():
    relay, command = sys.argv[1], sys.argv[2:]
    if relay == "public": relay = "https://euc1-1.relay.n0.iroh.link./"
    a, b = There(relay, command), There(relay, command)
    t = time.time(); to, own = b.address(20000), a.address(20000)
    if not ok(f"both have an address at the relay ({time.time() - t:.1f} s)", to.startswith("vn") and own.startswith("vn"), "none: the relay is not reached, or its certificate not trusted"): return
    t = time.time(); got = b.send(f"accept {b.node} 0"); c = a.dial(to, 0, 15000); d = int((b.wait(got, 15).split(" ")[0]).replace("NO", "0"))
    if not ok(f"one dials the other ({time.time() - t:.2f} s)", c and d, (c, d)): return
    out = {}; t = time.time()
    ts = [threading.Thread(target=lambda n=n, f=f: out.__setitem__(n, f())) for n, f in (("w1", lambda: a.write(c, 100_000, 1)), ("r1", lambda: b.read(d, 100_000, 1)), ("w2", lambda: b.write(d, 100_000, 2)), ("r2", lambda: a.read(c, 100_000, 2)))]
    [x.start() for x in ts]; [x.join() for x in ts]
    ok(f"100 KB each way at once ({time.time() - t:.2f} s)", out["w1"] and out["w2"] and out["r1"].startswith("right") and out["r2"].startswith("right"), out)
    end = b.send(f"eof {d}"); a.finish(c); a.end(c)
    ok("the other is told of the end", b.wait(end, 10).split(" ")[0] in ("end", "broken"))
    for x in (a, b): ok("closed", x.close()[1] == 0)

main()
print(f"{bad} bad"); sys.exit(bad > 0)
