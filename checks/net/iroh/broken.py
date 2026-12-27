#!/usr/bin/env python3
"""broken.py BLOOD DB W: breaks the raw-key handshake in the workspace W (stage.sh) one way at a time, and wants the tests of
raw_key_tests.blood to fail each time. W is put back after each."""
import pathlib, subprocess, sys
blood, db, w = sys.argv[1], sys.argv[2], pathlib.Path(sys.argv[3])
T = w / "bquic/tls"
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
    ("another order of suites", "raw_key.blood", "[.Aes256GcmSha384, .Aes128GcmSha256,", "[.Aes128GcmSha256, .Aes256GcmSha384,"),
    ("a key that isn't the identity's", "raw_key.blood", "if !identities[0].key.matches(spki_range(), identities[0].chain[0])", "if false"),
]
def run():
    r = subprocess.run([blood, "--db", db, "test", "--release", "bquic/tls/raw_key_tests.blood"], cwd=w, capture_output=True, text=True, timeout=200)
    out = r.stdout + r.stderr
    return r.returncode, out
code, out = run()
if code: sys.exit("the whole copy fails:\n" + out[-2000:])
print("whole:", out.strip().splitlines()[-1])
missed = 0
for name, file, old, new in CASES:
    p = T / file; s = p.read_text()
    if old not in s: sys.exit(f"{name}: not found in {file}")
    p.write_text(s.replace(old, new))
    try: code, out = run()
    finally: p.write_text(s)
    last = out.strip().splitlines()[-1][:110]
    # A copy that doesn't compile shows nothing.
    ran = "executed=" in out and "refused=0" in out
    if code and ran: print(f"caught: {name}: {last}")
    else: missed += 1; print(f"{'MISSED' if ran else 'NOT BUILT'}: {name}: {last}")
print(f"{len(CASES) - missed} of {len(CASES)}")
sys.exit(missed != 0)
