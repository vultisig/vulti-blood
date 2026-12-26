# The WireGuard port against wireguard-go

What is compared and what came out: `reports/net/wireguard.md`.

    . ../../../reports/fork/upstream-0.0.23/use.sh 23rel
    ./run.sh SCRATCH /opt/net/tailcat          # all of it, both back ends, two seeds
    python3 broken.py SCRATCH                  # the broken copies, after run.sh
    SCRATCH/wgpeer-libllvm bench; GOMAXPROCS=1 SCRATCH/go/vn.test -bench -test.run Speed

| | |
|---|---|
| `peer/` | the Blood tunnel as a program that takes requests on a pipe; its `bench` |
| `harness/` | the Go side, a test program: the messages byte by byte, then the whole device on `testing/synctest`'s clock, in memory |
| `harness/hooks/` | put into a copy of wireguard-go's `device` package, to call what it does not export; its own files are not changed |
| `ct/` | a session in C and Blood: branches on secrets (valgrind), secrets left in memory |
| `stage.sh` | lays the packages out in one workspace, which Blood asks for when one depends on another |

No socket is opened. The keys are made up on each run.
