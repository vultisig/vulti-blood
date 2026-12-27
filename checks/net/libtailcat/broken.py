#!/usr/bin/env python3
"""Deliberately broken copies of blood/net/libtailcat, each of which same.py, live.py or again.py must catch:
broken.py FOLDER_OF_TAILCAT_H REAL.so PEER SCRATCH [NUMBER ...]. About 40 s each; 99 is an unbroken copy, which none may."""
import os, pathlib, re, shlex, shutil, subprocess, sys

HERE = pathlib.Path(__file__).resolve().parent
TOP = HERE.parents[2]
COPIES = [
    ("tc.c", "if ((!buffer && capacity) || ", "if (", "NULL handed on", "same"),
    ("tc.c", "*out = s == TC_CLOSED || (", "*out = (", "a closed handle is not readable", "same"),
    ("text.blood", "if !end.at_end() { fail", "if false { fail", "more after the configuration", "same"),
    ("text.blood", "if zero(c.key) {", "if false {", "a key that is none", "same"),
    ("text.blood", 'hexed("discokey:", a.disco)', 'hexed("discokey:", a.server)', "the wrong key told", "same"),
    ("wait.blood", "        k.cancelled = true\n        wake(mut k.flags)\n", "        k.cancelled = true\n", "a cancelled call goes on waiting", "blood-blood"),
    ("wait.blood", "else if now >= until { .Some(timed_out()) }", "else if false { .Some(timed_out()) }", "a deadline ignored", "same"),
    ("api.blood", "    let ok = match find(h, true)? {", "    let ok = match find(h, false)? {", "a handle lives on after its close", "same"),
    ("api.blood", "end(find(x, true) catch { _ => continue })", "let _ = x", "handles left when their peer is closed", "again"),
    ("api.blood", "        if want.any({ k => k is .NoToken }) {", "        if false {", "refused in another order", "same"),
    ("api.blood", "    defer wrote(c.p, c.serial)\n", "", "the right to write kept", "blood-blood hangs"),
    ("engine.blood", "        nudge(s)\n        f\n", "        f\n", "a close that waits for the relay's next word", "again hangs"),
    ("engine.blood", "(ready && p.with_mutex", "(take && p.with_mutex", "nothing is said until a timer runs out", "again hangs"),
    ("engine.blood", "    if t != 0 { Thread.join(t) }\n", "", "threads left", "again"),
    ("engine.blood", "s.node[0].unlisten(port)", "let _ = port", "a closed listener goes on listening", "blood-blood"),
    ("engine.blood", "if s.items[i].conn is .Some(id) { s.node[0].release(id) }", "if s.items[i].conn is .Some(id) { let _ = id }", "a closed connection is not closed", "blood-blood"),
    ("engine.blood", ".PeerFinished | .Closed => no(Bad", ".PeerFinished => .None, .Closed => no(Bad", "the peer's end not told", "blood-blood"),
    ("tc.c", "yes == 1 ? 1 : 2", "yes ? 1 : 2", "anything but 0 taken for a yes", "judge"),
    ("tc.c", "1 : NO_ROOTS ? 2 : 0", "1 : 0", "no judge on iOS not refused outright", "judge"),
    ("engine.blood", "let yes = a == 1 && now < l.until", "let yes = a != 2", "a judge that does not answer taken for a yes", "judge"),
    ("engine.blood", "if a == 0 && now < l.until", "if a == 0", "a judge waited for without end", "judge"),
    ("engine.blood", "Judge.begin(b, std.bytes.of_str(l.host), l.common)", "Judge.begin(b, \"localhost\", l.common)", "the judge asked for another host", "judge"),
    ("engine.blood", "if e is .BadCertificate { forget_roots(Kept.swap(0)) }", "", "old roots kept though they refuse a relay", "kept"),
    ("engine.blood", "if e is .BadCertificate { fail Lost { why: if l.given { REFUSED } else { NO_ROOTS } } }", "", "a relay that is refused says nothing", "refused"),
    ("engine.blood", "    let given = store.len() > 0\n", "    let given = true\n", "no roots at all from the system not told", "refused"),
    ("engine.blood", "if b.code == TIMEOUT { fail late(p) }", "", "why a call waited in vain not told", "refused"),
    ("engine.blood", "if !s.trouble.is_empty() { s.trouble = \"\" }", "", "the trouble told when it is over", "refused"),
    ("engine.blood", "millis() < v.at + ROOTS_MS", "true", "roots kept for ever", "kept short"),
    ("nearest.blood", "over: r.host.is_empty() || r.avoid }", "over: r.host.is_empty() }", "a relay to be avoided asked", "nearest"),
    ("nearest.blood", "one.avoid = false", "one.avoid = true", "a kept one to be avoided not measured", "nearest"),
    ("nearest.blood", ".Some(us / 1000)", ".Some(us)", "microseconds for milliseconds", "nearest"),
    ("nearest.blood", "k.area.is_some() && k.map == url", "k.area.is_some()", "a region of another map used", "nearest"),
    ("nearest.blood", "if pick is .Any { used = from_address(x) ?? used }", "", "told otherwise than the address has it", "nearest"),
    ("nearest.blood", "if (map[i].id ?? 0) != 0 { from.push(i) }", "from.push(i)", "any, also one without a number", "nearest"),
    ("nearest.blood", "    if given { fail invalid", "    if false { fail invalid", "a region given and passed over", "nearest"),
    ("nearest.blood", "    if !keys { fail", "    if false { fail", "other keys at each try", "nearest"),
    ("nearest.blood", "std.num.min(e.moved + e.patience, begun + 3 * e.patience)", "begun + 3 * e.patience", "12 s for a relay that says nothing", "nearest"),
    ("nearest.blood", "if moved { s.list[i].moved = now }", "s.list[i].moved = now", "patience without end", "nearest"),
    ("nearest.blood", "std.mem.replace(mut s.list, [])", "s.list.clone()", "threads that go on after a cancel", "nearest"),
    ("nearest.blood", "if all || no.is_some() { break }", "if all { break }", "a token not heeded", "nearest"),
    ("nearest.blood", "if Judge.mode() == 0 { MOST_AT_ONCE } else { MOST_JUDGED }", "64", "more questions than the judge takes", "nearest judged"),
    ("nearest.blood", "    for (_, id) in threads { Thread.leave(id, common) }\n", "    let _ = threads\n", "threads never let go", "nearest"),
    ("tc.c", "    if (s == TC_OK) *out = r.n; else", "    if (s != TC_OK)", "the server not handed out", "nearest"),
    ("nearest.blood", "if m.is_empty() { return", "if false { return", "the map not asked for", "nearest"),
    ("nearest.blood", "if theirs is .Some(_) { \"\" } else { url.clone() }", "url.clone()", "a map read here though the app reads it", "nearest"),
    ("api.blood", "if c.map is .Some(_) { fail", "if false { fail", "a map for tc_server_new passed over", "nearest"),
    ("nearest.blood", "if m.len() <= relaymap.MAX_MAP { map", "if true { map", "a map of any size", "nearest"),
    ("text.blood", "{ if !f.value.as_str()?.is_empty() { fail invalid(\"invalid relay map\") }; \"\" }", "\"\"", "a map that is text passed over", "nearest"),
    ("proxy.blood", "        at = e + 1\n", "        at = all.len() + 1\n", "only the first of NO_PROXY heeded", "proxied 'past it'"),
    ("direct.blood", 'if past.is_empty() { past = std.sys.Env.var("NO_PROXY") ?? "" }', "", "NO_PROXY not read", "proxied 'past it'"),
    ("engine.blood", "    if found is .Some(w) {", "    if false { let .Some(w) = found else { fail Lost {} }", "the proxy passed by", "proxied \"a name of the proxy's\""),
    ("engine.blood", "        return (looked_up(p.host, p.port), ask)", "        return (looked_up(p.host, p.port), [])", "the proxy taken for the relay", "proxied plain"),
    ("proxy.blood", 'std.bytes.eq(line[8..12], " 200")', "true", "any answer taken for a yes", "proxied 'no password'"),
    ("proxy.blood", "if end == said.len() { return if said.len() > MOST_SAID { .Some(false) } else { .None } }", "if end == said.len() { return .Some(false) }", "an answer in pieces taken for a no", "proxied 'in pieces'"),
    ("proxy.blood", "if !p.auth.is_empty() {", "if false {", "the password not told", "proxied 'a password'"),
    ("engine.blood", "                    why = NO_WAY\n", "", "a proxy that says no not told", "proxied 'no password'"),
    ("nearest.blood", "if ask.len() > 0 && !through(", "if false && !through(", "measured without asking the proxy", "proxied nearest"),
    ("../tailcat/node.blood", "if now >= n.again_at { put_off(mut n) }; return", "return", "a relay that cannot be reached tried without pause", "proxied 'no password'"),
    ("api.blood", "if s.node[0].rejoin_at() is .Some(_) { s.asked = true }", "", "a call that waits for the next try", "proxied pressed"),
    ("tc.c", "RTMGRP_IPV4_IFADDR | RTMGRP_IPV6_IFADDR | RTMGRP_IPV4_ROUTE | RTMGRP_IPV6_ROUTE}", "0}", "the system not asked to tell", "changed"),
    ("engine.blood", "        for e in events { if e.token.raw == 4 { listened(mut air) } }\n", "", "the word not heard, and no rest either", "changed"),
    ("engine.blood", "if e is .TooOld { fail Lost { why: TOO_OLD } }", "", "a relay of TLS 1.2 not told", "refused"),
    ("engine.blood", "fn Line.broke(l: Line) -> Lost { if l.cover.ready() { Lost {} } else { Lost { why: HUNG_UP } } }", "fn Line.broke(_l: Line) -> Lost { Lost {} }", "a relay that hangs up not told", "refused"),
    ("nearest.blood", "if missed {", "if kept_ms.is_none() {", "one of another map taken for the kept", "nearest"),
    ("nearest.blood", "if kept_ms.is_none() { quiet = k.silent; missed = true }", "if kept_ms.is_none() { missed = true }", "a start without a network ends the silence", "nearest"),
    ("engine.blood", "if disco.is_v6(e) { std.sys.SocketAddr.v6(std.sys.Ipv6Addr.from_octets(e.ip), e.port) } else {", "if false { std.sys.SocketAddr.v6(std.sys.Ipv6Addr.from_octets(e.ip), e.port) } else {", "an IPv6 address taken for an IPv4 one", "six"),
    ("engine.blood", "let six = disco.is_v6(d.to)", "let six = false", "sent by the wrong kind of socket", "six"),
    ("engine.blood", "if a.fd6 is .Some(f) { hear_one(f, mut buf, mut got, true) }", "", "deaf by IPv6", "six"),
    ("engine.blood", "for a in places(n) { out.push(end_at(a.with_port(port))) }", "for a in places(n) { if a is .V4 { .. } { out.push(end_at(a.with_port(port))) } }", "STUN by IPv4 alone", "six"),
    ("../tailcat/node.blood", "if n.own.asked.len() > 1 {", "if false {", "an answer waited for from where nothing goes", "six"),
    ("nearest.blood", "built_in = map.len() == 0 && url == relaymap.DEFAULT_MAP", "built_in = url == relaymap.DEFAULT_MAP", "the copy used though a newer map came", "builtin"),
    ("nearest.blood", "built_in = map.len() == 0 && url == relaymap.DEFAULT_MAP", "built_in = map.len() == 0", "the copy used for another's map", "builtin"),
    ("nearest.blood", "built_in = map.len() == 0 && url == relaymap.DEFAULT_MAP", "built_in = false", "the copy never used", "builtin"),
    ("nearest.blood", "if built_in && relaymap.nearest(all) is .None { map = [] }", "", "any relay taken without a network", "builtin"),
]
h, real, peer, scratch = [pathlib.Path(x).resolve() for x in sys.argv[1:5]]
only = [int(x) for x in sys.argv[5:]] or range(len(COPIES))
# Not in the user's: Blood keeps some 90 MB there for each folder it has built in, for good.
cache = scratch / f"cache-{os.getpid()}"
cache.mkdir(parents=True, exist_ok=True)
os.environ["BLOOD_CACHE_DIR"] = str(cache)


def run(cmd, log):
    try:
        r = subprocess.run([str(x) for x in cmd], capture_output=True, text=True, timeout=300 if "proxied" in cmd else 150)
    except subprocess.TimeoutExpired:
        return False, "never ends"
    log.write_text(r.stdout + r.stderr)
    bad = [l for l in (r.stdout + r.stderr).splitlines() if re.match("DIFFERS|FAILED|[A-Za-z]*Error", l)]
    # Neither good nor a finding: the check itself did not come to its end (124: live.sh's own limit).
    if r.returncode and not bad:
        return False, f"NO FINDING, exit {r.returncode}"
    return r.returncode == 0, bad[0] if bad else ""


good = 0
for i in only:
    # `hangs`: that the check does not come to its end is the finding.
    file, old, new, why, by = COPIES[i] if i < 99 else ("tc.c", "", "", "not broken", "")
    hangs, by = by.endswith(" hangs"), by.removesuffix(" hangs")
    d = scratch / f"b{i}"
    shutil.rmtree(d, ignore_errors=True)
    for p in ("blood/net", "blood/xchacha", "blood/mlkem", "checks/net/tailcat", "checks/net/libtailcat", "checks/net/tailcat-peer"):
        shutil.copytree(TOP / p, d / p, ignore=shutil.ignore_patterns(".blood", "target"))
    if old:
        f = d / "blood/net/libtailcat" / file
        s = f.read_text()
        assert s.count(old) == 1, (i, why, s.count(old))
        s = s.replace(old, new)
        if by == "kept short":
            assert s.count("ROOTS_MS: u64 = 300_000") == 1
            s = s.replace("ROOTS_MS: u64 = 300_000", "ROOTS_MS: u64 = 1_000")
        f.write_text(s)
    c = d / "checks/net/libtailcat"
    ok, note = run([c / "build.sh", h, d / "out"], d / "build.txt")
    assert ok, (i, why, (d / "build.txt").read_text()[-800:])
    so = d / "out/libtailcat.so"
    subprocess.run(["cc", "-shared", "-o", so, "-Wl,--whole-archive", d / "out/libtailcat.a", "-Wl,--no-whole-archive", "-pthread", "-lm"], check=True)
    ios = d / "ios/libtailcat.so"
    if by in ("", "judge", "nearest judged"):
        os.environ["CFLAGS"] = "-DTC_NO_SYSTEM_ROOTS"
        ok, note = run([c / "build.sh", h, d / "ios"], d / "build.txt")
        del os.environ["CFLAGS"]
        assert ok, (i, why)
        subprocess.run(["cc", "-shared", "-o", ios, "-Wl,--whole-archive", d / "ios/libtailcat.a", "-Wl,--no-whole-archive", "-pthread", "-lm"], check=True)
    for b in [by] if by else ["same", "blood-blood", "again", "kept", "refused", "judge", "nearest", "nearest judged", "proxied"]:
        if b == "same":
            ok, note = run([c / "../tailcat-peer/loopback.sh", "python3", c / "same.py", real, so], d / "run.txt")
        else:
            ok, note = run([c / "live.sh", real, so, peer, d / "run", *(["nearest"] if b == "nearest judged" else shlex.split(b)), *([ios] if b in ("judge", "nearest judged") else [])], d / "run.txt")
        if not ok:
            break
    fine = ok != bool(by) and (hangs or "NO FINDING" not in note)
    good += fine
    print(f"{('NOT CAUGHT', 'caught')[fine] if by else ('CAUGHT', 'as it should')[ok]}  {i:2} {why}: {note[:150]}", flush=True)
    # What the check said is kept.
    for x in ("out", "ios", "blood", "checks"):
        shutil.rmtree(d / x, ignore_errors=True)
shutil.rmtree(cache, ignore_errors=True)
print(f"{good} of {len(only)} as they should")
sys.exit(good != len(only))
