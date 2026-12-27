#!/usr/bin/env python3
"""broken.py BLOOD DB W [TEXT]: breaks the raw-key handshake and the relay's client in the workspace W (stage.sh) one way at a time, and
wants the tests of raw_key_tests.blood or relay_tests.blood to fail each time. W is put back after each.
With TEXT only the copies with it in their name."""
import pathlib, subprocess, sys
blood, db, w = sys.argv[1], sys.argv[2], pathlib.Path(sys.argv[3])
ONLY = sys.argv[4] if len(sys.argv) > 4 else ""
PARTS = {"bquic/tls": "bquic/tls/raw_key_tests.blood", "relay": "relay/relay_tests.blood", "bquic": "bquic/raw_endpoint_tests.blood"}
RANDOM = [
    ("a connection's seed comes from the endpoint's", "endpoint_receive.blood", "if !is_raw { secrets.seed = make_secret(mut e) } else if !(take_random(mut e, mut secrets.seed) && take_random(mut e, mut secrets.fresh))", "secrets.seed = make_secret(mut e)\n    if is_raw && !take_random(mut e, mut secrets.fresh)"),
    ("a client is taken without any", "endpoint.blood", "    if e.random.len() < 32 { return false }\n", "    if e.random.len() < 32 { return true }\n"),
    ("zeros in place of the random bytes", "endpoint.blood", "    let _ = std.slice.copy_bytes(mut out, e.random.view_of()[at..])\n", ""),
    ("the same bytes for all", "endpoint.blood", "    e.random.truncate(at)\n", ""),
]
RELAY = [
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
def run(part):
    r = subprocess.run([blood, "--db", db, "test", "--release", PARTS[part]], cwd=w, capture_output=True, text=True, timeout=200)
    out = r.stdout + r.stderr
    return r.returncode, out
missed = total = 0
for part, cases in (("bquic/tls", CASES), ("bquic", RANDOM), ("relay", RELAY)):
    code, out = run(part)
    if code: sys.exit("the whole copy fails:\n" + out[-2000:])
    print(f"{part}, whole:", out.strip().splitlines()[-1])
    for name, file, old, new in cases:
        if ONLY not in name: continue
        total += 1
        p = w / part / file; s = p.read_text()
        if old not in s: sys.exit(f"{name}: not found in {file}")
        p.write_text(s.replace(old, new))
        try: code, out = run(part)
        finally: p.write_text(s)
        last = out.strip().splitlines()[-1][:110]
        # A copy that doesn't compile shows nothing.
        ran = "executed=" in out and "refused=0" in out
        if code and ran: print(f"caught: {name}: {last}")
        else: missed += 1; print(f"{'MISSED' if ran else 'NOT BUILT'}: {name}: {last}")
print(f"{total - missed} of {total}")
sys.exit(missed != 0)
