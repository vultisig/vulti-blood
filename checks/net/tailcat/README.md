# Checks of blood/net/tailcat

Report: `reports/net/tailcat.md`. On PATH: `blood` 0.0.23 (`. reports/fork/upstream-0.0.23/use.sh 23rel`). `BLOOD_PKG_CACHE` names a cache that has upstream's `cbor`.

    checks/net/tailcat/stage.sh W          # the packages under one workspace, which Blood wants; W is a scratch folder
    cd W && blood test --release blood/net/tailcat
    cd W && BLOOD_RELEASE_CC=libllvm blood build tailcat.tool.main --release -o TOOL     # and clang, with a BLOOD_CACHE_DIR of its own
    checks/net/tailcat/live.sh TOOL PEER SCRATCH           # needs root; about 1.5 minutes. HOLD=260 in front: 6 minutes, renews the keys twice
    REPEAT=40 checks/net/tailcat/live.sh ...               # 40 transfers of 64 MiB each way of dialling, not 3
    checks/net/tailcat/speed.sh TOOL PEER SCRATCH 67108864 1   # on a quiet machine: `reports/net/speed.md`
    checks/net/tailcat/tls.sh TOOL PEER SCRATCH            # the same over TLS, about 1 minute; speed-tls.sh for its speed
    checks/net/tailcat/rejoin.sh TOOL PEER SCRATCH         # the relay's connections cut every 700 ms; about 20 s
    checks/net/tailcat/public.sh TOOL PEER SCRATCH         # through two PUBLIC relays: rarely, and only as it is
    checks/net/tailcat/choose.sh TOOL PEER SCRATCH         # the nearest of four relays; about 5 s
    checks/net/secure/broken.py SCRATCH; checks/net/relaymap/broken.py SCRATCH
    checks/net/tailcat/broken.py SCRATCH                   # about 5 minutes

PEER is `checks/net/tailcat-peer` built; its README says how.
