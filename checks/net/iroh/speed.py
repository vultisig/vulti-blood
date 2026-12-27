#!/usr/bin/env python3
"""speed.py BLOOD RUST RELAY ROUNDS: connect and 16 MiB there and back, in every pairing, by UDP and through the real iroh-relay
(version 2, plain HTTP), all on 127.0.0.1: run it by loopback.sh. The pairings take turns. Medians, and the least and the most."""
import os, re, resource, statistics, subprocess, sys, tempfile, time
blood, rust, relay, rounds = sys.argv[1], sys.argv[2], sys.argv[3], int(sys.argv[4])
URL = "http://127.0.0.1:3342"
def cpu(p):
    _, status, r = os.wait4(p.pid, 0); p.returncode = os.waitstatus_to_exitcode(status)
    return r.ru_utime + r.ru_stime
def one(client, server, by_relay, port):
    env = dict(os.environ, **({"RELAY": URL} if by_relay else {})); extra = [URL] if by_relay else []
    s = [blood, "serve", "1", str(port), "30", *extra] if server == "Blood" else [rust, "serve", "1", str(port), "2"]
    c = [blood, "dial", "2", "1", str(port), "16777216", *extra] if client == "Blood" else [rust, "dial", "2", "1", str(port)]
    sp = subprocess.Popen(s, env=env, stdout=subprocess.PIPE, stderr=subprocess.STDOUT)
    while b"listening" not in sp.stdout.readline(): pass
    cp = subprocess.Popen(c, env=env, stdout=subprocess.PIPE, stderr=subprocess.STDOUT)
    out = cp.stdout.read().decode(); used = cpu(cp); sp.stdout.read(); server_used = cpu(sp)
    if cp.returncode or sp.returncode: sys.exit(f"{client} to {server}: {out}")
    return (int(re.search(r"in (\d+) us", out)[1]) / 1000, int(re.search(r"back in (\d+) us", out)[1]) / 1000, used * 1000, server_used * 1000)
conf = tempfile.NamedTemporaryFile("w", suffix=".toml")
conf.write('enable_relay = true\nhttp_bind_addr = "127.0.0.1:3342"\nenable_metrics = false\nenable_quic_addr_discovery = false\n'); conf.flush()
r = subprocess.Popen([relay, "--dev", "--config-path", conf.name], stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL); time.sleep(0.5)
PAIRS = [("Blood", "Blood"), ("Blood", "iroh"), ("iroh", "Blood"), ("iroh", "iroh")]
got, port = {}, 48000
try:
    for n in range(rounds):
        for by_relay in (False, True):
            for i in range(4):
                p = PAIRS[(i + n) % 4]; port += 1
                got.setdefault((by_relay, p), []).append(one(*p, by_relay, port))
finally: r.terminate(); r.wait()
show = lambda x: f"{statistics.median(x):.1f} ({min(x):.1f} to {max(x):.1f})"
print("| Way | Dials | Is dialled | Connect, ms | 16 MiB there and back, ms | CPU of the dialler, ms | CPU of the other, ms |\n|---|---|---|---:|---:|---:|---:|")
for by_relay in (False, True):
    for p in PAIRS: print(f"| {'relay' if by_relay else 'UDP'} | {p[0]} | {p[1]} | " + " | ".join(show([x[k] for x in got[by_relay, p]]) for k in range(4)) + " |")
