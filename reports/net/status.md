# Networking in Blood: where it stands

2026-12-26. Nothing here ships; no cryptographer has read any of it. Plan: `plan.md`. Everything ran on loopback, on upstream's Blood 0.0.23. Speed against the originals: `speed.md`.

| Stage | State | Report |
|---|---|---|
| 1 Bonjour | **done**, works with JmDNS both ways | `bonjour.md` |
| 2 tailcat addresses | **done** | `addresses.md` |
| 4 NaCl box, DERP | **done**, works with the real DERP server; HSalsa20 alone and boxes of no bytes slower than the Go, so not accepted yet | `derp.md` |
| 5 WireGuard | **done**, works with the real wireguard-go both ways; sealing 1280 bytes up to 5% slower, so not accepted yet | `wireguard.md` |
| 6 TCP over IPv6 | **done**, works with gVisor set up as tailcat has it, both ways; no SACK, so up to 5 times slower than gVisor where packets change order | `tcp6.md` |
| 4 to 6 joined | **works with the real tailcat, both ways**; a stall in long transfers was found by the speed test and mended | `tailcat.md` |
| TLS to the relay | parity stage 1, first part: **done on loopback**, with the real tailcat both ways | `tls.md` |
| Joining the relay again | **done**: transfers with the real tailcat live through it | `tailcat.md` |
| Relay choice | **done on loopback**, as the apps choose | `relaymap.md` |
| SACK and CUBIC (from gVisor) | parity stage 2, not started | `plan.md`, `tcp6.md` |
| direct paths, moving between networks | parity stage 3, needs the owner's Mac for two networks | `plan.md` |
| iroh relay, then iroh QUIC | **parked** (owner, 2026-12-26): focus is tailcat relay and direct parity | `plan.md`, `iroh-wire.md` |

## Next (parity, decision 25 — `plan.md` has the full table and the per-stage proof)

1. **Stage 1**: TLS to the relay (upstream `pkg/tls` X.509 under the DERP client), fetch the relay map and choose a region, rejoin on drop/`Gone`/`Restarting`. Loopback against our own TLS relay, then one public-relay run. The public run waits for `tc301a.ipn.dev` and `tc303a.ipn.dev` to be allowed (`plan.md`). **All of it is done on loopback**: `tls.md`, `tailcat.md`, `relaymap.md`. Upstream's `tls` resolves offline once the package mirror under `/opt/blood23/use/23rel/v1/pkgs/git` holds all of v0.0.23: fetch it there from a full clone with `--refetch --no-filter`, and unset `remote.origin.promisor` and `partialclonefilter`.
2. **Stage 2**: SACK and CUBIC ported from gVisor (closes the up-to-5x gap in `tcp6.md`).
3. **Stage 3**: direct paths and moving between networks, from magicsock/disco; a real two-network run needs the owner's Mac + a cloud session (listed in `plan.md`).
4. iroh is **parked** (owner, 2026-12-26).

Also owed: the `std.crypto.x25519` stack-residue reproducer on upstream dev (decision 16). The relay-key crash is qualified (`relay-key-crash.md`), nothing filed. The agent's stand-ins (`blood/helpers/agent_net`, frozen) and the moved fork remain for later.

## Speed

`speed.md`, on a quiet machine. Not accepted yet: HSalsa20 alone, NaCl boxes of 0 bytes, WireGuard's seal of full packets (2 to 8 % slower). The tables in the other reports ran beside other jobs.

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
