# Networking in Blood: where it stands

2026-12-26. Nothing here ships; no cryptographer has read any of it. Plan: `plan.md`. Everything ran on loopback, on upstream's Blood 0.0.23. Speed against the originals: `speed.md`.

| Stage | State | Report |
|---|---|---|
| 1 Bonjour | **done**, works with JmDNS both ways; a name taken from another program on the same machine: mended; beside Apple's responder on a Mac: each finds the other, but Blood took a name Apple held; mended here, to be run there again | `bonjour.md` |
| 2 tailcat addresses | **done** | `addresses.md` |
| 4 NaCl box, DERP | **done**, works with the real DERP server; HSalsa20 alone and boxes of no bytes slower than the Go, so not accepted yet | `derp.md` |
| 5 WireGuard | **done**, works with the real wireguard-go both ways; sealing 1280 bytes up to 5% slower, so not accepted yet | `wireguard.md` |
| 6 TCP over IPv6 | **done**, works with gVisor set up as tailcat has it, both ways; with SACK and CUBIC as fast as gVisor on relays that drop and long ways, up to 4 times slower where packets change order | `tcp6.md` |
| 4 to 6 joined | **works with the real tailcat, both ways**; a stall in long transfers was found by the speed test and mended | `tailcat.md` |
| TLS to the relay | parity stage 1, first part: **done on loopback**, with the real tailcat both ways | `tls.md` |
| Joining the relay again | **done**: transfers with the real tailcat live through it | `tailcat.md` |
| Relay choice | **done on loopback**, as the apps choose | `relaymap.md` |
| The same from a Blood program, without C (`libtailcat.Net`), for the Blood app | **works on Linux**, also with Go's library; who judges the relay is the app's to say on iOS (stand-in judge only); no Mac yet | `for-the-app.md` |
| The app's link: the local network and tailcat raced, by a session's id (`road`) | **works on Linux**, with the whole Blood app over it, automatic sync included; no Mac yet: `road/mac.md` | `road.md` |
| Which relay a server uses: the app's rules in the library, `tc_server_start_nearest` | **works on Linux**, the same as the Swift's own lines in 22,800 cases; the app's patch is not compiled, no Mac, no public relay yet | `relay-choice.md` |
| **Drop-in library**: libtailcat's C interface over it (first Mac build, decision 27) | **works on Linux** with the Go library both ways, and **on a Mac**, in the app too, at fb6d7c4b | `libtailcat.md` |
| The relay's certificate on iOS (decision 29): judged by Apple through the app | the gate **works on Linux** with a stand-in judge and **on a Mac** with Apple's; the Swift compiles for iOS, nothing has run there | `ios-roots.md` |
| Post-quantum exchange with the relay (X25519MLKEM768); Let's Encrypt's roots as a fallback | **work**, also with Tailscale's public relay; no Mac yet; not the fallback on iOS | `post-quantum.md` |
| SACK and CUBIC (from gVisor) | **work**, both back ends beside gVisor; packets that change order still slower | `tcp6.md` |
| Direct paths, moving between networks | **work on Linux** with the real tailcat, also between two homes behind routers made here; IPv6 only over a stand-in; on one Mac; never between real networks | `direct.md` |
| iroh relay, then iroh QUIC | **parked** (owner, 2026-12-26): focus is tailcat relay and direct parity | `plan.md`, `iroh-wire.md` |

## For the Mac session

- **The trio's hang:** `trio-hang.md`, two faults mended; the Mac: 5 of 5 without one. **A relay that will not talk:** `relay-trouble.md`. **The Swift harness's own type:** `harness-type.md`.

**The Mac has run** the library at 2c7fcf52 (`tailcat-drop-in.md`) and at fb6d7c4b inside the app (`first-build-attempt-3.md`): 494 of 494, direct paths on one Mac, roots 110 ms once and then 0.12. **Not yet on a Mac:** the relay map read by the app (`relay-choice.md`), the finished SACK, a relay's trouble told, 256 clients, the post-quantum exchange, the fallback roots, `--test-roots`, `judge-mac.sh`, iOS.
**Far from the relay** (306 ms): the Mac has paired with b67752bb in 8.5 and 7.9 s, Go 7.5 and 8.6 (`../handoff/mac/relay-blood-vs-go.md`). What it still found, and one fault more, are mended since (`libtailcat.md`, "What was left after that"); to see it on the Mac: its `l4` run, 100 kB, was 3.14 s against Go's 2.52. The "fingerprints" line in the app's log is the app's 1 s rule, not the library: `relay-choice/Link.swift.patch`.
To do again: `build.sh`, `mac.sh`, and the first sync of 1,000 logins by the relay (was 594 ms against Go's 405; expected level). For a relay of one's own on the Mac, without changing a line: `build.sh HEADERS OUT --test-roots`, then `SSL_CERT_FILE=root.pem`, and link `OUT/allow-test-roots.o` beside the library.
That library does not link without the object, so an app cannot get it by mistake; `tc_build_info` says `"test_roots":true`.

What the first Mac build needs from here: one static library in the place of Go's. No Swift changes. Wants `blood` 0.0.23 on PATH (upstream's or the fork), Xcode's tools, Python 3, the network once for upstream's `cbor` (by hash). V is this repository, A the worktree of vulti with `scripts/build-tailcat.sh apple` and `host` run for the baseline.

```sh
H=$A/bindings/ios/CTailcat.xcframework/macos-arm64_x86_64
$V/checks/net/libtailcat/build.sh $H/Headers /tmp/tc-blood                                    # "build: 26 functions, ... bytes"
$V/checks/net/libtailcat/mac.sh $H/Headers $A/target/tailcat/lib/libtailcat.dylib /tmp/tc-mac  # wants "494 of 494", then "all as expected"
$V/checks/net/libtailcat/size.sh $H/Headers $H/libtailcat_macos.a /tmp/tc-blood/libtailcat.a /tmp/tc-size   # the size table, arm64
cp $H/libtailcat_macos.a /tmp/libtailcat_macos.go.a && cp /tmp/tc-blood/libtailcat.a $H/libtailcat_macos.a  # then build the app, ARCHS=arm64
```

- `size.sh` with Go's archive wants `LDLIBS="-framework CoreFoundation -framework Security -framework IOKit -lresolv"` or what the app's `project.yml` gives it; ours should need none of them.
- `mac.sh` sends 100 kB twice for each of four pairs through one public relay, with keys of its own: once or twice, not in a loop.
- `judge-mac.sh`, after `mac.sh`: Apple's judge beside the roots Blood reads. That, the iOS build and what upstream's roots say in a simulator: `ios-roots.md`, "For the Mac agent".

**Not checked, as there is no Mac here.** All of it goes through upstream's `std`, no line of ours asks for Linux but one, which reads `SSL_CERT_FILE` there as Go does. The Blood part compiles for `macos-arm64` here, up to `ld -r`, which only Apple's linker does. To look at first if it fails:

| | On macOS it is | Shows as |
|---|---|---|
| sockets, waking the thread | `kqueue`, by `std.sys.Poll` | dials that hang or a close that takes a second |
| waiting | `os_sync_wait_on_address` (14.4 and later) | a call that never returns, or fails at start on 14.0 to 14.3 |
| the relay's certificate | the keychain's trust settings, by `std.sys.TlsRoots`; no framework to link. Read at every connection to the relay: **time it** | every dial ends in TC_TIMEOUT |
| random, clock | `std.sys.Random`, `std.sys.Clock` | |
| direct paths | `getifaddrs` and an unconnected UDP socket, by `std.sys.Net`. macOS 15 asks the user before an app may talk to the local network | `endpoint` stays empty in `live.py`; set `TS_DEBUG_NEVER_DIRECT_UDP=1` to rule them out |
| a sleeping Mac | the clock may stand still; the relay is then joined again late | no sync for a while after waking |
| stacks | the thread asks for 8 MiB itself; the calls run on the app's threads, 512 KiB there. On Linux all of `live.py` passes from threads of 256 KiB | a crash inside a call |
| two Blood libraries in one app | runtime names under `tcbrt_` here, `vulti_blood_` there | duplicate symbols |

**Go against Blood, every feature the app uses: `parity-2.md`** (44 rows: 30 matched, 9 differ, 5 missing). What is left: Windows, Intel Macs and Android other than arm64; Windows' proxy settings; direct by IPv6 on a real network. TLS 1.3 alone is accepted, and with it that the app reads the relay map.

## Next (parity, decision 25 — `plan.md` has the full table and the per-stage proof)

1. **Stage 1**: TLS to the relay (upstream `pkg/tls` X.509 under the DERP client), fetch the relay map and choose a region, rejoin on drop/`Gone`/`Restarting`. Loopback against our own TLS relay, then one public-relay run. **All of it is done**, once also through a public relay: `tls.md`, `tailcat.md`, `relaymap.md`. Upstream's `tls` resolves offline once the package mirror under `/opt/blood23/use/23rel/v1/pkgs/git` holds all of v0.0.23: fetch it there from a full clone with `--refetch --no-filter`, and unset `remote.origin.promisor` and `partialclonefilter`.
2. **Stage 2**: SACK and CUBIC: **done here** (`tcp6.md`); packets that change order stay slower than gVisor; large windows leave spread out, 250 kB over a far relay in half of Go's time.
3. **Stage 3**: direct paths and moving between networks: **done here** (`direct.md`); a real two-network run needs the owner's Mac + a cloud session (listed in `plan.md`).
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
