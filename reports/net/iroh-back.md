# iroh back in every app: what is ready, what each platform must give, what must pass

2026-12-27, for decision 66. Linux x86-64, Blood 0.0.23. **Two patches are ready and not applied**; the app has no iroh until the Blood port (`iroh/`, decision 64) is proven. No Rust iroh returns.

## Ready

| | |
|---|---|
| `iroh-back/road.patch` | the road with a second way beside tailcat; `tcaddr.join` and `split` again, with their comparison against the Kotlin; the checks |
| `iroh-back/app-open.patch` | C's: `open_road` names the empty second way, `road.second.None`, which the road then wants. With it the app is as today |

Both apply at `1d39ca2a`. **They can go in before iroh is there:** with `None` or the switch off nothing starts, and the app does as before (RAN: its two- and three-device scripts and automatic sync, 1,146 of 1,146 steps).

The road does as the released app does (`Iroh.swift`, `Tailcat.swift` 392 to 560 and 740 to 830):

| | |
|---|---|
| A dial | tailcat and iroh at once; the first to connect is the connection. The local network keeps its second's lead. It fails when both have |
| The other | gets 4 s to connect too, only to be counted, and is closed without a frame |
| Counts | first, also, late, failed, for each way, only of dials that went both; `Road.counted()` gives what is new |
| This device's address | iroh's inside tailcat's. A code waits 1.5 s longer for it; later it joins by itself, also when the relay changes |
| `vn...` alone | dialled, and given out where tailcat did not start |
| The switch | `Options.iroh`, read when the road opens |
| Its key | `Options.iroh_key` in, `Road.iroh_key()` out, base64 |

**Two differences.** If iroh connects first and breaks before the `hello`, tailcat is dialled after all; the released app gives up. And Android, Linux and Windows would give out a bare `vn...` too when tailcat did not start; the released ones give none. Neither changes the wire.

RAN with a stand-in for iroh (plain TCP on this machine, `stand.blood`): `road.py` 162 of 162 in 20 parts, 25 lines of them the race; 225 of 225 in `blood/net`; the addresses 0 mismatches against tailcat, 49,489 the same as the Kotlin; 7 broken copies caught;
0 places in freed memory with iroh's key, after 5 were found and mended. **Not run: any real iroh, a Mac, the clang back end.**

## For the iroh session: what to answer

`road.second.Second` in the patch: 15 calls, those of `vulti_net.h` in the shape of `libtailcat.Net`. Two things the compiler and the road ask:
- **The layer must have no state.** The road calls it from threads, and Blood refuses a layer with state there. All of it lies behind the handle that `open` gives, as `libtailcat/direct.blood` does it (`std.hot`, `try_box_lease`).
- `end` of a node ends its connections and brings back whoever waits; calls with a handle that is gone do nothing. `stand.blood` is an example.

## The app's part (C)

- Settings, "On trial": the switch "Use iroh as well as tailcat", two lines, the footer, as `VaultViews.swift` 1804 to 1815. The words are in the released app's ten languages (`i18n/words`). Shown only where the build has iroh.
- Kept on this device: `net.iroh.off`; the counts as `net.trial.<tailcat|iroh>.<first|also|late|lost>`, `lost` for what the road calls failed.
- **The key, where the released app has it,** so that the device keeps its iroh address after the change: Apple, the keychain account `tailcat.identity.iroh`, `{"key": base64}`; Android and the desktops, `iroh_key` inside the tailcat record. **Our road writes that record anew without it today:** the app should carry over what it does not know.
- `addresses.blood`: `is_address` takes `vn` too, as the Swift (`Tailcat.swift` 132); the test of `without-iroh-app.patch` turns round.

## What each platform's shell must give

UDP sockets are `std.sys.Net`, as tailcat's direct paths use them now. iroh wants two more, IPv4 and IPv6, and one thread or more. What is not there yet:

| | UDP | Told of another network | The relay's certificate | Else |
|---|---|---|---|---|
| **Mac** | works for tailcat (RAN there) | works for tailcat: `ui_shell.notice` | the system's roots | nothing more |
| **iOS** | the same calls; never run on a phone | the same notice, or `NWPathMonitor`: to be tried | Apple judges (decision 29): iroh's relay goes through the same `Trust` | in the background the sockets die: at the front again `changed` must be called |
| **Android** | the same calls; never run on a phone | **needed**: `ConnectivityManager`'s callback into `Options.changes`. The released app does that (`IrohTrial.kt` 39) and calls it at the front too | the system's store, or the built-in roots | the name servers of the current network: by bionic's own lookup, so none to be handed over; to be checked |
| **Linux** | works (RAN) | netlink, works for tailcat | the system's roots | nothing more |
| **Windows** | **not seen working**: Blood's network calls were seen under Wine, UDP and polling many sockets not by me | **needed**: `NotifyIpInterfaceChange` | as tailcat there: open | the firewall may ask at the first UDP socket |

## What must pass before it goes in

Each on every target that has it. "Real" is the released app's own `vulti-net`, in a test copy, with test keys.

| | Check | Bar |
|---|---|---|
| 1 | Blood and real, each as host and guest, a code and automatic sync, by the relay and directly | all, 20 times each |
| 2 | `road.py`, `second` and `ways`, with the real port in the stand-in's place; one side Blood's tailcat with a dead relay | whole |
| 3 | Go's tailcat reads our joined address; a real device takes it apart to the same key and relay | all |
| 4 | 16 MiB each way; a change of keys on the way; loss, delay, reordering, as `../net/tcp6.md` has them for tailcat | none lost; no slower than the real pair |
| 5 | A relay that ends, hangs up, is refused, speaks TLS 1.2 alone; a network that changes; a minute's sleep | back within the real one's time, and `trouble` says why |
| 6 | Two hours linked and idle | no more processor or memory than the real one |
| 7 | Speed in the app beside the released one: code to connected, code to both done, unlock, one save; five runs a side | no slower (decision 13). The Mac's one run of the real one: 1.6 s, 3.9 s, 2.0 s, 0.4 s by a public relay |
| 8 | Wipes: `road/freed.py` with the port; the session keys of QUIC | 0 places |
| 9 | Bytes it adds, stripped | under the Rust's 8.9 MB on the Mac; written down for each target |
| 10 | The fuzzing session's harness over its packets, the relay's frames and the addresses | nothing found in its usual run |
| 11 | The switch off: no socket, no thread, no byte to iroh's relays | seen on the wire |
| 12 | Broken copies of the port and of the road | all caught |

**Public relays:** iroh's take test keys only, a few runs, as decision 25 has it. Everything damaged stays on loopback.

## For the owner

- iroh's public relays are free, limited, and meant for development and hobby use (`SPEC.md` 4886). The released app has the same.
- With iroh on, two companies' relays see this device's network address again.
