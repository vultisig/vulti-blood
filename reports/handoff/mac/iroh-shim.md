# iroh back in the Mac app

2026-12-26, a cloud session (linux-x64, cargo 1.100.1). An experiment: test keys only, nothing ships, no cryptographer has reviewed it.

- **No new Rust was needed.** iroh was never behind UniFFI. The app links `crates/vulti-net`, a small Rust library with its own C header, lock file and Swift module (`CVultiNet`). That crate is the shim.
- **It is still on the app branch, unchanged:** same git tree as at 3f6bfc16 (`602d7c8f`). `Iroh.swift` is unchanged too. Only the link settings were taken out, so `canImport(CVultiNet)` was false.
- **What is new:** a build script, an 18-line patch of link settings, and a check, all in `mac/iroh-shim/`. No Swift file changes.
- **Checked on Linux:** 8 of 8 pairs of devices print the same through the C header as through the crate's Rust functions. 15 of 15 broken copies are caught.
- **Not run here:** anything on a Mac, any Swift, and the unchanged library through a real relay.
- **Since then the Mac has run it:** `iroh-back.md`. It works over iroh alone, direct and by the public relay. Where the two reports differ, that one holds. `build.sh` and `same-names.sh` had a fault on macOS, now mended with the Mac's own fix (`iroh-back/shim-nm.diff`).

## The functions: 20, all of them used by `Iroh.swift`

| Group | Functions |
|---|---|
| Key | `vn_key_generate` |
| Device | `vn_node_start`, `vn_node_address`, `vn_node_dial`, `vn_node_accept`, `vn_node_network_changed`, `vn_node_close`, `vn_node_is_closed`, `vn_node_free` |
| Connection | `vn_conn_read`, `vn_conn_write`, `vn_conn_close_write`, `vn_conn_close`, `vn_conn_is_direct`, `vn_conn_free` |
| Cancel a dial | `vn_cancel_new`, `vn_cancel`, `vn_cancel_free` |
| Text | `vn_last_error` (debug builds only), `vn_string_free` |

- **No relay setting.** The crate uses iroh's four default public relays. `relay_only` is an argument of `vn_node_start`; the app passes `false`.
- **No tickets.** An address is `vn`, the public key in hex, a comma and the relay's URL. `Iroh.join` and `split` put it into the tailcat address, in Swift.
- **Limits, in the crate:** 16 connections wait per kind; a peer that says nothing is dropped after 15 s; closing the write side waits up to 5 s.
- iroh does its own QUIC encryption with its own key, as before. The Vulti session inside is the Blood core's.

## For the Mac agent

`V` is vulti-blood; `A` is the worktree of `vulti-wip/first-mac-build` at `8e3283f7`, with the Blood core and tailcat in place.

```sh
rustup target list --installed          # must have aarch64-apple-darwin; the baseline build used it
$V/mac/iroh-shim/build.sh $A $A/bindings/ios/CVultiNet/macos --target aarch64-apple-darwin
                                        # wanted: "build: 20 functions, ... bytes"
git -C $A apply --check $V/mac/iroh-shim/link.patch && git -C $A apply $V/mac/iroh-shim/link.patch
$V/mac/iroh-shim/same-names.sh $A/bindings/ios/CVultiNet/macos/libvulti_net.a \
    $A/bindings/ios/VultiFFI.xcframework/macos-arm64/libvulti_blood.a <the Blood libtailcat_macos.a>
                                        # wanted: "none in more than one"
```

1. **Offline:** `CARGO_NET_OFFLINE=true` before `build.sh` should work, since the baseline built this crate on that Mac. If cargo wants a crate that is not in the lock, stop: `--locked` refuses it.
2. **Order:** `drop-in.sh` takes the link settings out again. Apply the patch after each run of it. If you run `xcodegen`, `project.yml` is patched as well.
3. **Build the app** as in attempt 3. No linker flag is missing: `SystemConfiguration` and `Network` stayed in the project.
4. **Check that iroh is linked:** `nm` on the unstripped app shows `_vn_node_start`, and Settings shows "On trial".
5. **Probe scripts:** leave out `IrohStub.swift` and compile the real `Harness/IrohTest.swift`, with `CVultiNet/macos/Headers` as an include path and `-lvulti_net`.
6. **One run of `VultiHarness --iroh`.** It uses iroh's public relays with new test keys, so run it once, not in a loop. It covers iroh alone, both together, and either one down.
7. **Then in the app:** pair and sync two copies with different Bonjour types. Turn the switch off and on. Read the counts in Settings.
8. **Measure:** main executable `strip -x` and the link map, as in attempt 3; `check/size.sh` with `LDLIBS="-framework Security -framework CoreFoundation -framework SystemConfiguration -framework Network -framework Foundation -lobjc"` (a guess here; it worked on the Mac).

**To know before launching:**
- iroh is **on by default**, so each launch contacts the public relays. Off: the switch, or `defaults write org.vulti.blood net.iroh.off -bool YES`, then relaunch.
- Its key is a new item, `tailcat.identity.iroh`, in Vulti Blood's own keychain service. The real app's is not touched.
- The names inside the tunnel, `vulti/qr/1` and `vulti/sync/1`, are the real app's as well. They are part of the protocol, like ports 47823 and 47824 inside tailcat.
- The patch is for macOS alone. The iPhone's link settings stay out.

## What ran on Linux

**The check** (`check/check.py`). Two processes, each in C on the header or in Rust on the crate's functions, make the same calls and print every answer: 32 lines for the host, 36 for the guest.

| Pairs (host and guest: C or Rust) | Result |
|---|---|
| relay alone, 4 pairs | the same, 4 of 4; about 5,800 datagrams through the relay each |
| direct paths allowed, 4 pairs | the same, 4 of 4; all went direct |

- **Covered:** addresses good and bad, both kinds, 1 byte to 3 MB each way, end, timeout, cancel before and during a dial, close from another thread, the queue of 16, a network change, closing the device.
- **What this does not say:** both sides are the same crate, so it proves the C layer and not iroh. A difference between vulti-net and a second implementation cannot exist, because there is none.
- **A test copy,** with one line changed: the relay is one on this machine. Built without link-time optimisation.
- **The relay is mine,** `check/relay.py`, about 100 lines. iroh's own server needs at least ten crates that are not in vulti's lock (`clap`, `dashmap`, `rcgen`, `toml` and others). Mine has no TLS and does not verify who asks.
- It ran in a network namespace with loopback alone, so nothing left the machine.

**Broken copies:** 15 of 15 caught, and the unbroken one passed both times. The check itself had two faults on the way, both mended:
- Number 5 (`relay_only` ignored) was not caught at first: its partner had no direct path to offer. It is now also paired with itself.
- The unbroken copy failed once under load: a dial could arrive inside a 200 ms wait that expects none. The guest now waits for the host there.
- After the last change everything was run again: the 15 copies once, the 8 pairs three times, 24 of 24.

**The unchanged library, one try at the public relays:** it started, and had no address after 12 s. This machine cannot resolve the relay's name. So its relay path over TLS is **not** tested here.

**Names:** the shim defines 39,232 global names, the Blood core 334 (built here with Blood 0.0.22), **none in both**. The Blood tailcat was not built (it needs 0.0.23, which is not on this machine). Its prefixes `tc_`, `tcb_` and `tcbrt_` do not occur in the shim.

## Size

| linux-x64, unchanged crate, its own release profile | Bytes |
|---|---:|
| Archive | 140,802,368 |
| **Added to a stripped program, Rust's standard library included** | **9,352,272** |
| That program, gzip | 3,854,640 |

- **My estimate for the Mac was wrong.** I said about 7.0 MB, and a main executable of 24 to 25 MB. That was the link map's share alone, without Rust's symbol names and link tables. Measured there (`iroh-back.md`):

| arm64, bytes | iroh adds | Main executable |
|---|---:|---:|
| `strip -x`, as all the tables use | **11,849,952** | 29,012,776 |
| `strip`, as the project's archive setting does | 8,885,392 | 25,787,976 |
| link map: iroh 6,597,496, Rust std 371,715 | 6,969,211 | |

The whole app is 40,910,629 with `strip -x`, against 57,768,072 at baseline.

## Parity: 37 rows of `baseline-features.md` should come back

None was tried here. The Mac has since tried ten of the 38 rows that name iroh (these and 213): `iroh-back.md`.

| Rows | What returns |
|---|---|
| **214** | the "On trial" section: the switch and the counts |
| **165** | sync away from home by either way; a device whose address has only an iroh part can be reached |
| 5, 6, 8, 13, 14, 19, 21, 80, 81, 82, 102, 130, 135, 136, 140, 145, 146, 147, 148, 151, 152, 155, 156, 157, 158, 159, 164, 166, 167, 168, 181, 189, 206 | the second way between networks, when tailcat fails |
| 57, 169 | the way shown may be iroh's |

Row 213 (Settings) then has all its sections. Tailcat and iroh race again on every dial between networks, so attempt 3's tailcat timings are not comparable with a build that has both.

## Left

- What `iroh-back.md` lists as not done.
- An option in `drop-in.sh` to leave iroh linked would make the patch unnecessary: `iroh-back/drop-in-keep-iroh.diff`, not applied by me.
- `vulti-wip/harden-iroh-split` (a crash in Swift on a 1 to 2 byte address) is not on the app branch. That code runs with or without iroh.
