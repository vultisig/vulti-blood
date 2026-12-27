#!/usr/bin/env python3
"""Deliberately broken copies of blood/net/tcp6: each must be caught by the package's own tests (rules by hand, two
stacks over a bad network, hostile input).
  broken.py SCRATCH [first last]
Needs `blood` on PATH. Ends 0 when every copy is caught."""
import concurrent.futures as cf, os, pathlib, shutil, signal, subprocess, sys

HERE = pathlib.Path(__file__).resolve().parent
SRC = HERE / "../../../blood/net/tcp6"
W, C, I, S, R, K, U = "wire.blood", "conn.blood", "input.blood", "stack.blood", "ring.blood", "sack.blood", "cubic.blood"
COPIES = [
    (W, "+ swap(6)", "+ swap(17)", "another protocol in the pseudo-header"),
    (W, "if i < n { s = s + d[i].to_u64() }", "", "an odd last byte not summed"),
    (W, "if finish(pseudo(packet[8..40], len) + sum(t)) != 0 { return .None }", "", "no checksum looked at"),
    (W, "if !std.bytes.eq(packet[24..40], me) { return .None }", "", "packets for others taken"),
    (W, "if n < 2 || n > o.len() - i { return }", "if n < 2 { return }", "an option read past the header"),
    (W, "std.num.min(o[i + 2], 14u8)", "o[i + 2]", "a scale over 14"),
    (W, "a.wrapping_sub(b) >= 0x8000_0000", "a < b", "numbers compared without the wrap"),
    (R, "while to < n { to = to * 2 }", "", "a ring that does not grow enough"),
    (R, "b.push_bytes(r.buf[..r.head])", "b.push_bytes(r.buf[r.head..])", "a ring that loses its second piece"),
    (C, "let fin = last && c.fin_wanted && (n == 0 || at + n < c.window)", "let fin = last && c.fin_wanted && n == 0", "no FIN with data"),
    (C, "    if c.pieces.len() == 0 {\n        let to", "    if true {\n        let to", "duplicate ACKs with another window"),
    (C, "if gain(c, to) >= std.num.min(l.receive / 2, MSS) { c.edge = to }", "c.edge = to", "silly windows told"),
    (C, "    if more >= l.receive / 4 ||", "    if false && more >= l.receive / 4 ||", "no window update after a read"),
    (C, "if c.told >= 10 { return }", "", "no limit on ACKs to what proves nothing"),
    (C, "    if before(end, c.max) { end } else { c.max }", "    let _ = end\n    c.max", "ACKs from after a probe: a shut window that never opens"),
    (C, "options.push_u16_be(MSS.to_u16())", "options.push_u16_be(1460)", "an MSS too long for the tunnel"),
    (C, "c.tries = c.tries + 1\n    c.rto = std.num.min(c.rto * 2, MAX_RTO)", "c.tries = c.tries + 1", "no backoff"),
    (C, "    c.nxt = c.una\n    c.resend_at = NEVER\n    c.work = true\n}", "    c.resend_at = NEVER\n    c.work = true\n}", "a timeout that sends nothing again"),
    (C, "    c.cwnd = c.mss\n    c.grown = 0", "    c.grown = 0", "the window kept after a timeout"),
    (C, "if now.saturating_sub(c.since) >= patience(c, l) {", "if false {", "never given up"),
    (C, "if now.saturating_sub(std.num.max(c.heard, c.probed)) >= l.give_up {", "if now.saturating_sub(c.probed) >= l.give_up {", "a shut window given up though the peer answers"),
    (C, "std.num.max(c.window, 1))\n    let sent = send(mut c, l, now, 0, n, mut to)\n    if c.window > 0", "c.mss)\n    let sent = send(mut c, l, now, 0, n, mut to)\n    if c.window > 0", "a probe of a whole segment"),
    (C, "c.srtt = (7 * c.srtt + r) / 8", "c.srtt = r / 8", "a round trip smoothed wrongly"),
    (C, "std.num.max(GRAIN, 4 * rttvar / 1000)", "GRAIN", "the timeout without the variance"),
    (C, "let may = std.num.min(c.window, c.cwnd + extra + held(c, c.una, c.nxt))", "let may = c.cwnd + extra + held(c, c.una, c.nxt)", "the peer's window not kept to"),
    (C, "let may = std.num.min(c.window, c.cwnd + extra + held(c, c.una, c.nxt))", "let may = c.window", "no congestion window"),
    (C, "            c.cwnd = FIRST_WINDOW * c.mss\n            if", "            if", "the old window after a silence"),
    (C, "    if n < c.mss && n < data && n * 2 < c.window_max && !before(plus(c.una, at), c.max) { return .None }\n", "", "small pieces because the window ends"),
    (C, "let extra = if c.recovering || c.nxt != c.max || c.sacks { 0 } else", "let extra = if true { 0 } else", "no limited transmit"),
    (C, " && !before(plus(c.una, at), c.max) { return .None }", " { return .None }", "a small piece not sent again in time"),
    (C, "if c.recovering || c.nxt != c.max || c.sacks { 0 }", "if c.recovering || c.sacks { 0 }", "limited transmit of what a timeout sends again"),
    (C, "    c.rto = std.num.min(c.rto, std.num.max(estimate(c.srtt, c.rttvar), estimate(least, least / 2)))", "    let _ = least", "the timeout stays doubled until measured"),
    (I, "if s.flags & RST == 0 { to.push(refusal(l, s)) }\n        return", "return", "a wrong answer to a dial not refused"),
    (I, "if acks { die(mut c, .Refused) }", "die(mut c, .Refused)", "a dial ended by a blind reset"),
    (C, "    c.spoke_at = now\n    let at = place(c)", "    let at = place(c)", "one who only acknowledges taken for silent"),
    (C, " && !(c.phase is .Dialling | .Answering) {", " {", "a SYN sent again taken for a loss"),
    (I, "    c.cwnd = FIRST_WINDOW * c.mss\n    // What", "    c.cwnd = if c.tries > 0 { c.mss } else { FIRST_WINDOW * c.mss }\n    // What", "one segment to begin with after a SYN was sent again"),
    (I, "c.mss = std.num.clamp((s.mss ?? NO_MSS.to_u16()).to_u64(), LEAST_MSS, MSS)", "c.mss = MSS", "the peer's MSS not kept to"),
    (I, "LEAST_MSS, MSS)", "1, MSS)", "an MSS of 1 believed"),
    (I, "c.own_shift = if c.scales { l.scale } else { 0 }", "c.own_shift = l.scale", "windows scaled for a peer that does not"),
    (I, "c.window = if s.flags & SYN != 0 { s.window.to_u64() }", "c.window = if false { 0 }", "the window of a SYN scaled"),
    (I, "if c.phase is .TimeWait { return }\n        if s.seq", "if s.seq", "TIME-WAIT ended by a reset"),
    (I, "        if s.seq == c.rnxt {\n            // Both", "        if !before(s.seq, c.rnxt) && past(s.seq, c.rnxt) < 65536 {\n            // Both", "a reset anywhere in the window"),
    (I, "    // RFC 5961 section 4.\n    if s.flags & SYN != 0 {", "    if false {", "a SYN in a connection not asked about"),
    (I, "if c.phase is .TimeWait { c.end_at = now + l.time_wait }", "", "TIME-WAIT not begun anew"),
    (I, "if before(c.max, s.ack) ||", "if", "an ACK for what was never sent"),
    (I, "|| (before(s.ack, c.una) && past(c.una, s.ack) > c.window_max)", "", "an ACK from long ago"),
    (I, "if s.ack != c.max || c.max == c.una {", "if s.ack != c.max {", "an answer believed before our SYN went out"),
    (I, "past(seq, c.rnxt) <= past(c.edge, c.rnxt) }", "past(seq, c.rnxt) < past(c.edge, c.rnxt) }", "the RFC's own test of the window: both sides stuck"),
    (I, "past(seq, c.rnxt) <= past(c.edge, c.rnxt) }", "past(seq, c.rnxt) <= past(c.edge, c.rnxt) && (len == 0 || c.edge != c.rnxt) }", "the ACK in a segment to a shut window lost"),
    (I, "c.phase is .Synced && c.edge == c.rnxt && len == 0", "false && len == 0", "no allowance for ACKs from beyond a shut window"),
    (I, "c.edge == c.rnxt && len == 0 && !fin", "len == 0 && !fin", "that allowance for a window that is open too"),
    (I, " && past(s.seq, c.rnxt) <= l.receive\n", "\n", "that allowance for any distance"),
    (I, "&& s.flags & FIN == 0 && same && c.window > 0", "&& c.window > 0", "a window update taken for a duplicate ACK"),
    (I, "if c.dups != 3 ||", "if c.dups != 30 ||", "no fast retransmit"),
    (I, "if c.dups != 3 || !before(c.recover, c.una) { return }", "if c.dups != 3 { return }", "fast retransmit of what a timeout sent again"),
    (I, "            c.again = true\n            c.cwnd = std.num.max(", "            c.cwnd = std.num.max(", "no answer to a partial ACK"),
    (I, "else { std.num.min(c.ssthresh, std.num.max(past(c.max, c.una), c.mss) + c.mss) }", "else { c.cwnd }", "the inflated window kept after recovery"),
    (I, "let most = if before(c.recover, ack) { n } else { c.mss }", "let most = c.mss", "one segment an ACK, however much it acknowledges"),
    (U, "        if !used { return }\n", "", "an unused window grows"),
    (C, "    c.flown = at\n", "    c.flown = std.num.max(at, c.mss) - c.mss * 9\n", "a used window taken for an unused one"),
    (I, "c.flown * 2 >= c.cwnd", "past(c.nxt, c.una) * 2 >= c.cwnd", "ACKs that come together count less"),
    # Selective ACKs.
    (W, "if syn && o[i] == 4 && n == 2 { s.sack = true }", "if o[i] == 4 && n == 2 { s.sack = false }", "the peer's offer not seen"),
    (W, "            if n % 8 != 2 { return }\n", "", "ranges cut off taken for whole"),
    (C, "if c.sacks { options.push_bytes([1, 1, 4, 2]) }", "", "not offered"),
    (C, "if c.sacks { options.push_bytes([1, 1, 4, 2]) }", "options.push_bytes([1, 1, 4, 2])", "answered to a peer that did not offer"),
    (C, "to.push(build(h, blocks(c), [], []))", "to.push(build(h, [], [], []))", "nothing told"),
    (I, "    c.sacks = s.sack\n", "", "used with a peer that has none"),
    (I, "    trimmed(mut c)\n", "", "ranges kept that are acknowledged"),
    (C, "    // and new blocks jump over what it kept.\n    c.sacked = []\n", "", "ranges believed after a timeout"),
    (C, "            let (a, b) = gap(c, here)\n", "            let (a, b) = (here, c.max)\n", "after a timeout what the peer has goes again"),
    (C, "gap(c, c.una)\n            let n = std.num.min(std.num.min(std.num.min(c.mss, c.out.len), past(end, c.una))", "gap(c, c.una)\n            let _ = end\n            let n = std.num.min(std.num.min(c.mss, c.out.len)", "the first sent again beyond its hole"),
    (K, "if p.when < newer && p.when > best.when", "if p.when < newer && (best.when == 0 || p.when < best.when)", "the oldest range told first"),
    (K, "let n = std.num.min(c.pieces.len(), BLOCKS)", "let n = std.num.min(c.pieces.len(), 1)", "one range told"),
    (K, "past(p.from, c.una) == 0 || past(p.from, c.una) >= past(p.to, c.una) || past(p.to, c.una) > past(c.max, c.una)", "!before(c.una, p.from) || !before(p.from, p.to) || before(c.max, p.to)", "ranges that go round (a trap)"),
    (K, " || past(p.to, c.una) > past(c.max, c.una) {", " {", "ranges never sent"),
    (K, "        if held(c, p.from, p.to) == past(p.to, p.from) { continue }\n", "", "old news taken for new"),
    (K, "        if !before(c.una, p.from) {\n            c.sacked = []\n            return\n        }\n", "", "a peer that took it back believed"),
    (K, "if n - i >= 3 || bytes > 2 * c.mss { return", "if n - i >= 3 { return", "lost only after three ranges"),
    (K, "if n - i >= 3 || bytes > 2 * c.mss { return", "if n - i >= 1 { return", "lost after one"),
    (K, " + missing(c, c.una, c.high)\n", "\n", "what is sent again not counted as under way"),
    (K, "missing(c, if before(lost, c.una) { c.una } else { lost }, c.nxt)", "missing(c, c.una, c.nxt)", "what is lost counted as under way"),
    (K, "c.sacked.len() == 0 || before(c.una, c.recover) { return }", "c.sacked.len() == 0 || !before(c.recover, c.una) { return }", "the first segment lost waits for the timeout"),
    (K, "    c.resend_at = NEVER\n", "", "the clock not begun again"),
    (K, "    c.cwnd = c.ssthresh\n    c.recover = c.max", "    c.recover = c.max", "the window kept after a loss"),
    (K, "if !lost && at < total && at < c.window {", "if false {", "nothing new while mending"),
    (K, "if !lost && at < total && at < c.window {", "if at < total && at < c.window {", "new segments before lost ones"),
    (K, "let known = c.sacked.len() > 0 && before(from, c.sacked[c.sacked.len() - 1].from)", "let known = lost", "what may be late never sent"),
    (K, "if !before(c.rescue, c.una) { break }", "break", "no last segment sent again"),
    (K, "            c.rescue = c.recover\n", "", "the last segment sent again and again"),
    (K, "if known { c.high = plus(from, sent) }", "", "the same hole again and again"),
    (K, "if at >= c.window { return 0 }", "", "sent again beyond the window"),
    (C, "    let options = blocks(c)\n", "    let options: Vec<u8> = []\n", "ranges in bare ACKs only"),
    (C, "let n = std.num.min(most, c.mss - options.len())", "let n = most", "a segment too long for its options"),
    (K, "if news && c.recovering && held(c, c.mark, c.max) > 2 * c.mss {", "if false {", "a repair that is lost waits for the timeout"),
    (K, "    c.mark = c.max\n", "", "a repair taken for lost by what went before it"),
    # CUBIC and HyStart.
    (U, "priv const BETA: f64 = 0.7", "priv const BETA: f64 = 0.8", "another beta in the curve"),
    (U, "c.cwnd * 7 / 10", "c.cwnd / 2", "Reno's half"),
    (U, "        c.cubic.top = w * (1.0 + BETA) / 2.0\n", "", "no fast convergence"),
    (U, "    c.cubic.last_top = w\n", "", "the window before the last loss not kept"),
    (U, "std.f64.cbrt(std.num.max(c.cubic.top - w, 0.0) / C)", "0.0", "a curve without its flat part"),
    (U, "if c.cubic.reno >= c.cubic.last_top { 1.0 } else { 3.0 * (1.0 - BETA) / (1.0 + BETA) }", "1.0", "Reno's estimate too fast"),
    (U, "        c.grown = c.grown + n\n        return\n", "        return\n", "what is acknowledged on the flat part not counted"),
    (U, "        c.grown = 0\n        c.cwnd = c.cwnd + c.mss\n", "", "a burst after the flat part"),
    (U, "(since * 1000 + c.srtt).to_f64()", "(since * 1000).to_f64()", "the curve now, not a round trip ahead"),
    (U, "if now.saturating_sub(c.start.began) * 2 > last { c.ssthresh = c.cwnd }", "", "no end of the doubling by a train of ACKs"),
    (U, "c.start.samples >= SAMPLES && (", "false && (", "no end of the doubling by longer round trips"),
    (U, "if c.cubic.losses == 0 {", "if false {", "no top for the first curve"),
    (I, "        d = d[old..]\n        seq = plus(seq, old)", "        d = d[old..]", "old data in front taken for new"),
    (I, "if d.len() > left { d = d[..left] }", "", "data beyond the window kept"),
    (I, "let ends = fin && d.len() < left", "let ends = fin", "a FIN beyond the window"),
    (I, "if at >= end { d = d[..0] } else if", "if false { } else if", "data after a FIN"),
    (I, "if at > 0 || held || (d.len() == 0 && !c.peer_fin) {", "if held || (d.len() == 0 && !c.peer_fin) {", "no duplicate ACK for the first piece out of order"),
    (I, "c.unacked * 10 >= 19 * c.longest && c.unacked > 0", "c.unacked >= 20 * c.longest && c.unacked > 0", "an ACK for every twentieth segment"),
    (I, "c.ack_at = now + ACK_DELAY", "c.ack_at = NEVER", "an ACK that never comes alone"),
    (K, "    if out.len() > most { return false }\n", "", "pieces without end"),
    (K, "            if before(p.from, new.from) { new.from = p.from }\n", "", "pieces joined wrongly"),
    (I, "c.first = c.fin_acked || past(c.max, c.una) > c.out.len", "c.first = true", "TIME-WAIT on the side that closed last"),
    (I, "{ .Closed } else { .Reset }", "{ .Reset } else { .Reset }", "a reset after both FINs told as one"),
    (I, "if c.owner is .Nobody && c.end_at == NEVER { c.end_at = now + ORPHAN_MS }", "", "a released connection waits for ever"),
    (S, "s.listeners[at].waiting.len() >= s.backlog ||", "", "no bound on the backlog"),
    (S, "|| !spare(mut s) { return }", "{ return }", "no bound on connections"),
    (S, "&& s.nos[i] == id.no", "", "an old handle reaches a new connection"),
    (S, "&& before(s.conns[i].rnxt, g.seq)", "", "TIME-WAIT ended by an old SYN"),
    (S, "now.wrapping_mul(250).wrapping_add(secret_hash(s, 1, peer, peer_port, port)).to_u32()", "now.wrapping_mul(250).to_u32()", "first numbers without the keyed hash"),
    (S, "h.ack = plus(g.seq, g.to - g.from + one + fin)", "h.ack = plus(g.seq, one)", "a reset that does not fit its segment"),
    (S, "if s.conns[i].inn.len > 0 || s.conns[i].phase is .Dialling { s.abort(id) }", "", "released with something unread, and no reset"),
    # Small messages in slow start.
    (I, "c.cwnd < FREE_WINDOW * c.mss || ", "", "small messages hold the window for what comes after them"),
    (I, "c.cwnd < FREE_WINDOW * c.mss || ", "true || ", "an unused window grows without end"),
    (C, "if c.srtt > FAR {", "if false {", "a whole window at once to a peer far away"),
    (C, "if c.srtt > FAR {", "if true {", "a peer near by waits too"),
    (C, "                c.more_at = now + 1\n", "", "what waits for the next ms goes with the timeout"),
    (C, "            if c.burst_at != now {\n", "            if c.burst_at + 5 < now {\n", "more waits longer than a ms"),
]


def run(i):
    name, old, new, why = COPIES[i]
    d = SCRATCH / f"b{i}"
    shutil.rmtree(d, ignore_errors=True)
    shutil.copytree(SRC, d / "tcp6", ignore=shutil.ignore_patterns(".blood"))
    f = d / "tcp6" / name
    s = f.read_text()
    assert s.count(old) == 1, f"copy {i} ({why}): the text to break is there {s.count(old)} times"
    f.write_text(s.replace(old, new))
    env = dict(os.environ, BLOOD_JOBS="1", BLOOD_CACHE_DIR=str(d / "cache"))
    p = subprocess.Popen(["blood", "--db", str(d / "db"), "test", "."], cwd=d / "tcp6", env=env, stdout=subprocess.PIPE, stderr=subprocess.STDOUT, text=True,
                         start_new_session=True)
    try:
        out = p.communicate(timeout=60)[0]
    except subprocess.TimeoutExpired:
        os.killpg(p.pid, signal.SIGKILL)
        p.communicate()
        return i, why, True, "never ends (60 s; the right one takes 5)"
    built = "refused=0" in out and "executed=0" not in out
    caught = built and p.returncode != 0 and "failed=0" not in out
    failed = sorted({l.split(" (depth")[0].strip() for l, n in zip(out.splitlines(), out.splitlines()[1:]) if "(depth" in l and n.strip().startswith("fail")})
    note = "; ".join(x.split("tests.")[-1] for x in failed)[:230] if built else "does not build: " + out[-400:]
    shutil.rmtree(d)
    return i, why, caught, note or out[-200:].strip()


SCRATCH = pathlib.Path(sys.argv[1]).resolve()
SCRATCH.mkdir(parents=True, exist_ok=True)
which = range(len(COPIES)) if len(sys.argv) < 4 else range(int(sys.argv[2]), int(sys.argv[3]))
ok = 0
with cf.ThreadPoolExecutor(2) as pool:
    for i, why, caught, note in pool.map(run, which):
        ok += caught
        print(f"{'caught' if caught else 'NOT CAUGHT'}  {i:2} {why}: {note}", flush=True)
print(f"{ok} of {len(which)} caught")
sys.exit(ok != len(which))
