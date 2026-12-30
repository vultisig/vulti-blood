#!/usr/bin/env python3
"""broken.py BLOOD FOLDER LIBVULTI_NET IROH_RELAY [FROM TO]: does app.py see faults? Each is planted in a workspace's copy, built, and app.py's
parts must then have at least one bad line. FOLDER holds the workspaces (stage.py) and may be used again. The environment is blood's."""
import os, pathlib, subprocess, sys
here = pathlib.Path(__file__).resolve().parent
blood, folder, lib, relay = sys.argv[1], pathlib.Path(sys.argv[2]).resolve(), *sys.argv[3:5]
A, E, H = (f"blood/net/iroh/app/{n}.blood" for n in ("app", "engine", "helpers"))
S = "blood/net/iroh/stream/stream.blood"
# Not here, because no peer that we have shows it: `first_byte` without its last line. It matters when a stream is opened by a frame without
# any byte, which neither does.
FAULTS = [
    (E, "SILENT_NS: u64 = 15_000_000_000", "SILENT_NS: u64 = 60_000_000_000", "a silent stranger is kept", "strangers"),
    (E, "first.byte(0) == FIRST", "true", "any first byte will do", "strangers"),
    (E, 'if info.alpn == ALPN_SYNC { .Sync } else { .Qr }', ".Qr", "automatic sync taken for a code's session", "plain"),
    (E, "if ticket.kind() == .Qr { ALPN_QR } else { ALPN_SYNC }", "ALPN_QR", "automatic sync dialled as a code's session", "plain"),
    (E, "if gone && !e.dials[i].over {", "if false {", "a dialled connection outlives its end", "ends"),
    (E, "!e.guests[i].routes.sweep().is_empty() && !e.guests[i].over", "false", "an accepted connection outlives its end", "ends"),
    (E, "e.endpoint.receive_friends(mut friends, t)", "e.endpoint.receive(mut friends, t)", "a device of the vault has a stranger's place", "crowd"),
    (E, "    if known.contains(e.peers[e.guests[i].peer].id) { return true }\n", "", "a device of the vault has a stranger's stream", "crowd"),
    (E, "n < if kind == .Sync { MOST_STRANGE_SYNC } else { MOST_STRANGE_QR }", "true", "strangers may have every stream", "crowd"),
    (A, "t.known = keys.clone()", "{ for x in keys { t.known.push(x) } }", "who has left the vault stays known", "crowd"),
    (E, "    e.end_bare()\n", "", "a connection whose stream was reset is kept", "given_up"),
    (E, "e.guests[i].open && !e.guests[i].over && e.guests[i].routes.empty()", "false", "one that another dialled, and reset, is kept", "given_up"),
    (E, "if !e.dials[i].up || e.dials[i].over || !e.dials[i].routes.empty() { continue }", "continue", "one that we dialled, and the other reset, is kept", "given_up"),
    (S, "c.writable(x.stream) catch { bquic.StreamStopped { .. } => return x.unwanted(), _", "c.writable(x.stream) catch { _", "who wants no more is not heard any more", "given_up"),
    (E, "    e.goodbye()\n", "", "no goodbye when the node ends", "ends"),
    (E, "for p in e.relays[i].held.take() {", "for p in e.relays[i].held.take()[..0] {", "packets held for a relay are dropped", "far"),
    (E, "e.choose_at = std.num.min<u64>(e.choose_at, now().ns + CHOOSE_SOON_NS)", "()", "no other home is looked for when it has gone", "home"),
    (E, "else { e.relays[i].stay.hurry(t) }", "", "a changed network does not hurry a dial", "changed"),
    (E, "e.relays[i].stay.lost(now())\n}", "e.relays[i].stay.lost(now())\n    e.relays[i].stay = iroh_relay.Stay.new([0u8; 32], std.time.Instant { ns: now().ns + 3_600_000_000_000 })\n}", "a lost relay is not dialled again", "relay_lost"),
    (E, "if e.relays[i].wire.len() > MOST_WAITING { continue }", "continue", "packets for a relay that is up are dropped", "far"),
    (E, "tls.TrustStore.from_pem(std.sys.Fs.read(file)?.view_of())?", "tls.TrustStore.system()?", "the relay's roots are not the ones given", "tls"),
    (E, "if !e.desk.judge(mark, chain, host) { e.end_ping(i, .Failed) }", "()", "nobody is asked about a ping's relay", "judged"),
    (H, "trusted: yes", "trusted: true", "the app's no is a yes", "judged"),
    (E, "        .App => .App,", "        .App => .Blood,", "the app is not asked", "judged"),
    (A, "key.len() != 32 || std.crypto.ct_eq(key, [0u8; 32])", "key.len() != 32", "a node without a key", "nobody"),
    (A, "(!url.tls && !url.is_local())", "false", "a relay elsewhere in the clear", "nobody"),
]

def build(n):
    w = folder / f"w{n % 2}"
    subprocess.run([sys.executable, "-I", here / "stage.py", w], check=True)
    path, old, new, what, part = FAULTS[n]
    s = (w / path).read_text(); assert s.count(old) == 1, (what, s.count(old)); (w / path).write_text(s.replace(old, new))
    subprocess.run([blood, "pkg", "fetch"], cwd=w, check=True, capture_output=True)
    out = folder / f"broken{n}"
    r = subprocess.run([blood, "--db", folder / f"db{n % 2}", "build", "iroh_check.main.main", "--release", "-o", out], cwd=w, capture_output=True, text=True)
    return out if r.returncode == 0 else print(f"BAD: {what}: does not build: {r.stdout[-600:]}", flush=True)

def tried(n, out):
    run = folder / f"run{n}"; run.mkdir(exist_ok=True)
    for w in ("silent", "wrong", "eager"):
        good = pathlib.Path(os.environ["STRANGERS"] + "-" + w)
        (folder / f"broken{n}-{w}").exists() or os.link(good, folder / f"broken{n}-{w}") if good.exists() else None
    r = subprocess.run(["timeout", "100", here / "../../tailcat-peer/loopback.sh", sys.executable, "-I", here / "app.py", out, lib, relay, FAULTS[n][4]], cwd=run, capture_output=True, text=True)
    seen = [l for l in r.stdout.split("\n") if l.startswith("BAD")]
    print((f"ok: seen: {FAULTS[n][3]}   {len(seen)} bad, {seen[0][:110]}" if seen else f"BAD: NOT SEEN: {FAULTS[n][3]}"), flush=True)

if __name__ == "__main__":
    from concurrent.futures import ThreadPoolExecutor
    lo, hi = (int(x) for x in sys.argv[5:7]) if len(sys.argv) > 6 else (0, len(FAULTS))
    hi = min(hi, len(FAULTS))
    with ThreadPoolExecutor(6) as p:
        with ThreadPoolExecutor(2) as b:
            # Two workspaces, each one's faults in turn.
            def chain(k): return [p.submit(tried, n, o) for n in range(lo, hi) if n % 2 == k and (o := build(n))]
            for f in b.map(chain, (0, 1)): [x.result() for x in f]
    print(f"{hi - lo} planted", flush=True)
