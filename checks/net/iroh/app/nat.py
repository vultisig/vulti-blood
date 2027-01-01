#!/usr/bin/env python3
"""nat.py IROH_CHECK IROH_RELAY: two devices, each behind a router of its own on this machine, find each other though the relay that they ask where they are seen says nothing, or late.
Run it in an empty folder as root; needs `ip` and `nft`. One line for each check; the exit code is the number of bad ones."""
import atexit, os, subprocess, sys, time
sys.dont_write_bytecode = True; here = os.path.dirname(os.path.abspath(__file__)); sys.path.insert(0, here)
from node import Blood
program, relay = (os.path.abspath(p) for p in sys.argv[1:3]); ALL = "nm nra nrb na nb".split(); bad = 0
def sh(line, ns=""): return subprocess.run((["ip", "netns", "exec", ns] if ns else []) + ["sh", "-c", line], check=True, capture_output=True, text=True).stdout
def clean():
    for n in ALL: subprocess.run(["sh", "-c", f"ip netns pids {n} | xargs -r kill -9; ip netns del {n}; rm -rf /etc/netns/{n}"], capture_output=True)
def ok(what, good, seen=""):
    global bad; bad += not good; print(("ok: " if good else "BAD: ") + what + ("" if good else f"   {seen}"), flush=True)
clean(); atexit.register(clean)
for n in ALL: sh(f"ip netns add {n}"); sh("ip link set lo up", n)
sh("sysctl -qw net.ipv4.ip_forward=1; ip addr add 203.0.113.1/32 dev lo; ip addr add 203.0.113.2/32 dev lo; ip addr add 203.0.113.3/32 dev lo; nft 'add table ip f; add chain ip f in { type filter hook input priority 0; }'", "nm")
for router, host, wan, lan in (("nra", "na", "198.51.100", "10.1.0"), ("nrb", "nb", "192.0.2", "10.2.0")):
    sh(f"ip link add w{router} netns nm type veth peer name wan netns {router}; ip link add lan netns {router} type veth peer name eth netns {host}")
    sh(f"ip addr add {wan}.1/24 dev w{router}; ip link set w{router} up", "nm"); sh(f"ip addr add {wan}.2/24 dev wan; ip link set wan up; ip route add default via {wan}.1; sysctl -qw net.ipv4.ip_forward=1; ip addr add {lan}.1/24 dev lan; ip link set lan up", router)
    sh(f"ip addr add {lan}.2/24 dev eth; ip link set eth up; ip route add default via {lan}.1", host)
    sh("nft 'add table ip h; add chain ip h out { type nat hook postrouting priority 100; }; add rule ip h out oifname wan masquerade; add chain ip h in { type filter hook input priority -10; }; add rule ip h in iifname wan ct state new drop'", router)
    os.makedirs(f"/etc/netns/{host}", exist_ok=True); open(f"/etc/netns/{host}/hosts", "w").write("203.0.113.1 localhost\n203.0.113.2 two.localhost\n203.0.113.3 three.localhost\n")
    open(f"{host}.sh", "w").write(f'#!/bin/sh\nexec ip netns exec {host} {program} "$@"\n'); os.chmod(f"{host}.sh", 0o755)
os.makedirs("certs", exist_ok=True); subprocess.run(["sh", here + "/../relay/certs.sh", "certs"], check=True)
def up(n):
    c = os.path.abspath("certs/good"); open(f"relay{n}.toml", "w").write(f'enable_relay = true\nhttp_bind_addr = "203.0.113.{n}:3300"\nenable_metrics = false\nenable_quic_addr_discovery = true\n[tls]\nhttps_bind_addr = "203.0.113.{n}:3310"\nquic_bind_addr = "203.0.113.{n}:7842"\nhostname = "localhost"\ncert_mode = "Manual"\nmanual_cert_path = "{c}.pem"\nmanual_key_path = "{c}.key"\nprod_tls = false\n')
    return subprocess.Popen(["ip", "netns", "exec", "nm", relay, "--config-path", f"relay{n}.toml"], stdout=open(f"relay{n}.log", "ab"), stderr=subprocess.STDOUT)
def node(host): Blood.program = os.path.abspath(host + ".sh"); return Blood(["https://localhost:3310/", "https://two.localhost:3310/", "https://three.localhost:3310/"], "certs/ca.pem", PATHS="7", NO_DIRECT="1")
def used(x): f = open(f"/proc/{x.p.pid}/stat").read().rsplit(")", 1)[1].split(); return (int(f[11]) + int(f[12])) / os.sysconf("SC_CLK_TCK")
def run(what, silent, secs, least, most):
    """`silent`: relays that say nothing of addresses, for `secs`."""
    one = up(1); time.sleep(0.5); a, b = node("na"), node("nb"); of, at = a.address(), b.address(); rest = [up(2), up(3)]; time.sleep(0.5)
    for n in silent: sh(f"nft add rule ip f in ip daddr 203.0.113.{n} udp dport 7842 drop", "nm")
    a(f"known {a.node} {at}"); b(f"known {b.node} {of}"); tag = b.send(f"accept {b.node} 1"); t = time.time(); c = a.dial(at, 1); d = int(b.wait(tag).split(" ")[0]); took = None
    while c and d and time.time() - t < most + 1:
        if silent and time.time() - t > secs: sh("nft flush chain ip f in", "nm"); silent = ()
        if a.direct(c) and b.direct(d): took = time.time() - t; break
        time.sleep(0.02)
    ok(f"{what}: directly after {took or 0:.1f} s", "localhost" in at and "localhost" in of and took is not None and least <= took <= most, (at[67:], of[67:], c, d, took))
    # Questions may still be open when the way is there.
    p = [used(x) for x in (a, b)]; time.sleep(5); p = [(used(x) - y) / 5 for x, y in zip((a, b), p)]; ok(f"{what}: both threads rest in the 5 s after, {max(p) * 100:.0f} % of a processor", max(p) < 0.1, p)
    if c and d: tag = b.send(f"read {d} 500000 1"); a.write(c, 500_000, 1); got = b.wait(tag); ok(f"{what}: and all goes through", got.startswith("right"), got)
    a.close(); b.close(); [(x.kill(), x.wait()) for x in (one, *rest)]; sh("nft flush chain ip f in", "nm")
run("all relays say where we are", (), 0, 0, 2)
run("the home says nothing of it", (1,), 99, 0, 2)
run("the first two say nothing of it: the third is asked", (1, 2), 99, 1, 3)
run("none does for 6 s: the late answer counts", (1, 2, 3), 6, 6, 9)
def knocks():
    """No router lets the other's packets in: they are looked for ever more seldom, and with small packets."""
    one = up(1); time.sleep(0.5); a, b = node("na"), node("nb"); of, at = a.address(), b.address(); sh("nft 'add chain ip f way { type filter hook forward priority 0; }; add rule ip f way meta l4proto udp drop'", "nm")
    for r in ("nra", "nrb"): sh("nft 'add chain ip h way { type filter hook forward priority 0; }; add rule ip h way iifname lan udp dport != 7842 counter'", r)
    def count(): return [int(v) for r in ("nra", "nrb") for v in sh("nft list chain ip h way", r).split("counter packets ")[1].split("\n")[0].split(" bytes ")]
    a(f"known {a.node} {at}"); b(f"known {b.node} {of}"); tag = b.send(f"accept {b.node} 1"); t = time.time(); c = a.dial(at, 1); d = int(b.wait(tag).split(" ")[0]); seen = []
    for s in (4, 30, 45, 70): time.sleep(max(0, t + s - time.time())); seen.append(count())
    n = [(x[0], x[2]) for x in seen]; ok("nobody lets them in: both knock at once", c and d and min(n[0]) >= 9, n); ok("  and again within half a minute", min(n[1]) >= min(n[0]) + 9, n)
    ok(f"  then ever more seldom: {n} packets after 4, 30, 45 and 70 s", max(n[3]) - max(n[2]) <= 2 and max(n[3]) <= 90, n); ok(f"  and small ones, {seen[3][1] // seen[3][0]} bytes", seen[3][1] / seen[3][0] < 100 and seen[3][3] / seen[3][2] < 100, seen)
    sh("nft flush chain ip f way", "nm"); t = time.time()
    while not (a.direct(c) and b.direct(d)) and time.time() - t < 65: time.sleep(0.05)
    ok(f"let in again: directly after {time.time() - t:.0f} s", time.time() - t < 62); a.close(); b.close(); one.kill(); one.wait()
knocks()
print(f"{bad} bad"); sys.exit(bad)
