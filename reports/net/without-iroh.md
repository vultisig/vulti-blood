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
