#!/usr/bin/env python3
"""Deliberately broken copies of blood/net/wireguard: each must be caught, by the package's own
tests, by the comparison with wireguard-go, or by the search for secrets left in memory.
  broken.py SCRATCH [numbers]
SCRATCH is run.sh's (its Go program is used). Needs `blood` on PATH. It stops at the first that sees it.
Ends 0 when every copy is caught."""
import concurrent.futures as cf, os, pathlib, shutil, subprocess, sys

HERE = pathlib.Path(__file__).resolve().parent
SRC = HERE / "../../../blood/net/wireguard"
H, N, R, T = "hash.blood", "noise.blood", "replay.blood", "tunnel.blood"
COPIES = [
    (H, "block[i] ^ 0x6a", "block[i] ^ 0x6b", "a wrong outer pad"),
    (H, "if key.len() > 64 {", "if key.len() > 63 {", "a 64-byte HMAC key hashed first"),
    (H, "hmac(prk, t2, [3u8], mut t3)", "hmac(prk, t1, [3u8], mut t3)", "KDF3's third key from its first"),
    (H, "    defer std.mem.volatile_zero(mut prk)\n    hmac(key, input, \"\", mut prk)\n    hmac(prk, [1u8], \"\", mut t1)\n    hmac(prk, t1, [2u8], mut t2)\n}",
        "    hmac(key, input, \"\", mut prk)\n    hmac(prk, [1u8], \"\", mut t1)\n    hmac(prk, t1, [2u8], mut t2)\n}", "KDF2's inner key not wiped"),
    (R, "if counter >= limit", "if counter > limit", "the counter limit itself taken"),
    (R, "w.last - counter > WINDOW", "w.last - counter >= WINDOW", "a window one short"),
    (R, "w.last - counter > WINDOW", "w.last - counter > WINDOW + 1", "a window one long"),
    (R, "for i in 0..ahead { w.ring[(current + 1 + i) & (BLOCKS - 1)] = 0 }", "", "old marks not cleared"),
    (R, "    fresh\n}", "    true\n}", "replays taken"),
    (N, "    if !std.crypto.ct_eq_fixed(who, k.peer) { return false }\n", "", "any static key taken"),
    (N, "    k.chain.mix_psk(k.psk, mut key)\n", "    k.chain.mix_psk(NO_PSK, mut key)\n", "the answer without the pre-shared key"),
    (N, "    k.trial.mix_psk(k.psk, mut key)\n", "    k.trial.mix_psk(NO_PSK, mut key)\n", "the answer read without the pre-shared key"),
    (N, "    good && scrub(1) == 0\n", "    good || scrub(1) == 0\n", "an all-zero X25519 result taken"),
    (N, "    good && scrub(1) == 0\n", "    good\n", "X25519's result left on the stack"),
    (N, "    if !shared(k.ephemeral, k.peer, mut secret) { return false }\n    k.chain.mix_key(secret)\n", "    k.chain.mix_key(secret)\n", "the answer without the static key"),
    (N, "m[0..at + 16], mut mac)", "m[0..at], mut mac)", "mac2 without mac1 under it"),
    (N, "    k.last_mac = mac\n", "", "cookies bound to no mac1"),
    (N, "nanos.to_u32() & 0xff00_0000", "nanos.to_u32()", "time stamps not whitened"),
    (N, "0x4000_0000_0000_000au64", "0x4000_0000_0000_0000u64", "ten seconds off TAI"),
    (N, "    std.crypto.ct_eq_fixed(mac, m[at..at + 16])", "    true", "mac1 not checked"),
    (N, "    std.mem.volatile_zero(mut k.ephemeral)\n", "", "the ephemeral key kept"),
    (T, "        && std.bytes.cmp(stamp, t.stamp) is .Greater\n", "", "old first messages answered"),
    (T, "since(now, at) <= HANDSHAKE_GAP", "since(now, at) < HANDSHAKE_GAP", "two first messages in 20 ms"),
    (T, "    if t.pairs[i].next >= REJECT_AFTER_MESSAGES ||", "    if t.pairs[i].next > REJECT_AFTER_MESSAGES ||", "one packet too many"),
    (T, "t.pairs[i].created) >= REJECT_AFTER_TIME { return .None }", "t.pairs[i].created) > REJECT_AFTER_TIME { return .None }", "sending at 180 s"),
    (T, "    if since(now, t.pairs[i].created) > REJECT_AFTER_TIME { return }\n", "", "old keys open for ever"),
    (T, "    p.next = counter + 1\n", "", "the same nonce again"),
    (T, "let fill = (16 - inner.len() % 16) % 16", "let fill = 16 - inner.len() % 16", "a full block of padding"),
    (T, "let fill = (16 - inner.len() % 16) % 16", "let fill = 0u64", "no padding"),
    (T, "t.pairs[i].next > REKEY_AFTER_MESSAGES", "false", "no rekey after messages"),
    (T, "(t.pairs[i].initiator && since(now, t.pairs[i].created) > REKEY_AFTER_TIME)", "since(now, t.pairs[i].created) > REKEY_AFTER_TIME", "the responder rekeys too"),
    (T, "(t.pairs[i].initiator && since(now, t.pairs[i].created) > REKEY_AFTER_TIME)", "false", "no rekey after time"),
    (T, "since(now, at) < REKEY_TIMEOUT", "since(now, at) < 1_000", "first messages every second"),
    (T, "if t.attempts > MAX_ATTEMPTS {", "if t.attempts >= MAX_ATTEMPTS {", "given up one try early"),
    (T, "REKEY_TIMEOUT + t.jitter.below(JITTER)))\n}", "REKEY_TIMEOUT))\n}", "retries without jitter"),
    (T, "KEEPALIVE_TIMEOUT + REKEY_TIMEOUT + t.jitter.below(JITTER)", "KEEPALIVE_TIMEOUT + t.jitter.below(JITTER)", "a new handshake after 10 s of silence"),
    (T, "    if plain.len() > 0 && t.keepalive.is_none()", "    if t.keepalive.is_none()", "keepalives answer keepalives"),
    (T, "    if plain.len() > 0 && t.keepalive.is_none()", "    if plain.len() > 0", "keepalives put off by each packet"),
    (T, "        if !t.last_minute && ", "        if ", "asking again and again near the end"),
    (T, "            t.previous = t.current\n        }\n", "            wipe_pair(mut t, t.current)\n        }\n", "the last keys dropped at a rekey"),
    (T, "        t.previous = t.current\n        t.current = .Some(i)\n        t.coming = .None\n", "        t.current = .Some(i)\n        t.coming = .None\n", "the responder's last keys lost"),
    (T, "    let first = t.coming is .Some(c) && c == i\n", "    let first = false\n", "new keys never taken into use"),
    (T, "        t.coming = .Some(i)\n    }\n    t.zero", "        t.current = .Some(i)\n    }\n    t.zero", "the responder sends before it is confirmed"),
    (T, "    if t.queue.len() >= MAX_QUEUE { drop_first(mut t) }\n", "", "a queue without end"),
    (T, "            clear_queue(mut t)\n            if t.zero", "            if t.zero", "waiting packets kept after giving up"),
    (T, "    if n > p.len() || n < 20 { 0 } else { n }", "    p.len()", "padding given to the caller"),
    (T, "    if n > p.len() || n < 20 { 0 } else { n }", "    if n < 20 { 0 } else { std.num.min(n, p.len()) }", "packets cut short taken"),
    (T, "    let kind = u32_at(datagram, 0)\n", "    let kind = u32_at(datagram, 0) & 0x7fff_ffff\n", "Tailscale's retry bit taken"),
    (T, "if t.has_mac && is_ours(t, u32_at(datagram, 4)) && ", "if t.has_mac && ", "cookies for another index"),
    (T, "since(now, at) <= COOKIE_TIME", "since(now, at) <= COOKIE_TIME * 2", "cookies used too long"),
    (T, "    t.keys[0].forget()\n    t.state = State.Idle\n    t.pairs[i].live = true", "    t.state = State.Idle\n    t.pairs[i].live = true", "the handshake's keys kept in a session"),
    (T, "    for i in 0..3 { t.pairs[i].wipe() }\n", "    for i in 0..3 { t.pairs[i].live = false }\n", "session keys not wiped"),
    (T, "    t.keys[0].wipe()\n    let Tunnel { .. } = t\n", "    let Tunnel { .. } = t\n", "the private key not wiped"),
    (T, "        t.zero = .None\n        t.forget_all()\n", "        t.zero = .None\n", "keys kept after 540 s"),
    (T, "    while is_ours(t, index) { index = index.wrapping_add(1) }\n", "", "an index in use given out again"),
    (N, "std.crypto.ct_eq_fixed(mac, m[at..at + 16])", "same(mac, m[at..at + 16])", "mac1 compared in a time that tells"),
    (N, "!std.crypto.ct_eq_fixed(who, k.peer)", "!same(who, k.peer)", "the static key compared in a time that tells"),
    (H, "    for i in 0..64 { block[i] = block[i] ^ 0x36 }\n", "    for i in 0..64 { block[i] = if block[i] == 0 { 0x36 } else { block[i] ^ 0x36 } }\n    if block[1] == 0x36 { block[2] = block[2].black_box() }\n", "a branch on a key"),
]


def sh(cmd, d, env, limit=300):
    try:
        r = subprocess.run([str(c) for c in cmd], cwd=d, env=env, stdout=subprocess.PIPE, stderr=subprocess.STDOUT, text=True, timeout=limit)
        return r.returncode, r.stdout
    except subprocess.TimeoutExpired:
        return 2, "never ends"


def run(i):
    name, old, new, why = COPIES[i]
    d = SCRATCH / "broken" / f"b{i}"
    shutil.rmtree(d, ignore_errors=True)
    shutil.copytree(SRC, d / "src", ignore=shutil.ignore_patterns(".blood"))
    f = d / "src" / name
    s = f.read_text()
    assert s.count(old) >= 1, f"copy {i} ({why}): the text to break is not there"
    s = s.replace(old, new, 1)
    if "NO_PSK" in new:
        s += "\nconst NO_PSK: [u8; 32] = [0; 32]\n"
    if "same(" in new:
        s += "\nfn same(a: [u8], b: [u8]) -> bool {\n    for i in 0..a.len() { if a[i] != b[i] { return false } }\n    true\n}\n"
    f.write_text(s)
    env = dict(os.environ, BLOOD_JOBS="1", BLOOD_CACHE_DIR=str(SCRATCH / "broken/cache"), VN_CACHE=str(SCRATCH / "broken/cache"))
    env.pop("BLOOD_RELEASE_CC", None)
    (SCRATCH / "broken/cache").mkdir(exist_ok=True)
    seen = []
    sh([HERE / "stage.sh", d / "ws", d / "src"], d, env)
    _, out = sh(["blood", "--db", d / "db", "test", "blood/net/wireguard"], d / "ws", env, 100)
    if "refused=0" not in out or "executed=0" in out:
        if "never ends" not in out:
            return i, why, [], "does not build: " + out[-400:]
        seen.append("tests")
    elif "failed=0" not in out:
        seen.append("tests")
    if seen:
        return done(d, i, why, seen)
    code, out = sh([HERE / "build-blood.sh", d / "o", "libllvm", d / "src"], d, env)
    if code:
        return i, why, [], "does not build: " + out[-400:]
    for t in ("Hashes", "ReplayWindow", "Messages", "Timeline", "Silence", "Cookie", "WrongKeys", "Hostile", "Hybrid", "Perfect", "Bad"):
        code, out = sh([SCRATCH / "go/vn.test", "-peer", d / "o/wgpeer-libllvm", "-rounds", "2000", "-test.run", f"^Test{t}$"], d, env, 120)
        if code:
            seen.append(t + (" (never ends)" if out == "never ends" else ""))
            return done(d, i, why, seen)
    code, out = sh([HERE / "ct/run.sh", d / "o", "libllvm", d / "src"], d, dict(env, NO_TAINT="1"))
    if "SECRETS LEFT" in out:
        seen.append("residue")
    elif "NEW PLACES" in sh([HERE / "ct/run.sh", d / "o", "libllvm", d / "src"], d, env)[1]:
        seen.append("valgrind")
    return done(d, i, why, seen)


def done(d, i, why, seen):
    shutil.rmtree(d, ignore_errors=True)
    return i, why, seen, ""


SCRATCH = pathlib.Path(sys.argv[1]).resolve()
which = [int(x) for x in sys.argv[2:]] or range(len(COPIES))
ok = 0
with cf.ThreadPoolExecutor(2) as pool:
    for i, why, seen, note in pool.map(run, which):
        ok += bool(seen)
        print(f"{'caught' if seen else 'NOT CAUGHT'}  {i:2} {why}: {', '.join(seen)}{note}", flush=True)
print(f"{ok} of {len(which)} caught")
sys.exit(ok != len(which))
