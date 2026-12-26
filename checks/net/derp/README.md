# NaCl's box and the DERP client against Go's

Findings: `reports/net/derp.md`. The Blood is `blood/net/nacl` and `blood/net/derp`. The Go side is tailcat's own set of
modules (`go.mod`, `go.sum` from `../tailcat-peer`, less tailcat itself), already in `/opt/net/tailcat`: nothing is downloaded.

    . reports/fork/upstream-0.0.23/use.sh 23rel      # `blood` 0.0.23
    checks/net/derp/test.sh OUT/tests                # the packages' own tests: debug, release with both back ends (20 s)
    checks/net/derp/run.sh OUT/run                   # all below on both back ends, two seeds (3 min, root for the namespace)
    OUT/run/libllvm/vd-derp bench                    # speed
    checks/net/derp/broken.py OUT/broken             # broken copies (10 min)

| Part | |
|---|---|
| `stage.sh` | derp takes nacl by path, which Blood allows only in one workspace: makes one of copies |
| `build-blood.sh`, `build.sh` | library, tool, Go program. A cache folder and `--db` for each back end, the library in a folder named after its hash |
| `vd-derp box SEED N` | HSalsa20, key stream, shared key, seal, open, damage, against golang.org/x/crypto |
| `vd-derp stream SEED N` | what a relay might say, half of it damaged, to Go's `http.ReadResponse` + `derp.Client` and to ours in pieces |
| `vd-derp request` | the HTTP request against the one `derphttp.Client` writes; app names |
| `vd-derp live TOOL` | the real `derpserver` on 127.0.0.1; only under `../tailcat-peer/loopback.sh` |
| `secrets.sh` | valgrind on the built library: branches and addresses made from secrets; then what is left in memory |
