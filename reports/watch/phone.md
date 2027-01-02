# The iPhone's side of its watch, in Blood

An iPhone with the released app asks its Apple Watch at an unlock and for a 2FA code, and adds it to the vault. The Blood app had none of
this. The engine is `blood/watch_phone/`, for `blood/ui_app` (package `app`, beside `core/`). It is not in the app yet, and has not run on
an iPhone or a watch.

| File | What it is | Original (26.9) |
| --- | --- | --- |
| `wrist.blood` | The link's messages and streams, offers and sessions, unlock, codes, pieces, the nearby check's answers, adding | `CosignLink.swift`, `CosignPhone.swift`, `CosignOwner.swift` (`CosignAsk`, `CosignHost`), of `HostServer.swift` one offer's answer |
| `helper.blood` | The vault's other device when a co-signer is added, and what is said to it; `added` for the records | `CosignLinkHelp`, `CosignSurvivor`, `CosignHost.linked`, `.scanned`, `CosignerBook.adding` |

It has no thread, clock, radio, screen or file. The app tells it what happened and the time in ms, then takes its messages and its news.
All it needs of the core is in the Mac library; nothing of key handling, formats or random numbers is changed.

## What the app does with it

1. One `Phone.new(name, 60000)`, with the service `app.wrist.Own` over `app.device.Keys` (public key, seed, signature).
2. `home(mark, known, now)` when a vault comes to the front, or its live co-signers change. `known`: `app.cosigners.live` of the roster.
3. After **every** call: while `next_message()` gives one, send it and say `delivered(ok, now)`; it gives none before that. Then every `next_news()`.
4. `tick(now)` at `due()` (0: no need).
5. Unlock: `can_unlock(epoch)` says whether there is one to ask, `asks(epoch)` names the one that is connected, or none; `unlock(..)`, then `Unlocked` or `NoUnlock` within 3 s, then the QR.
6. Code: `code(entry, mine, now)`, then `Code` (a frame: read it, wipe it) or `NoCode`, `entry` by `piece_name(mine)` in the roster's `cosign_codes`. With the vault open and after each change: `give_pieces(..)`.
7. `Left`: the record goes from the home one of its marks names; with no mark, from the only home it helps, else from none (`CosignPhone.left`).
8. Adding: `add(..)` gives the id and seed. The second member is the emergency key in hand, else an open link, else a scan (`Asking`).
   Once it is ready `offer_watch(other, now)`; at `Part` its part is asked for and given with `part(..)`; for a key in hand it is `sealed_part(..)`.
   `Added`: keep it with `added(..)`, tell the other device (`Asking.done`), and call `home` again.
9. The other device: `Helper.linked` on each open link of the real vault, or `Helper.scanned` after a scan whose first message is `cosign_request`.
   Never in the decoy vault: over a link `linked` sees to it, after a scan the app refuses (`stored.decoy`).

## The system's side

Nobody has begun it: there is no `WCSession`, `CBPeripheralManager` or `NISession` in `ios/` or `watch/`. By `../handoff/ios/QUEUE.md` the iPhone app
and the watch app are the Mac's second agent's. The originals: `apple/PhoneWatch/SystemLink.swift` and `DeviceRadio.swift` of 26.9.

1. `WCSession`: activate; tell the app of each change of reachable, paired and watch app installed; when it is deactivated, activate again.
2. Out: one message at a time, at most 60,000 bytes, by `sendMessageData`. `delivered(true)` on the reply; false on an error, when not reachable, or after 10 s.
3. In: `didReceiveMessageData`, in order, to `heard`; the reply is empty data.
4. `active(on)`: on is reachable and the app in front; at each change.
5. `Advertise`: the 16-byte token as the one service UUID for 2.7 s; a later token replaces it and stays on. `CBPeripheralManager` is made at its first use: that is when the system asks.
6. `Range`: the token is an archived `NIDiscoveryToken`. An `NISession`; its own token back with `ranged`; `NINearbyPeerConfiguration` for 2.7 s, run again on a removal by timeout. With no UWB, or refused: `ranged` with nothing. It decides nothing.
7. `app.wrist.Own` over the app's own `app.device.Keys`. No new key.
8. The project: the watch app embedded, its id under the iPhone app's, `WKCompanionAppBundleIdentifier` that app's id, and in both `NSNearbyInteractionUsageDescription` and `NSBluetoothAlwaysUsageDescription` (texts: `apple/project.yml` 210, 211, 289, 290). `watch/project.py` makes the watch's project.

A simulator has no radios: there the released app advertises nothing and says yes.

## Tested on Linux

`checks/watch/phone.sh <v26.9> <libvulti_ffi.a> [rounds]`: the engine with the released watch app's own Swift, unchanged but for two
lines that note what it opens. The watch runs twice: on UniFFI's Swift and the Rust library, as released, and on the drop-in and
Blood. The link and the radios are memory; the identities are software keys.

| Check | Result (30 December) |
| --- | --- |
| With the watch on Rust | 12 rounds, 1,098 checks, 0 wrong |
| With the watch on Blood | 12 rounds, 1,098 checks, 0 wrong |
| Broken copies (`phone/broken.py`) | 37 of 37 caught, the watch on Rust; 9 of them by the searches below alone |
| Every block the library frees, searched (`phone/freed.c`) | about 105,000 blocks in 2 rounds, 0 with a secret |
| The stack after each call, on a stack of its own (`phone/freed.c`, as `checks/wear/apart.py`) | 10,329 calls, 0 with a secret |
| On the fork's Blood 0.0.27 (f26e8fb6, compiler `ac131dc7…`), no line changed | 1,098 checks with the watch on Rust, 0 wrong; an unlock 0.55 to 0.56, a code 0.70 to 0.72, a session 0.81 to 0.86; both searches 0 |
| Speed (`Wrist.. <n> --speed`; the released asking code and session on Rust, the same watch; medians of 100, 3 runs) | an unlock 0.56 to 0.57 of the time, a code 0.71 to 0.73, a session 0.76 to 0.91 (medians of 20) |

A round: joining; unlocks by Bluetooth, by UWB, and where one side has no UWB; the second vault; too far, not in front, another vault's
challenge, an old key; codes and pieces; the app away and back, the watch app away, a lost offer; two vaults with one watch; stopping at the
watch. Cancel on either side, a refusal, a bad part, no answer, no id left, and 2,000 bad messages.

Each message is compared with what the released functions make of the same vault (`phone/cut.py` takes them out of the app): `cosign_enroll`,
`cosign_unlock`, `cosign_pieces`, `cosign_request`, `cosign_key` and `cosign_done` have the same members and values. `cosign_code` and
`near_started` and `finish` are compared with copies of the literals. The order of members differs: the released app's
is that of a Swift dictionary, another at each start. The other device's side was run against the released one both ways, and 1,000 messages
in any order, wrong ones too, got the same answers.

Looked for, as bytes, reversed and as base64 or text: the whole code, the phone's and the watch's piece of it, the enrolment's seed, the secret numbers of
all three devices' shares, and what is constant in their partials. The search of freed blocks was blind at first, since Blood keeps small blocks for
itself; seeing, it found two places in the engine, both mended: a code taken out of a list stayed in the list's block (a short text lies in its
value), and the entries when no id was left. Each call runs on a stack
of its own that nothing else writes to, with the vector registers empty before it. A planted code 4 KB down is found; one right below is gone, because the
engine's own next steps in the same call write over it. **In registers something is left:** in 446 of the 10,329 calls 8 bytes or more of the enrolment's
seed, from copying it and from reading its base64. The next code that uses those registers writes over them.
The fork's compiler from abfcd1d6 on empties them before each exported function returns: **0 in 7,597 calls** with it. That holds for a library, as the watch's
core is. **In the iPhone app the engine is Blood called by Blood, with no exported function between: there nothing empties them.** Memory that is still in use is not searched: there the engine keeps what it needs.

**Changed on 30 December, evening** (Blood 0.0.27, abfcd1d6): a watch that is added again while its session is open (the screens' session found it): the session is the
new number's from then on, and gets its pieces (`Phone.home`); while its own number is still a live one it keeps that, or two records of one watch take turns. With the
released watch's Swift, on Rust and on Blood: **12 rounds, 1,170 checks each, 0 wrong**; both searches 0 secrets, registers 0. Broken copies: 39 of 39 caught, two of them new.

Not tested: a real WatchConnectivity, UWB or Bluetooth; Secure Enclave keys; the app around the engine; an emergency key as the second member.
