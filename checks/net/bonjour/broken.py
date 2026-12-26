#!/usr/bin/env python3
"""Deliberately broken copies of blood/net/bonjour: each must be caught, by the
comparison with simple-dns (codec) or by the package's own tests (machines).
  broken.py SCRATCH [first last]
Needs `blood` on PATH. Ends 0 when every copy is caught."""
import concurrent.futures as cf, os, pathlib, shutil, subprocess, sys

HERE = pathlib.Path(__file__).resolve().parent
SRC = HERE / "../../../blood/net/bonjour"
C, M = "codec", "machine"
COPIES = [
    (C, "dns.blood", "if to >= p {", "if to > p + 9 {", "pointers may go forward"),
    (C, "dns.blood", "out.len() + 1 + n >= MAX_NAME", "out.len() + 1 + n > MAX_NAME", "names a byte too long"),
    (C, "dns.blood", "if n > MAX_LABEL ||", "if n > MAX_LABEL + 64 ||", "labels over 63 bytes"),
    (C, "dns.blood", "flush: class & TOP != 0", "flush: false", "no cache flush bit read"),
    (C, "dns.blood", "w.out.push_u16_be(if q.unicast { q.class | TOP } else { q.class })", "w.out.push_u16_be(q.class)", "no QU bit written"),
    (C, "dns.blood", "if at != end { fail std.Malformed { at: end } }\n", "", "TXT strings past their end"),
    (C, "dns.blood", "window <= before", "window < before", "a type window twice"),
    (C, "dns.blood", "n > 32 ||", "n > 33 ||", "a window of 33 bytes"),
    (C, "dns.blood", "if w.out.len() < 0x4000 {", "if w.out.len() < 0x8000 {", "pointers beyond their reach"),
    (C, "dns.blood", "if !std.bytes.eq(d[p + 1..p + 1 + n], name[i + 1..i + 1 + n])", "if !same_name(d[p + 1..p + 1 + n], name[i + 1..i + 1 + n])", "a pointer changes a name's case"),
    (C, "dns.blood", "if at + 4 > end {", "if at + 4 > d.len() {", "an address read past its record"),
    (M, "dns.blood", "if p >= d.len() { return false }\n", "", "a repeating name read past the message"),
    (M, "responder.blood", "if sent < PROBES {", "if sent < 0 {", "no probing"),
    (M, "responder.blood", "const PROBES: u64 = 4", "const PROBES: u64 = 3", "no probe after the second in which macOS keeps silent"),
    (M, "responder.blood", "const LAST_PROBE: u64 = 600", "const LAST_PROBE: u64 = 450", "that probe too early"),
    (M, "responder.blood", ".Less => return true,", ".Less => return false,", "nobody gives way"),
    (M, "responder.blood", "if instance { r.instance_no = r.instance_no + 1 }", "", "a taken name kept"),
    (M, "responder.blood", "for x in mut m.answers { x.ttl = 0 }", "", "a goodbye that is none"),
    (M, "responder.blood", "x.ttl = std.num.min(x.ttl, 10)", "x.ttl = x.ttl", "long times for plain clients"),
    (M, "responder.blood", "k.ttl >= x.ttl / 2", "k.ttl >= x.ttl / 4", "known answers believed too long"),
    (M, "responder.blood", "kind: bonjour.dns.ANY, class: bonjour.dns.IN, unicast: false }", "kind: bonjour.dns.ANY, class: bonjour.dns.IN, unicast: true }", "a probe whose answer another program may get"),
    (M, "responder.blood", "recent && !here", "recent", "an answer that another program may get"),
    (M, "responder.blood", "reply.id = m.id", "reply.id = 0", "a plain client's number lost"),
    (M, "browser.blood", "if from.port() != bonjour.responder.PORT { return }", "", "answers from any port"),
    (M, "browser.blood", "if e.asked > 3 { return std.u64.MAX }", "return std.u64.MAX", "records not asked for again"),
    (M, "browser.blood", "b.cache.retain { e => e.until > now }", "", "records kept for ever"),
    (M, "browser.blood", "missing(mut b, now, mut questions)", "", "what is missing not asked for"),
    (M, "vulti.blood", "c >= 'a' && c <= 'f'", "c >= 'a' && c <= 'e'", "a name with f is no automatic one"),
]


def run(i):
    kind, name, old, new, why = COPIES[i]
    d = SCRATCH / f"b{i}"
    shutil.rmtree(d, ignore_errors=True)
    shutil.copytree(SRC, d / "bonjour", ignore=shutil.ignore_patterns(".blood"))
    f = d / "bonjour" / name
    s = f.read_text()
    assert s.count(old) >= 1, f"copy {i} ({why}): the text to break is not there"
    f.write_text(s.replace(old, new))
    env = dict(os.environ, BLOOD_JOBS="1", BLOOD_CACHE_DIR=str(d / "cache"))
    if kind == M:
        r = subprocess.run(["blood", "--db", str(d / "db"), "test", "."], cwd=d / "bonjour", env=env, capture_output=True, text=True, timeout=300)
        out = r.stdout + r.stderr
        built = "refused=0" in out and "executed=0" not in out
        caught = built and r.returncode != 0 and "failed=0" not in out
        note = next((l for l in reversed(out.splitlines()) if "failed=" in l), out[-300:])
    else:
        r = subprocess.run([HERE / "build-blood.sh", d / "lib", d / "bonjour"], env=env, capture_output=True, text=True, timeout=300)
        if r.returncode:
            return i, why, False, "does not build: " + (r.stdout + r.stderr)[-300:]
        env.update(VN_LIB=str(d / "lib"), CARGO_TARGET_DIR=str(d / "t"))
        r = subprocess.run(["cargo", "build", "--offline", "--locked", "--release", "-q", "-j1"], cwd=HERE, env=env, capture_output=True, text=True, timeout=300)
        assert r.returncode == 0, r.stderr
        try:
            r = subprocess.run([d / "t/release/vn-bonjour", "1", "20000"], capture_output=True, text=True, timeout=40)
        except subprocess.TimeoutExpired:
            return i, why, True, "never ends (40 s; the right one takes 6)"
        caught = r.returncode != 0
        note = (r.stdout + r.stderr).strip().splitlines()[-1][-150:]
    return i, why, caught, note


SCRATCH = pathlib.Path(sys.argv[1]).resolve()
SCRATCH.mkdir(parents=True, exist_ok=True)
which = range(len(COPIES)) if len(sys.argv) < 4 else range(int(sys.argv[2]), int(sys.argv[3]))
ok = 0
with cf.ThreadPoolExecutor(3) as pool:
    for i, why, caught, note in pool.map(run, which):
        ok += caught
        shutil.rmtree(SCRATCH / f"b{i}", ignore_errors=True)
        print(f"{'caught' if caught else 'NOT CAUGHT'}  {i:2} {why}: {note}", flush=True)
print(f"{ok} of {len(which)} caught")
sys.exit(ok != len(which))
