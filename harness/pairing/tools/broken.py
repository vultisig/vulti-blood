#!/usr/bin/env python3
"""Proof that the harness can fail: builds deliberately broken copies of
blood/pairing (outside the repo) and runs the differential and pin tests, and
Blood's own tests, on each.

    python3 -I harness/pairing/tools/broken.py <scratch dir> [percent of the cases, 5] [names...]

The crate is built without LTO, which is quicker; the answers are the same.
`intact` is the unbroken package built the same way: it must pass. Exit 1 if
it does not, or if a broken copy passes."""
import os, re, shutil, subprocess, sys
from concurrent.futures import ThreadPoolExecutor

HERE = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
ROOT = os.path.dirname(os.path.dirname(HERE))
P = "pairing.blood"

# name, what is broken, [(old, new)]: each old text is there once.
BROKEN = [
    ("intact", "nothing (control)", []),
    ("tag_unchecked_i", "finish does not look at the responder's tag", [("if !tag_ok { fail .HandshakeFailed }", "")]),
    ("tag_unchecked_r", "complete does not look at the initiator's tag", [("if !same_tag(keys.confirm, rest[0..TAG_LEN]) { fail .HandshakeFailed }", "")]),
    ("ecdsa_unchecked", "the ECDSA signature is not checked", [("if !good { fail .HandshakeFailed }", "")]),
    ("mldsa_unchecked", "the ML-DSA signature is not checked", [("try { pq.verify(message, sigs[0..PQ_SIG_LEN])? } catch { _ => { fail .HandshakeFailed } }", "")]),
    ("ek_unchecked", "a KEM key that is none is refused after the KEM's bytes are drawn, not before",
     [("    if !pairing.mlkem.check_ek(ek) { fail .HandshakeFailed }\n", "")]),
    ("pq_pin_i", "finish does not compare the pin's ML-DSA key", [("check_pq(list[n].pq.bytes, peer_pq)?", "let _ = list[n].pq.bytes")]),
    ("pq_pin_r", "complete does not compare the pin's ML-DSA key", [("if r.pin_pq.len() != 0 { check_pq(r.pin_pq, shown)? }", "")]),
    ("last_pin", "of two pins for one key the last counts", [("        if same_key(list[i].ec, identity) { return .Some(i) }\n    }", "        let j = list.len() - 1 - i\n        if same_key(list[j].ec, identity) { return .Some(j) }\n    }")]),
    ("pin_late", "finish looks for the pin after the tag",
     [("    if find_pin(peer, allowed)? is .Some(n) {\n        if allowed is .Some(list) { check_pq(list[n].pq.bytes, peer_pq)? }\n    }\n    let th1", "    let th1"),
      ("    if !tag_ok { fail .HandshakeFailed }", "    if !tag_ok { fail .HandshakeFailed }\n    if find_pin(peer, allowed)? is .Some(n) {\n        if allowed is .Some(list) { check_pq(list[n].pq.bytes, peer_pq)? }\n    }")]),
    ("pin_late_r", "complete looks at the pin's ML-DSA key after the tag and the signatures",
     [("    if r.pin_pq.len() != 0 { check_pq(r.pin_pq, shown)? }\n", ""),
      ("    if ok is .Err(e) {\n        keys.release()\n        fail e\n    }", "    if ok is .Err(e) {\n        keys.release()\n        fail e\n    }\n    if r.pin_pq.len() != 0 {\n        match try check_pq(r.pin_pq, shown) { .Ok(_) => {}, .Err(e) => { keys.release(); fail e } }\n    }")]),
    ("ek_early", "finish looks at the KEM key before it asks for the device's own",
     [("    let me = my_pq()?\n    let r = try i.answer", "    if !pairing.mlkem.check_ek(ek) { fail .HandshakeFailed }\n    let me = my_pq()?\n    let r = try i.answer")]),
    ("respond_pin_late", "respond asks the device for its key before it looks for the pin",
     [("    let pin_pq: Vec<u8> = []\n", "    let pin_pq: Vec<u8> = []\n    let early = my_public()?\n    let _ = same_key(early, early)\n")]),
    ("directions", "complete sends under the key it should receive with", [("send: Direction.new(keys.r2i),\n        recv: Direction.new(keys.i2r)", "send: Direction.new(keys.i2r),\n        recv: Direction.new(keys.r2i)")]),
    ("counter_wraps", "open takes the last count and starts again", [("if s.recv.counter == LAST { fail .Malformed }", ""), ("s.recv.counter = s.recv.counter + 1", "s.recv.counter = s.recv.counter.wrapping_add(1)")]),
    ("nonce_le", "the counter is little-endian in the nonce", [("store_u64_be_slice(mut n, 4, d.counter)", "store_u64_le_slice(mut n, 4, d.counter)")]),
    ("counter_on_failure", "a message that does not open is counted", [("            std.Vec.zeroize(mut out)\n            fail .Decrypt", "            std.Vec.zeroize(mut out)\n            s.recv.counter = s.recv.counter + 1\n            fail .Decrypt")]),
    ("no_aad", "the session id is not bound to a message", [("s.send.nonce(), s.session_id,", "s.send.nonce(), s.session_id[0..0],"), ("s.recv.nonce(), s.session_id,", "s.recv.nonce(), s.session_id[0..0],")]),
    ("context", "a handshake's ML-DSA signature is made under another context", [("message, pairing.pqid.context(), rnd", "message, b\"vulti/id/v2\", rnd")]),
    ("info", "the info of the code is that of a key", [('b"vulti/hs2/code"', 'b"vulti/hs2/key/i2r"')]),
    ("draw_order", "the secret is drawn before the session id", [("    draw(mut session_id)?\n    draw(mut secret)?", "    draw(mut secret)?\n    draw(mut session_id)?")]),
    ("identity_early", "the device is asked for its key before the offer's bytes are drawn", [("    draw(mut session_id)?\n    draw(mut secret)?\n    let identity = my_public()?", "    let identity = my_public()?\n    draw(mut session_id)?\n    draw(mut secret)?")]),
    ("ecdsa_first", "the ECDSA signature is asked for before the ML-DSA randomness is drawn",
     [("    let rnd: [u8; 32] = [0; 32]\n    draw(mut rnd)?", "    let probe: [u8; 256] = [0; 256]\n    let early = Identity.sign(message, mut probe)\n    if early < 0 { fail .Identity { code: early } }\n    let rnd: [u8; 32] = [0; 32]\n    draw(mut rnd)?")]),
    ("version", "an offer of version 2 is read", [("b.len() != OFFER_LEN || b[0] != VERSION", "b.len() != OFFER_LEN || (b[0] != VERSION && b[0] != 2)")]),
    ("purpose", "purpose 7 is read as Cosign", [("        6 => .Cosign,\n        _ =>", "        6 | 7 => .Cosign,\n        _ =>")]),
    ("hex_colon", "a colon counts as a hex digit", [("in_range(x, 48, 57)", "in_range(x, 48, 58)")]),
    ("http_link", "the http link is not taken off", [('    if is_under(t, "http://vulti.org/c#") { return t[19..] }\n', "")]),
    ("trim_ascii", "only ASCII white space is trimmed", [("|| c == 0x20 || c == 0x85 || c == 0xA0 ||", "|| c == 0x20 ||")]),
    ("bare_link", "the link alone is taken off too", [("if s.len() <= head.len() { return false }", "if s.len() < head.len() { return false }")]),
    ("code_five", "the code is one digit short of its zeros in front", [("% 1000000, 6)", "% 1000000, if std.bytes.load_u32_be(code, 0) % 1000000 < 100000 { 5 } else { 6 })")]),
    ("roster_order", "a roster is hashed in the order its devices were put in", [("if x.id >= id && std.mem.take", "if x.id == id && std.mem.take")]),
    ("roster_first", "a roster keeps the first pin of an id",
     [("pub fn Roster.insert(mut r: Roster, id: u8, move pin: Pin) {\n", "pub fn Roster.insert(mut r: Roster, id: u8, move pin: Pin) {\n    for d in r.devices { if d.id == id { return } }\n")]),
    ("short_end", "a signed end with no DER is split", [("if b.len() - at <= PQ_LEN + TAG_LEN + PQ_SIG_LEN", "if b.len() - at < PQ_LEN + TAG_LEN + PQ_SIG_LEN")]),
    ("zero_scalar", "generate takes the first 32 bytes as they are", [("        if usable(ec) { break }\n", "        if usable(ec) || true { break }\n")]),
]

work = os.path.abspath(sys.argv[1])
percent = sys.argv[2] if len(sys.argv) > 2 else "5"
only = sys.argv[3:]
todo = [b for b in BROKEN if not only or b[0] in only]
env = dict(os.environ, PATH=os.environ["PATH"] + ":" + os.path.expanduser("~/.blood/bin"), BLOOD_TOOLCHAIN_AUTO="0", BLOOD_OFFLINE="1", VPR_PERCENT=percent)

def run(cmd, cwd, **more):
    return subprocess.run(cmd, cwd=cwd, env=dict(env, **more), stdout=subprocess.PIPE, stderr=subprocess.STDOUT, text=True, errors="replace")

def build(b):
    name, _, edits = b
    d = os.path.join(work, name)
    pkg = os.path.join(d, "pairing")
    shutil.rmtree(d, ignore_errors=True)
    shutil.copytree(os.path.join(ROOT, "blood/pairing"), pkg, ignore=shutil.ignore_patterns(".blood"))
    text = open(os.path.join(pkg, P)).read()
    for old, new in edits:
        assert text.count(old) == 1, f"{name}: {text.count(old)} of the text to break: {old!r}"
        text = text.replace(old, new)
    open(os.path.join(pkg, P), "w").write(text)
    r = run([os.path.join(HERE, "build-blood.sh")], ROOT, VPR_PKG=pkg, VPR_OUT=os.path.join(d, "lib"))
    if r.returncode:
        return name, "does not build:\n" + r.stdout[-1500:], ""
    t = run(["blood", "test"], pkg).stdout
    shutil.rmtree(os.path.join(pkg, ".blood"), ignore_errors=True)
    return name, None, (re.findall(r"passed=\d+ failed=\d+", t) or ["no result"])[-1]

os.makedirs(work, exist_ok=True)
with ThreadPoolExecutor(4) as pool:
    built = {n: (e, t) for n, e, t in pool.map(build, todo)}

wrong = 0
target = os.path.join(work, "target")
for name, what, _ in todo:
    err, own = built[name]
    if err:
        print(f"{name}: {err}", flush=True)
        wrong += 1
        continue
    r = run(["cargo", "test", "--offline", "--release", "--no-fail-fast", "--", "--test-threads=1", "--nocapture"], HERE,
            CARGO_TARGET_DIR=target, CARGO_PROFILE_RELEASE_LTO="off", VPR_BLOOD_LIB_DIR=os.path.join(work, name, "lib"))
    open(os.path.join(work, name + ".txt"), "w").write(r.stdout)
    runs = re.findall(r"(\w+): \d+ cases from .*?, (\d+) comparisons, \d+ refusals among them, (\d+) mismatches", r.stdout)
    fails = [f"{t} {m}/{c}" for t, c, m in runs if m != "0"]
    pins = "reproduced" if "6 pins reproduced" in r.stdout else "NOT reproduced"
    # A test that could not go on with what Blood gave it has failed too.
    crashed = re.findall(r"^thread '(\w+)' .* panicked", r.stdout, re.M)
    fails += [f"{t} stopped" for t in crashed if t not in " ".join(fails)]
    caught = bool(fails)
    if caught == (name == "intact") or (not caught and len(runs) != 9):
        wrong += 1
    print(f"{name}: {what}\n    {'CAUGHT' if caught else 'passes'}; {len(runs)} tests ran; {', '.join(fails) or 'none fail'}\n    the core's pins {pins}; Blood's own tests: {own}", flush=True)
sys.exit(bool(wrong))
