# Networking in Blood: where it stands

2026-12-26. Nothing here ships; no cryptographer has read any of it. Plan: `plan.md`. Everything ran on loopback, on upstream's Blood 0.0.23.

| Stage | State | Report |
|---|---|---|
| 1 Bonjour | **done**, works with JmDNS both ways | `bonjour.md` |
| 2 tailcat addresses | **done** | `addresses.md` |
| 4 NaCl box, DERP | **done**, works with the real DERP server; HSalsa20 alone and boxes of no bytes slower than the Go, so not accepted yet | `derp.md` |
| 5 WireGuard | **done**, works with the real wireguard-go both ways; sealing 1280 bytes up to 5% slower, so not accepted yet | `wireguard.md` |
| 6 TCP over IPv6 | **done**, works with gVisor set up as tailcat has it, both ways; no SACK, so up to 5 times slower than gVisor where packets change order | `tcp6.md` |
| 4 to 6 joined | **works with the real tailcat, both ways** | `tailcat.md` |
| 3 iroh relay, 8 iroh QUIC, 9 and 10 direct paths | not started; iroh is last (decision 22) | `iroh-wire.md` |

## Next

1. Limits of time in the joined program for a silent relay (`tailcat.md`, "Not covered").
2. The residue scan and the reading of the machine code for the new cryptographic code, where those reports say it was not done.
3. TLS to the relay (upstream's `pkg/tls`), choosing a relay, joining again: without these no real relay can be used.
4. The agent (`blood/helpers/agent_net`, frozen): mDNS and tailcat in place of its stand-ins.
5. The same on the moved fork: `vultisig/blood`, branch `vulti/all-0.0.23`, `0236ff9a`, source only. Not built here yet.

## Speed

`speed.md` when the machine is quiet; until then each report has its own, with other jobs running.

## The machine (a new session has none of this)

| | |
|---|---|
| `/opt/blood23/official/v0.0.23` | upstream's compiler; URL and sha256 in `plan.md` section 8 |
| `/opt/net/tailcat/{src,gopath,gocache,bin}` | tailcat's clone at `b9491c13`, its modules, the test peer. How: `checks/net/tailcat-peer/README.md` |
| `/opt/net/dl/jmdns-3.6.5.jar` | for `checks/net/bonjour/live.sh` |
| `/opt/net/prefix` | ngtcp2 1.25.0 and OpenSSL 4.1.0, for upstream's `pkg/quic` alone |
| `/home/user/vultisig/vulti` at `3f6bfc16` | read only |

## Traps

- Two back ends need two `BLOOD_CACHE_DIR`s, or clang is handed the other's objects. `BLOOD_RELEASE_CC` picks the back end.
- `go build` does not see that a static library changed: give each a folder named after its hash.
- Packages that depend on one another must share a workspace. There is none in this checkout; each check stages a copy (`stage.sh`).
