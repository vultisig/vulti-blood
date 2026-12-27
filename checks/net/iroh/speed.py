#!/usr/bin/env python3
"""speed.py BLOOD RUST RELAY ROUNDS: connect and 16 MiB there and back, in every pairing, by UDP and through the real iroh-relay
(version 2) by HTTP and by HTTPS, all on 127.0.0.1: run it by loopback.sh. The pairings take turns. Medians, and the least and the most."""
import os, re, resource, statistics, subprocess, sys, tempfile, time
blood, rust, relay, rounds = sys.argv[1], sys.argv[2], sys.argv[3], int(sys.argv[4])
HTTP, HTTPS = "http://127.0.0.1:3342", "https://localhost:3343"
t = tempfile.TemporaryDirectory(); subprocess.run(["sh", os.path.join(os.path.dirname(os.path.abspath(__file__)), "relay/certs.sh"), t.name], check=True)
CA = t.name + "/ca.pem"
def cpu(p):
    _, status, r = os.wait4(p.pid, 0); p.returncode = os.waitstatus_to_exitcode(status)
    return r.ru_utime + r.ru_stime
def one(client, server, way, port):
    env = dict(os.environ, **({"RELAY": way, "CA": CA} if way else {})); extra = [way + "," + CA if way == HTTPS else way] if way else []
    s = [blood, "serve", "1", str(port), "30", *extra] if server == "Blood" else [rust, "serve", "1", str(port), "2"]
    c = [blood, "dial", "2", "1", str(port), "16777216", *extra] if client == "Blood" else [rust, "dial", "2", "1", str(port)]
    sp = subprocess.Popen(s, env=env, stdout=subprocess.PIPE, stderr=subprocess.STDOUT)
    while b"listening" not in sp.stdout.readline(): pass
    cp = subprocess.Popen(c, env=env, stdout=subprocess.PIPE, stderr=subprocess.STDOUT)
    out = cp.stdout.read().decode(); used = cpu(cp); sp.stdout.read(); server_used = cpu(sp)
    if cp.returncode or sp.returncode: sys.exit(f"{client} to {server}: {out}")
    return (int(re.search(r"in (\d+) us", out)[1]) / 1000, int(re.search(r"back in (\d+) us", out)[1]) / 1000, used * 1000, server_used * 1000)
COMMON = 'enable_relay = true\nenable_metrics = false\nenable_quic_addr_discovery = false\n'
def relay_at(name, conf, *more):
    p = f"{t.name}/{name}.toml"; open(p, "w").write(COMMON + conf)
    return subprocess.Popen([relay, *more, "--config-path", p], stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)
relays = [relay_at("http", 'http_bind_addr = "127.0.0.1:3342"\n', "--dev"), relay_at("https", f"""http_bind_addr = "127.0.0.1:3443"
[tls]
https_bind_addr = "127.0.0.1:3343"
hostname = "localhost"
cert_mode = "Manual"
manual_cert_path = "{t.name}/good.pem"
manual_key_path = "{t.name}/good.key"
prod_tls = false
""")]
time.sleep(0.7)
WAYS = {"": "UDP", HTTP: "relay, HTTP", HTTPS: "relay, HTTPS"}
PAIRS = [("Blood", "Blood"), ("Blood", "iroh"), ("iroh", "Blood"), ("iroh", "iroh")]
got, port = {}, 48000
try:
    for n in range(rounds):
        for way in WAYS:
            for i in range(4):
                p = PAIRS[(i + n) % 4]; port += 1
                got.setdefault((way, p), []).append(one(*p, way, port))
finally:
    for r in relays: r.terminate(); r.wait()
show = lambda x: f"{statistics.median(x):.1f} ({min(x):.1f} to {max(x):.1f})"
print("| Way | Dials | Is dialled | Connect, ms | 16 MiB there and back, ms | CPU of the dialler, ms | CPU of the other, ms |\n|---|---|---|---:|---:|---:|---:|")
for way in WAYS:
    for p in PAIRS: print(f"| {WAYS[way]} | {p[0]} | {p[1]} | " + " | ".join(show([x[k] for x in got[way, p]]) for k in range(4)) + " |")
