# A received tailcat address is checked before it is dialed

2026-12-26, Linux x86-64 cloud container. Branch `vulti-wip/harden-tailcat-address`, two commits on `e38a5ca` (`harden-iroh-split`), pushed to `vultisig/vulti-blood` only.
The fault: `reports/net/relay-key-crash.md`. **RAN** = run here, **READ** = by reading. **All Swift is NOT compiled or run.**

| Commit | What |
|---|---|
| `1676a95` | Kotlin (Android, desktop, agent): `engine/TailcatAddress.kt`, the check in `Tailcat.kt`, `TailcatAddressTest`, `docs/APP-PROTOCOL.md` |
| `595ec05` | Swift (Mac, iPhone): the same rule in `Tailcat.swift`, harness checks in `TailcatTest.swift` |

No cryptographic change, no format change, no new dependency; tailcat is not bumped.

## Answer

- **Released apps have the fault, now shown through the app's own engine and the real `libtailcat` (RAN, loopback).** The v26.8 engine, dialing a hostile address, dies: exit 134, `panic: can't seal with zero keys`.
  `relay-key-crash.md` had inferred this; it is now a certainty for the Kotlin engine.
- **The insecure flag is not needed for it (RAN).** A relay with an ordinary valid certificate for its own name does the same. Refusing the flag alone would not have closed it; the rule on relay hosts does.
- With the fix both addresses are refused, the hostile relay gets no connection, and the app goes on.
- **What is left:** a relay that is allowed (Tailscale's own) could still send the bad greeting. Only the upstream fix ends that.

## What is checked, and where

Every tailcat dial goes through one function in each engine, and the check is its first step (READ): `TailcatNode.Dial.viaTailcat` in Kotlin, `TailcatNode.dialTailcat` in Swift.
That covers scanned and pasted codes, pairing, Add device, unlock, sharing, automatic sync, scan asks and stored addresses. `tc_client_new` is called nowhere else.

**"Both paths".** The Rust core never dials: `split_qr` and `qr_with_tailcat` carry the address as text of at most 600 bytes. The switch (`vulti.rust`, `VULTI_RUST`) chooses sites, imports and the list only.
So the one check serves both builds. There is no Rust commit, and the tests ran with the switch on and off.

| Checked | Rule |
|---|---|
| Form | `tc`, base64url with one spelling, one CBOR map to its last byte, definite lengths, no tags, at most 600 characters |
| Keys `p`, `k`, `q` | all there, 32 bytes, not all zero |
| Region `r` | exactly one, with at least one relay; not by number alone (`i`) |
| Relay | a host name; `4`, `6`, `s`, `d` of the right form |
| Refused | `x` (no certificate check), `t` (another certificate accepted), `y` (the hybrid handshake), any key twice, any other one-character key (tailcat matches its own without regard to case) |
| Passed over | other keys, as tailcat does: the iroh address is under `vn` |
| Host | under `ipn.dev`; any other name must be in the relay map the app already downloads, read when needed and not again within a minute |

A refused address is a dial that failed: the local network and iroh go on, and the user sees the ordinary "cannot connect". The log says "address refused", never the address.
**Nothing stored is dropped:** `Tailcat.parse` and `Tailcat.address` are unchanged, so refused addresses are still kept and passed on.

## Do released addresses still work?

- **What releases write (READ, v26.6, v26.7, v26.8):** the region always comes from `https://tailcat.dev/derpmap.json`; the map address, the accept rule and the pinned tailcat are the same in all three.
- **The live map (RAN: one GET, 08:44 UTC; an earlier attempt was refused by the network rules):** 4 regions with one relay each, `tc301a` to `tc304a`, all under `ipn.dev`. None sets `CertName`, `InsecureForTests` or a port.
- Those 4 regions through tailcat's own encoder, alone and with an iroh address put in by v26.8's `Iroh.join`: 8 of 8 taken (RAN).
- **End to end on loopback (RAN),** the real `libtailcat`, with a stand-in map and relay under a throwaway CA: v26.8's own start-up made the address, and the new engine connected to it. New to v26.8 also connects. A relay outside `ipn.dev` that the map has also connects, after one read of the map.
- **Not proven:** what the map held on earlier days. An address naming a relay since removed, outside `ipn.dev`, would be refused; its relay is not in service through the map either.

## Tests

- `TailcatAddressTest` (desktop), 6 tests, addresses made by tailcat v0.8.0 from published test keys. One dials an address that names a relay on loopback and expects silence there. It needs `libtailcat` and is skipped without it.
- **Fails before (RAN, on and off):** with the check taken out of the dial and `libtailcat` there, that test fails, "the relay in the address was contacted". With the check, 6 of 6 pass.
- **Against tailcat's own parser (RAN, 2 seeds):** 40,000 addresses of the kind a server makes: all taken, the same hosts. 400,000 damaged ones: 39,065 taken, every one read by tailcat with the same hosts and no flag; 0 mismatches.

| Suite | Switch | This branch | `align-core` in the reports |
|---|---|---|---|
| fmt, clippy | - | clean | clean |
| Rust dev | - | 743 passed, 2 failed (`protocol_wipes`, the known debug-only pair) | 743, the same 2 |
| Rust release | - | 752 passed, 0 failed | 752 |
| Desktop | on | 430, 0 failed, 1 skipped | 424 |
| Desktop | off | 430, 0 failed, 1 skipped | 424 |
| Android unit | on | 39 passed | 39 |
| Android unit | off | 39 passed | 39 |
| Engine: all, retireddecoy, item | on | 1494, 107, 112 passed | 1494, 107, 112 |
| Engine: all, retireddecoy, item | off | 1493 of 1494, 107, 112 passed; `all` again: the same one failed | 1494, 107, 112 |

- Desktop: 424 and the 6 new tests. The skipped one is the loopback dial, as the suites had no `libtailcat`; it passed on and off when run with it.
- **The one engine failure, switch off, in both full runs** is "silent guest: the host stops waiting": 3,707 ms, then 3,570 ms on a quiet machine, against the test's limit of 3,500. It is a known limit on this machine type (F3 in `agent-suites.md`, `setup-fault.md`), and not from this branch: its part (`run.sh prev`) run by turns, 3 times each way, failed on the base `e38a5ca` in 3 of 6 (3,238 to 3,630 ms) and here in 0 of 6 (3,233 to 3,431 ms). `harden-setup-roster` widens the limit; this branch does not have that commit. **So there is no full engine run with the switch off without a failure.**
- The suites ran at the code of `595ec05`. The branch was pushed before they finished. A last one-line Swift edit came after they started; none of them compiles Swift.
- The Android and Rust suites ran at the same time; the rest one at a time. A 2 h limit stopped the first job as the engine suites began; they were then run from the start.
- Several desktop and Android runs stopped before any test, at Maven Central's "too many requests" (429); they were repeated until the build went through. Android compiled against a stand-in for ONNX, with `-x :vault:checkNativeLibs`.

The hostile relay and its addresses were scratch and are not committed. The committed test's relay only listens.

## Not run

- Everything Apple. The Android app itself, a device or emulator, Windows, macOS.
- A dial over a public relay: `run.sh tailcat`, `iroh`, `netlab`.
- An all-zero server key against the unfixed app; the check refuses it on reading alone.

## Needs a Mac

W is a worktree at `595ec05`; `scripts/build-tailcat.sh apple` and the core's libraries built as `apple/README.md` says.

```
cd "$W/apple" && xcodebuild -project Vulti.xcodeproj -scheme VultiHarness -configuration Debug -derivedDataPath build build
build/Build/Products/Debug/VultiHarness --tailcat     # first part "what may be dialed" is offline; the rest needs the internet
build/Build/Products/Debug/VultiHarness --iroh        # also e38a5ca's check
xcodebuild -project Vulti.xcodeproj -scheme Vulti -configuration Debug -derivedDataPath build build
bash harness-agent-tools/suites/apple.sh "$W" /tmp/ap on    # in vulti-blood: the typechecks; and off
bash harness-agent-tools/suites/real.sh "$W" /tmp/real on   # and off; leaves TailcatTest out
```

Run `--tailcat` once more with the two refusals in `dialTailcat` taken out: "a refused address's relay hears nothing" must FAIL.

## For the owner

1. **Which relays an address may name.** The coordinator chose C under decision 22; it can be changed in one function per engine (`knownRelay`).
   - A: only `ipn.dev`. Smallest; a relay on another domain needs an app update.
   - B: only the live map. Follows Tailscale; a dial needs the map first, and fails without it.
   - **C, built:** `ipn.dev` at once, else the map.
   - D: any host. Does not close the fault, as shown above.
2. If Tailscale ever sets `CertName` on a relay in the map, addresses naming it would be refused. None does today.
3. **iroh (READ only, nothing changed).** An address's iroh part names its relay too, and `parse_address` in `crates/vulti-net` takes any relay URL, `http://` and private hosts included. The dialer connects to it, so whoever wrote the address learns the device's network address and can make it contact a host of their choosing. No crash is known, and a panic there ends a task, not the app. The same kind of rule (n0's relays only) would close it.
4. **A note you could send to the tailcat maintainers.** Nothing was sent.

   > Hello, we build an app on libtailcat v0.8.0. Tailscale commit c896e0c2 (2026-12-11, "reject low-order 25519 keys") hardens key handling in `types/key`, `derp` and `magicsock`. As far as we can see, tailcat's main still pins a `tailscale.com` version from before it. Could you update the dependency past that commit and tag a release? We would like to pick it up. Thank you.
