#!/usr/bin/env python3
"""broken.py BLOOD DB W [TEXT]: breaks the raw-key handshake and the relay's client in the workspace W (stage.sh) one way at a time, and
wants its tests (PARTS) to fail each time, each in one of four copies of W, W.0 to W.3.
With TEXT only the copies with it in their name."""
import concurrent.futures, os, pathlib, queue, shutil, subprocess, sys
blood, db, w = sys.argv[1], sys.argv[2], pathlib.Path(sys.argv[3])
ONLY = sys.argv[4] if len(sys.argv) > 4 else ""
PARTS = {"bquic/tls": "bquic/tls/raw_key_tests.blood", "relay": "relay/relay_tests.blood", "bquic": "bquic/raw_endpoint_tests.blood", "relay/stay": "relay/stay_tests.blood", "link": "link/link_tests.blood", "net/tls": "net/tls/exporter_tests.blood"}
RANDOM = [
    ("a connection's seed comes from the endpoint's", "endpoint_receive.blood", "if !is_raw { secrets.seed = make_secret(mut e) } else if !(take_random(mut e, mut secrets.seed) && take_random(mut e, mut secrets.fresh))", "secrets.seed = make_secret(mut e)\n    if is_raw && !take_random(mut e, mut secrets.fresh)"),
    ("a client is taken without any", "endpoint.blood", "    if e.random.len() < 32 { return false }\n", "    if e.random.len() < 32 { return true }\n"),
    ("zeros in place of the random bytes", "endpoint.blood", "    let _ = std.slice.copy_bytes(mut out, e.random.view_of()[at..])\n", ""),
    ("the same bytes for all", "endpoint.blood", "    e.random.truncate(at)\n", ""),
]
RELAY = [
    ("the login signs the second half", "client.blood", "ed25519_sign_bytes(both[..16])", "ed25519_sign_bytes(both[16..])"),
    ("the login shows the first half", "client.blood", "login.push_bytes(both[16..])", "login.push_bytes(both[..16])"),
    ("version 3 signs no URL", "client.blood", "if version is .V3 { .Some(c.url.canonical()) } else { .None }", ".None"),
    ("version 2 signs the URL", "client.blood", "if version is .V3 {", "if version is .V3 | .V2 {"),
    ("version 3 alone is offered", "frames.blood", '"iroh-relay-v3, iroh-relay-v2, iroh-relay-v1"', '"iroh-relay-v3"'),
    ("the relay's answer to the upgrade isn't checked", "websocket.blood", " || accept != .Some(accept_of(key))", ""),
    ("what we send isn't masked", "websocket.blood", "{ b[i] = b[i] ^ mask[i & 3] }", "{ b[i] = b[i] }"),
    ("one mask for all", "websocket.blood", "    m.used += 4\n", "    m.used += 0\n"),
    ("a masked frame is taken", "websocket.blood", "|| rx[1] & 0x80 != 0 {", "{"),
    ("no limit to a message", "websocket.blood", "if len > MAX_PAYLOAD { fail .BadFrame }", ""),
    ("frames before the login are taken", "client.blood", "        _ if !is_up => fail .BadFrame\n", ""),
    ("a second login is answered", "client.blood", "let .Login { version } = c.phase else { fail .BadFrame }\n            let bound", "let version = if c.phase is .Login { version } { version } else { Version.V2 }\n            let bound"),
    ("a frame nobody knows is passed over", "frames.blood", "        _ => fail BadFrame {}\n    }\n}\n\n/// A relay's words", "        _ => .Status { code: 9 }\n    }\n}\n\n/// A relay's words"),
    ("the relay's ping isn't answered", "client.blood", "push_eight(10, data, mut answer)\n            put(mut c.masks, BINARY, answer.view_of(), mut tx)", "push_eight(10, data, mut answer)"),
    ("a batch loses its size", "frames.blood", "segment: std.bytes.load_u16_be(body, 33).to_u64()", "segment: 0"),
    ("the relay's words as they come", "frames.blood", "out.push(if b >= ' ' && b < 0x7f { b } else { '?' })", "out.push(b)"),
]
CASES = [
    ("the client takes any server key", "client.blood", "if key != st.raw[0].server { fail", "if false { fail"),
    ("the client doesn't check the server's proof", "client.blood", 'verify_raw(msg, st.raw[0].server, st.transcript, "server")?', "tls.SigScheme.Ed25519"),
    ("the server doesn't check the client's proof", "server.blood", 'let _ = verify_raw(msg, key, st.hearing[0].transcript, "client")?', "let _ = msg"),
    ("a client without a key is let in", "server.blood", "else { fail .NoClientKey }", "else { st.phase = .Finished; return }"),
    ("the server signs as a client", "server_config.blood", '"server", mut transcript', '"client", mut transcript'),
    ("the client's Finished leaves its proof out", "server.blood", "    h.transcript.update(proof)\n", "    let _ = proof\n"),
    ("the server takes a client without raw keys", "server.blood", "if raw && !hello.takes_raw { fail .NoRawKeys }", ""),
    ("the client takes a server without raw keys", "message.blood", "if raw && !(chose_raw(msg, ours) && chose_raw(msg, theirs)) { fail .NoRawKeys }", ""),
    ("the hybrid secret in the wrong order, one side", "hybrid.blood", "mut ciphertext, mut both[..32])", "mut ciphertext, mut both[32..])"),
    ("X25519's half left out, both sides", "hybrid.blood", "    let _ = std.slice.copy_bytes(mut both[32..], other)\n", ""),
    ("the key of a client told before it is proved", "server.blood", "    st.phase = .ClientProof { key }", "    name_client(mut st.client, key)\n    st.phase = .ClientProof { key }"),
    ("our key kept after the handshake", "client.blood", "    end_raw(std.mem.replace(mut st.raw, Vec.new_linear()))\n", ""),
    ("ML-KEM's message is the seed's", "server.blood", "st.fresh.view_of(), share,", "st.seed, share,"),
    ("ML-KEM's message is zeros", "server.blood", "st.fresh.view_of(), share,", "Vec.filled(32, 0u8).view_of(), share,"),
    ("ML-KEM's key is made of zeros", "raw_key.blood", "fresh: fresh.to_vec()", "fresh: Vec.filled(64, 0u8)"),
    ("ML-KEM's key is made of half its bytes", "hybrid.blood", "(fresh[..32], fresh[32..],", "(fresh[..32], fresh[..32],"),
    ("another order of suites", "raw_key.blood", "[.Aes256GcmSha384, .Aes128GcmSha256,", "[.Aes128GcmSha256, .Aes256GcmSha384,"),
    ("a key that isn't the identity's", "raw_key.blood", "if !identities[0].key.matches(spki_range(), identities[0].chain[0])", "if false"),
]
STAY = [
    ("a relay is dialled for ever", "stay.blood", "s.until = t + DIAL_NS", "s.until = t + DIAL_NS * 10"),
    ("the delay never doubles", "stay.blood", "s.delay * 2,", "s.delay,"),
    ("the delay has no end", "stay.blood", "std.num.min<i64>(s.delay * 2, DELAY_MAX_NS)", "(s.delay * 2)"),
    ("no chance in the delay", "stay.blood", "s.until = t + s.delay + (", "s.until = t + s.delay + 0 * ("),
    ("a relay that never answered is dialled at once", "stay.blood", "if s.stage is .Up && s.proven {", "if s.stage is .Up {"),
    ("a relay that had answered waits", "stay.blood", "if s.stage is .Up && s.proven {", "if false {"),
    ("a silent relay is kept", "stay.blood", "if silent || stuck {", "if stuck {"),
    ("a stuck connection is kept", "stay.blood", "if silent || stuck {", "if silent {"),
    ("every pong counts", "stay.blood", "if s.asked is .Some(a) && a.data == data {", "if s.asked is .Some(a) {"),
    ("what is heard puts no ping off", "stay.blood", "{ if s.stage is .Up { s.ping_at = ns_of(now) + PING_EVERY_NS } }", "{ if s.stage is .Up { s.took = s.took } }"),
    ("one time for every pong", "stay.blood", "if s.took is .Some(took) {", "if s.took is .Some(took) && took < 0 {"),
    ("packets wait for ever", "held.blood", "if times > h.emptied { h.packets.clear() }", ""),
    ("any number of packets waits", "held.blood", "if h.packets.len() < HELD_MOST {", "if true {"),
]
LINK = [
    ("the login isn't by TLS", "link.blood", "if some { .Some(exported) } else { .None }", ".None"),
    ("exported for nobody in particular", "link.blood", "LOGIN_LABEL, l.client.id(),", 'LOGIN_LABEL, b"",'),
    ("http to anywhere", "link.blood", "if !url.is_local() { fail .NoTls }", ""),
    ("the client's bytes for TLS too", "link.blood", "random[32..])", "random[..96])"),
    ("TLS's bytes for the client too", "link.blood", "random[..32])", "random[32..64])"),
    ("words before the verdict", "link.blood", "if l.cover[0].ready() && !l.begun {", "if !l.begun {"),
    ("the certificate for any host", "link.blood", 'secure.Channel.shared(url.name(), "",', 'secure.Channel.shared("example.test", "",'),
    ("any verdict is a yes", "link.blood", "l.cover[0].verdict(yes,", "l.cover[0].verdict(true,"),
]
TIMERS = [
    ("no end to the time between probes", "recovery.blood", "    if r.idle is .Some(idle) { return capped", "    if r.idle is .Some(idle) && idle.ns < 0 { return capped"),
    ("one step for all", "iroh_timers.blood", "{ PROBE_FAST_NS } else { PROBE_NS }", "{ PROBE_NS } else { PROBE_NS }"),
    ("a slow way is probed as any", "iroh_timers.blood", "if rtt.smoothed.ns > SLOW_RTT_NS {", "if false {"),
    ("no heartbeat", "iroh_timers.blood", "if !c.is_iroh || !c.connected { return .None }", "if !c.is_iroh || c.connected { return .None }"),
    ("a heartbeat before there is a connection", "iroh_timers.blood", "if !c.is_iroh || !c.connected {", "if !c.is_iroh {"),
]
EXPORT = [
    ("the context itself, not its hash", "exporter.blood", "hash_into(hash, context, mut digest[0..n])", "hash_into(hash, \"\", mut digest[0..n])"),
    ("another word than exporter", "exporter.blood", '"exporter", digest', '"exported", digest'),
    ("the label left out", "exporter.blood", "derive_secret(hash, master, label,", 'derive_secret(hash, master, "a",'),
    ("one step too few", "exporter.blood", "hkdf_expand_label(hash, secret[0..n],", "hkdf_expand_label(hash, master,"),
]
def run(part, w, db):
    r = subprocess.run([blood, "--db", db, "test", "--release", PARTS[part]], cwd=w, capture_output=True, text=True, timeout=200, env=dict(os.environ, BLOOD_JOBS="1", BLOOD_CACHE_DIR=db + ".cache"))
    out = r.stdout + r.stderr
    return r.returncode, out
copies = queue.Queue()
for i in range(4):
    c = f"{w}.{i}"
    shutil.rmtree(c, ignore_errors=True); shutil.copytree(w, c); copies.put((pathlib.Path(c), f"{db}.{i}"))
def one(part, name, file, old, new):
    c, d = copies.get()
    try:
        p = c / part.split("/stay")[0] / (file or "")
        if name is None:
            code, out = run(part, c, d)
            return (not code, f"{part}, whole: {out.strip().splitlines()[-1]}")
        s = p.read_text()
        if old not in s: return (False, f"NOT FOUND: {name} in {file}")
        p.write_text(s.replace(old, new))
        try: code, out = run(part, c, d)
        finally: p.write_text(s)
        # A copy that doesn't compile shows nothing.
        ran = "executed=" in out and "refused=0" in out
        return (code and ran, f"{'caught' if code and ran else 'MISSED' if ran else 'NOT BUILT'}: {name}: {out.strip().splitlines()[-1][:110]}")
    finally: copies.put((c, d))
ALL = (("bquic/tls", CASES), ("bquic", RANDOM + TIMERS), ("relay", RELAY), ("relay/stay", STAY), ("link", LINK), ("net/tls", EXPORT))
work = [(p, None, None, None, None) for p, _ in ALL] + [(p, *c) for p, cs in ALL for c in cs if ONLY in c[0]]
with concurrent.futures.ThreadPoolExecutor(4) as pool: got = list(pool.map(lambda a: one(*a), work))
for _, text in got: print(text)
whole, broken = got[:len(ALL)], got[len(ALL):]
print(f"{sum(bool(g) for g, _ in broken)} of {len(broken)}" + ("" if all(g for g, _ in whole) else ", AND A WHOLE COPY FAILS"))
sys.exit(not all(g for g, _ in got))
