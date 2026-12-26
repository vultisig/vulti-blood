#!/usr/bin/env python3
"""Deliberately broken copies of blood/net/nacl and blood/net/derp. Each is
built and must be caught, by the check named:
  T the packages' own tests    B `vd-derp box`    S `vd-derp stream`
  L `vd-derp live`, on real sockets    M secrets.sh (branches, what is left in memory)
Every check but M and L is run on every copy, to see what each is worth.
  broken.py OUT [first last]
Needs what run.sh needs. Ends 0 when every copy is caught by the check named."""
import concurrent.futures as cf, os, pathlib, shutil, subprocess, sys

HERE = pathlib.Path(__file__).resolve().parent
SRC = HERE / "../../../blood/net"
N, D = "nacl/nacl.blood", "derp/client.blood"
COPIES = [
    ("B", N, "rotate_left(18)\n}\n\n/// The 20", "rotate_left(17)\n}\n\n/// The 20", "one rotation of the single block"),
    ("B", N, "quarter(mut x, 10, 11, 8, 9)", "quarter(mut x, 10, 11, 9, 8)", "a row round's order"),
    ("B", N, "n.to_u32(), (n >> 32).to_u32())", "n.to_u32(), 0)", "the high half of the block number, single block"),
    ("B", N, "((n + 5) >> 32).to_u32()", "(n >> 32).to_u32()", "the high half of the block number, one lane of eight"),
    ("B", N, "let no: u64 = 8\n", "let no: u64 = 0\n", "the key stream begins again after 512 bytes"),
    ("B", N, "if want > 128 {\n        blocks8", "if want > 129 {\n        blocks8", "129 bytes of stream wanted, 128 made"),
    ("B", N, "if !std.crypto.ct_eq_fixed(tag, sealed[0..16]) { return false }", "if !std.crypto.ct_eq_fixed(tag[0..15], sealed[0..15]) { return false }", "a tag's last byte not looked at"),
    ("B", N, "|| std.crypto.ct_eq_fixed(public, none) {", "{", "a public key of zeros taken"),
    ("B", N, "    hsalsa20(raw, zero, mut out)\n}", "    out = raw\n}", "the box key is the bare X25519 secret"),
    ("M", N, "    scrub(1) == 0\n", "    true\n", "X25519's secret left on the stack"),
    ("M", N, "    defer std.mem.volatile_zero(mut subkey)\n    hsalsa20(shared, nonce[0..16], mut subkey)\n    let ks: [u8; 512] = [0; 512]\n    let n = plain", "    hsalsa20(shared, nonce[0..16], mut subkey)\n    let ks: [u8; 512] = [0; 512]\n    let n = plain", "sealing leaves the subkey"),
    ("M", N, "    defer std.mem.volatile_zero(mut ks[0..made(want)])\n", "", "the key stream left"),
    ("M", N, "    if !std.crypto.ct_eq_fixed(tag, sealed[0..16]) { return false }", "    for i in 0..16 { if tag[i] != sealed[i] { return false } }", "a tag compared byte by byte"),
    ("M", D, "        key: std.crypto.Secret.init_with", "        part0: private[0..32].to_vec(),\n        key: std.crypto.Secret.init_with", "the client keeps a copy of the private key"),
    ("M", D, "    let k: [u8; 32] = [0; 32]\n    defer std.mem.volatile_zero(mut k)\n    let shared", "    let k: [u8; 32] = [0; 32]\n    let shared", "the private key left on the stack by the greeting"),
    ("M", D, "    defer std.mem.volatile_zero(mut k)\n    let _ = std.slice.copy_bytes(mut k, c.key.expose_bytes())\n    let nonce", "    let _ = std.slice.copy_bytes(mut k, c.key.expose_bytes())\n    let nonce", "the box key left on the stack by the server info"),
    ("T", D, "if c.answered > MAX_ANSWER { fail .BadAnswer }\n", "", "an HTTP answer without end"),
    ("S", D, "if status != 101 { fail .Refused { status } }", "", "any status taken"),
    ("S", D, "n > MAX_GREETING", "n > MAX_FRAME", "a greeting of any length"),
    ("S", D, "if !std.bytes.eq(body[0..8], MAGIC) { fail .BadGreeting }\n", "", "the magic not looked at"),
    ("S", D, "if n > MAX_FRAME { fail .TooLong }\n", "", "a frame of any length passed over"),
    ("T", D, "        RECV_PACKET | HEALTH => {\n            if n > MAX_KEPT { fail .TooLong }", "        RECV_PACKET | HEALTH => {", "a packet of up to 1 MiB kept"),
    ("S", D, "if kind == RECV_PACKET && n < 32 {", "if kind == RECV_PACKET && n < 31 {", "a packet too short for its key"),
    ("S", D, "PING | PONG | RESTARTING => if n < 8 {", "PING | PONG | RESTARTING => if n < 9 {", "a ping of 8 bytes dropped"),
    ("S", D, "header(mut tx, PONG, 8)", "header(mut tx, PING, 8)", "a ping answered with a ping"),
    ("S", D, "if body.len() > 32 { body[32] } else { 0 }", "0", "why a peer is gone, lost"),
    ("S", D, "    let .Some(plain) = nacl.open(k, nonce, body[24..body.len()]) else { fail .BadInfo }", "    let .Some(plain) = nacl.open(k, nonce, body[24..body.len()]) else { c.phase = .Up; return .Ready { bytes_per_second: 0, burst: 0 } }", "a server info that does not open is let pass"),
    ("S", D, "if !end.at_end() { fail std.json.Bad { at: end.offset(), field: .None, expected: \"the end\", found: .Other } }", "", "more after the server info's JSON"),
    ("S", D, "if (if b >= 'A' && b <= 'Z' { b + 32 } else { b }) != lower.byte(i)", "if b != lower.byte(i)", "JSON names by their case"),
    ("S", D, "'<' => b.push_str(\"\\\\u003c\"),\n", "", "an app name's < as it is"),
    ("S", D, "at = at + n\n            if c.rest > 0 { return }", "at = at + n\n            if false { return }", "a frame's unkept end taken for the next frame"),
    ("S", D, "            c.part.clear()\n            begin", "            begin", "a header left in front of its body"),
    ("T", D, "if !c.may_send() { fail .NotReady }", "", "sending before the relay is told who we are"),
    ("T", D, "            c.phase = .Dead\n            c.key", "            c.key", "a client that lives on after a failure"),
    ("T", D, "|| b == ':' || b == '[' || b == ']'\n}", "|| b == ':' || b == '[' || b == ']' || b == '\\r' || b == '\\n' || b == ' '\n}", "a host that writes HTTP lines of its own"),
    ("T", D, "if !(c.phase is .Answer) || c.answered > 0 { return false }", "if !(c.phase is .Answer) { return false }", "a fast start after the relay has begun to answer"),
    ("T", D, "    tx.clear()\n    request(c, true", "    request(c, true", "two requests"),
    ("T", D, "    if fast { tx.push_str", "    if false { tx.push_str", "a fast start the relay is not told of"),
    ("L", D, "CLIENT_INFO, 32 + 24 + sealed.len()", "CLIENT_INFO, 32 + 24 + sealed.len() - 1", "client info a byte short"),
]


def sh(args, limit, **env):
    try:
        r = subprocess.run([str(a) for a in args], env=dict(os.environ, BLOOD_JOBS="1", **env), capture_output=True, text=True, timeout=limit)
        return r.returncode, r.stdout + r.stderr
    except subprocess.TimeoutExpired:
        return -1, "did not end"


def run(i):
    kind, name, old, new, why = COPIES[i]
    d = SCRATCH / f"b{i}"
    shutil.rmtree(d, ignore_errors=True)
    for p in ("nacl", "derp"):
        shutil.copytree(SRC / p, d / "src" / p)
    f = d / "src" / name
    s = f.read_text()
    assert s.count(old) >= 1, f"copy {i} ({why}): the text to break is not there"
    s = s.replace(old, new, 1)
    if "part0" in new:
        s = s.replace("    priv host: str\n", "    priv host: str\n    priv part0: Vec<u8>\n", 1)
        # Read once, or the compiler leaves the copy out.
        s = s.replace("    c.phase = .Info\n", "    c.phase = .Info\n    let _ = c.part0[c.app.len() & 31].black_box()\n", 1)
    f.write_text(s)
    code, out = sh([HERE / "build.sh", d / "out", "libllvm", d / "src"], 300)
    if code:
        return i, kind, why, False, "does not build: " + out[-400:]
    vd = d / "out/vd-derp"
    got, notes = [], {}
    def note(k, code, out):
        if code:
            got.append(k)
            lines = [l for l in out.strip().splitlines() if l.strip()] or ["-"]
            notes[k] = next((l for l in lines if "MISMATCH " in l or "NOT AS MEANT" in l or "seal" in l and "x 8 bytes" in l or "shared " in l and "x 8 bytes" in l or "client " in l and "x 8 bytes" in l), lines[-1])[:170]
    code, out = sh([HERE / "test.sh", d / "t", d / "src"], 300, VN_DEBUG_ONLY="1")
    if "executed=0" in out or "refused=0" not in out:
        return i, kind, why, False, "the tests did not run: " + out[-300:]
    note("T", code, out)
    note("B", *sh([vd, "box", 1, 4000], 60))
    note("S", *sh([vd, "stream", 1, 6000], 60))
    if kind == "M":
        code, out = sh([HERE / "secrets.sh", d / "out"], 90)
        if out.count("(planted)") != 3 or "ran to the end" not in out:
            return i, kind, why, False, "secrets.sh did not run: " + out[-300:]
        note("M", code, out)
    if kind == "L":
        note("L", *sh([HERE / "../tailcat-peer/loopback.sh", vd, "live", d / "out/derp-tool"], 90))
    shutil.rmtree(d, ignore_errors=True)
    return i, kind, why, kind in got, "".join(got) + ": " + notes.get(kind, "")


SCRATCH = pathlib.Path(sys.argv[1]).resolve()
SCRATCH.mkdir(parents=True, exist_ok=True)
which = range(len(COPIES)) if len(sys.argv) < 4 else range(int(sys.argv[2]), int(sys.argv[3]))
ok = 0
with cf.ThreadPoolExecutor(2) as pool:
    for i, kind, why, caught, note in pool.map(run, which):
        ok += caught
        shutil.rmtree(SCRATCH / f"b{i}", ignore_errors=True)
        print(f"{'caught' if caught else 'NOT CAUGHT'} {i:2} {kind} {why}. By {note}", flush=True)
print(f"{ok} of {len(which)} caught by the check meant for them")
sys.exit(ok != len(which))
