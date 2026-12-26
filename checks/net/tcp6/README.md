# blood/net/tcp6 beside gVisor's TCP

gVisor is set up as tailscale's `wgengine/netstack` and tailcat do (CUBIC, RACK off, SACK on, 8 MiB receive maximum, TIME-WAIT 5 s, a forwarder
that accepts), over its `link/channel`. `go.mod` needs gVisor alone; `go.sum` is tailcat's. No sockets: the Blood stack is a program at the end of
two pipes (`tool.blood`, `serve`), and its packet code is linked through cgo. Findings: `reports/net/tcp6.md`.

    . reports/fork/upstream-0.0.23/use.sh 23rel
    checks/net/tcp6/run.sh SCRATCH /opt/net/tailcat [packets fuzz edges sweep net many real bench]
    checks/net/tcp6/broken.py SCRATCH [FIRST LAST]

| | |
|---|---|
| `packets` | random segments built and read by both, byte for byte; damaged ones too |
| `fuzz` | hostile segments into every state (`fuzz.blood`) |
| `cubic/vectors.sh` | gVisor's own `cubic.go` with windows made at random; rows for `cubic_tests.blood` |
| `edges` | refusals, breaking off, a peer that vanishes, five idle hours with gVisor's keepalive, small writes |
| `sweep` | Blood with Blood, 500 seeds each for three buffer sizes and two networks, all virtual (`sim.blood`) |
| `net` | 56 transfers a pair over bad networks, SHA-256 compared: `b` is Blood, `g` gVisor, the first letter dials. `net SEED bg:loss5` runs some |
| `many` | 2000 short connections, 50 at once, 1 % lost |
| `real` | 16 MiB each way against gVisor's own clock |
| `bench` | goodput, both ends in one process |

All but `real` and `bench` run on a clock of the harness's own, gVisor too (GOMAXPROCS 1, and its goroutines are let run dry at each step). The faults
come from the seed; gVisor's own choices do not, so its counts can move a little. `TCP6_TRACE=1` prints every packet.
