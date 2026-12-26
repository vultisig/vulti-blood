import sys
net, want = sys.argv[1], sys.argv[2:]
def sub(f, *pairs):
    s = open(f"{net}/{f}").read()
    for a, b in pairs:
        assert s.count(a) == 1, (f, a, s.count(a)); s = s.replace(a, b)
    open(f"{net}/{f}", "w").write(s)
P = {
# the relay on this Mac: its root by SSL_CERT_FILE, as attempt 3 did
"ssl": lambda: sub("libtailcat/engine.blood", ("if std.os.target() is .Linux { file =", "if std.os.target() is .Linux || std.os.target() is .MacOs { file =")),
# p1: a SYN sent twice does not shrink the first window (gVisor: a new sender always begins with 10)
"p1": lambda: (sub("tcp6/conn.blood", ("    if c.tries == 0 {\n        loss(mut c, now)\n        c.cubic.losses = 0\n    }\n",
        "    let syn = c.phase is .Dialling | .Answering\n    if c.tries == 0 && !syn {\n        loss(mut c, now)\n        c.cubic.losses = 0\n    }\n"),
        ("    c.cwnd = c.mss\n    c.grown = 0\n    c.dups = 0\n    c.recovering = false\n", "    if !syn { c.cwnd = c.mss }\n    c.grown = 0\n    c.dups = 0\n    c.recovering = false\n")),
    sub("tcp6/input.blood", ("c.cwnd = if c.tries > 0 { c.mss } else { FIRST_WINDOW * c.mss }", "c.cwnd = FIRST_WINDOW * c.mss"))),
# p2: packets go to the relay right after our client info, not after the relay's server info (derp.go: newClient returns then)
"p2": lambda: sub("derp/client.blood", ("    if !(c.phase is .Up) { fail .NotReady }\n", "    if !(c.phase is .Up | .Info) { fail .NotReady }\n"),
        ("SERVER_KEY => greeting(mut c, body, mut tx)?,", "SERVER_KEY => {\n            greeting(mut c, body, mut tx)?\n            events.push(.Ready { bytes_per_second: 0, burst: 0 })\n        },")),
# p3: WireGuard's first message goes with the first hello
"p3": lambda: (sub("wireguard/tunnel.blood", ("/// When `poll` wants to be called, on", "/// Starts a handshake if there is no session, before there is anything to send.\npub fn Tunnel.begin(mut t: Tunnel, now: u64, wall: std.time.Timestamp, mut out: Vec<Vec<u8>>) needs { std.sys.Random } {\n    if usable(t, now) is .None && !(t.state is .Asked) { initiate(mut t, false, now, wall, mut out) }\n}\n\n/// When `poll` wants to be called, on")),
    sub("tailcat/node.blood", ("        hello(mut n, mut tx)\n        n.hello_at = now + HELLO_EVERY\n", "        hello(mut n, mut tx)\n        n.hello_at = now + HELLO_EVERY\n        let first: Vec<Vec<u8>> = []\n        n.peers[0].tunnel.begin(now, wall, mut first)\n        let to = n.peers[0].key\n        for d in first { put(mut n, to, d, mut tx) }\n"))),
}
for w in want: P[w]()
