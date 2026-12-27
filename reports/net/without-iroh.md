# Without iroh: what a person loses, and what the app does instead

2026-12-27, for decision 58 ("remove IROH from now"; decision 32 is withdrawn). READ in the released app at `3f6bfc16` unless it says RAN. Written before anything was cut.

## Answer

**No released device is out of reach in ordinary use: every one of them has tailcat too, and gives out its iroh address inside its tailcat address, which we read as tailcat does.** What goes is the second way between networks. Three losses:

1. **No second way when tailcat fails.** If Tailscale's relays are down, or a network blocks them, the released app may still get through by iroh's. Ours then has the local network alone. This is the loss that matters.
2. **Sometimes slower to connect away from home.** The released app dials both ways at once and takes the first; ours has tailcat's time always.
3. **The section "On trial" in Settings**, its switch and its counts. Nothing is left for it to switch.

And one gain: at the start and away from home one company's relays see the device's network address, not two.

## Case by case

| Case | The released app | The Blood app |
|---|---|---|
| Same network | Bonjour | the same; iroh had no part |
| Two networks, tailcat works | tailcat and iroh at once, the first to connect is used, the other closed (`Tailcat.swift` 752) | tailcat. For a scanned code the local network is preferred by a second, as before |
| **Tailcat's relays down or blocked, iroh's not** | iroh carries it | **not connected.** The local network still works; what was saved waits until the two meet |
| A direct path that one finds and the other does not | the one that finds it, or either's relay | tailcat's direct path, else its relay: slower, not cut off. Tailcat's own gaps: `parity-2.md`, rows 22 and 23 |
| A filter that speaks TLS 1.2 alone | tailcat by 1.2; whether iroh gets through was not checked | neither (accepted, `parity-2.md` row 11); the app can say why |
| **A released Apple device whose tailcat has not started** gives out a bare iroh address (`vn...`, `Iroh.swift` 53) | an Apple app with iroh dials it | not dialled, not kept, and the tailcat address known from before stays (`addresses.blood`, `is_address`). It is reached on the local network, and from anywhere once its tailcat is up. The Android and desktop apps do the same today (`APP-PROTOCOL.md` 290) |
| Android and desktop devices | always have a tailcat address | reached by it |
| Codes and addresses with an iroh part | taken apart, both dialled | dialled as they are: the reader passes over the part. RAN against tailcat's own library |
| Addresses of other devices that we pass on (`tcs`) | whole | whole, so two released devices still find each other by iroh through us |
| Our address at a released device | with an iroh part | without one; it dials tailcat alone, as for a device whose iroh is switched off |
| It still has this device's old address, iroh part and all | | it dials both, iroh fails, tailcat connects: a dial fails only when both have. If the tailcat identity was kept, that part is still right |
| The AutoFill sheet's piece of a code, asks to scan | over both | over tailcat |
| The old iroh key in the keychain (`tailcat.identity.iroh`) | used | never read; it stays there. It opens nothing of a vault |

`reports/handoff/mac/baseline-features.md` names iroh in 38 rows: 214 is gone, 213 lacks that section, and the other 36 work with tailcat as their one way between networks.

## Time

From the Mac's own runs, one each, different relays and loads; so they show an order of size, no more.

| Code read to both done, by a public relay | |
|---|---:|
| iroh (`iroh-back.md`, 26 Dec) | 3.9 s |
| Blood's tailcat, 26 Dec; 27 Dec (`relay-again-3.md`) | 10.9 s; 8.0 s |
| Go's tailcat, 27 Dec | 8.1 s |

The difference between iroh's and tailcat's row is the most a person could lose there, and only where iroh would have won. Blood and Go are level.

## Bytes

| | Saved |
|---|---:|
| The app in Blood (`blood/ui_app`) | **0**: iroh was never in it |
| The Swift app over the Blood core, against the same with iroh: `strip -x` | **11,849,952** (40,910,629 to 29,060,677) |
| the same, stripped as the archive is | 8,885,392 (37,383,605 to 28,498,213) |

Measured on the Mac on 26 Dec (`iroh-back.md`); not measured again.

## For the owner

- Loss 1 has one cure without iroh: a relay of our own beside Tailscale's. Tailcat's address can name any relay. Not begun, not asked.
- The website, the store texts and the privacy policy of the released app name iroh and its operator. They must change on the day an app without it ships, not before.

## What was cut, and what holds its place

| Where | Gone | Instead |
|---|---|---|
| `blood/net/tcaddr` | `join`, `split` and their exports: nothing called them | the reader passes over the iroh part, as it did |
| `blood/net/road` | | a bare `vn...` address is not dialled at all (before, tailcat tried it every half second for 25 s) |
| `checks/net/iroh`, the Kotlin half of `checks/net/tcaddr` | the test peer, the comparison of `join` and `split` | 34,974 addresses with an iroh part, read as tailcat's library reads them |
| `mac/`, the library session's | **`git rm -r mac/iroh-shim`, then `git apply reports/net/without-iroh-mac.patch`** | `drop-in.sh` has no `--keep-iroh`; it takes iroh out, as it did without that word. No `vulti_net` is left in either project file of `3f6bfc16` but one comment (RAN on Linux) |
| `blood/ui_app`, C's | **`git apply reports/net/without-iroh-app.patch`** | a comment, and a test: a released device's address is kept and passed on whole, a bare iroh one is none |

There was no iroh in `mac/ui-shell`, its bundle, or the library of `blood/net`: `libtailcat.so` has the same size as before.

**Ran on Linux:** `road.py` 137 of 137 (`released` is new: an address with an iroh part from the guest's side, a bare one, and that we give none out); `blood test` 223 of 223; `tcaddr` 0 mismatches on both back ends;
the library beside Go's, all as expected; the app's fast tests with the patch 510 of 510; the app built with both, its two- and three-device scripts and the automatic sync over the local network, by the relay alone, and by both: 1,146 of 1,146 steps. Broken copies: 9 of 9 of the addresses, 1 of 1 of the road, 2 of 2 of the app's test. No Mac.

## For the Mac

Nothing of iroh has to be built any more: no `scripts/build-vulti-net.sh`, no `CVultiNet`. Rebuild from fresh folders: the app in Blood with its road, and, if the Swift app over the Blood core is still wanted, `drop-in.sh` without `--keep-iroh`.
1. `nm` on the unstripped app: no name with `vn_node`, none with `iroh`.
2. The pair and trio runs as before. One pairing of the Blood app with the released app's code **in a harness or a test copy, never the real app**: a code shown by each.
3. The main executable's size, if a table still wants it.
