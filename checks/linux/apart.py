"""Two Linux apps in two networks that know nothing of each other, and meet at a relay alone: a vault is made on both, opened by each other and kept in step. As at two homes.
  /usr/bin/python3.12 apart.py INSTALLED RELAY [x11|wayland]     As root. RELAY as for share.py. Every other address leads to the relay's computer too, so nothing goes out; what one
network says to the other is not passed on. Lines name their row of reports/linux/released-rows.tsv. Says how long each step took."""
import os, re, subprocess as sp, sys, time
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__))); import closed
RUN = closed.enter(sys.argv[2]); import people; from people import One
def net(k):
    """A network of its own, whose one way out is this one."""
    p = sp.Popen(["unshare", "--net", "sleep", "3600"]); time.sleep(.3); do = lambda *a: sp.run(a, check=True); far = lambda *a: do("nsenter", "-t", str(p.pid), "-n", *a)
    do("ip", "link", "add", f"w{k}", "type", "veth", "peer", "name", "eth0", "netns", str(p.pid)); do("ip", "addr", "add", f"10.{k}.0.1/24", "dev", f"w{k}"); do("ip", "link", "set", f"w{k}", "up")
    far("ip", "link", "set", "lo", "up"); far("ip", "addr", "add", f"10.{k}.0.2/24", "dev", "eth0"); far("ip", "link", "set", "eth0", "up"); far("ip", "route", "add", "default", "via", f"10.{k}.0.1"); return p
open("/etc/hosts", "r+").write(re.sub(r"(?m)^127\.0\.0\.1 (?!localhost)", "192.0.2.1 ", open("/etc/hosts").read()))
NETS = {"anna-pc": net(1), "bert-pc": net(2)}; assert open("/proc/sys/net/ipv4/ip_forward").read().strip() == "0"
def begin(s): s.it = s.start("nsenter", "-t", str(NETS[s.host].pid), "-n", "unshare", "--uts", "sh", "-c", f'hostname {s.host}; exec "$@"', "sh", s.app_)
One.begin = begin
here = lambda a, b: sp.run(["nsenter", "-t", str(NETS[a].pid), "-n", "ping", "-c", "1", "-W", "1", b], capture_output=True).returncode
src = open(os.path.join(os.path.dirname(os.path.abspath(__file__)), "pair.py")).read(); sys.argv = [sys.argv[0], sys.argv[1], *sys.argv[3:]]; exec(compile(src[:src.index("def sync():")], "pair", "exec"))
went = []; old = One.scan
def scan(s, other): old(s, other); went.append(time.time())
One.scan = scan; was = ok
def ok(row, name, good, saw=None):
    if went: print(f"      {time.time() - went.pop():.1f} s from the scan")
    was(row, name, good, saw)
people.ok = ok
def sync():
    ok(57, "how the two are linked: not as near ones", A.has("Linked to", wait=60) and not A.has("(local)", wait=1), A.names()); t = time.time(); A.add("www.birch.example", "bob", "Test-2!birch lamp"); ok(166, "a login of one is on the other", B.row("birch.example", 60)); print(f"      {time.time() - t:.1f} s from Save")
def other():
    for d in (A, B): d.lock()
    A.tap("Unlock"); A.tap("Vault name"); A.type(NAME); A.tap("Unlock"); A.says("Scan with your other device", 20); B.says("Choose image", 20) or B.tap("Scan"); time.sleep(.5); B.scan(A); ok(13, "unlocked by the other", A.says("Lock", 90) and A.row("birch.example")); ok(14, "the other is open too", B.says("Lock", 30) and B.row("birch.example"))
try: play([make, key, sync, other], stay=[make])
finally: [p.kill() for p in NETS.values()]; RUN.kill()
shutil.rmtree(W, True); end()
