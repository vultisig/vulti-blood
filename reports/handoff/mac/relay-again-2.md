# 25 kB and 250 kB through the public relay (queue entry 43, a)

2026-12-27, 10:23 to 10:25 +04, Apple M5 Max. vulti-blood main `e670a325` (`blood/net` with "a window leaves spread out"), fork compiler
`0.0.23 (#a6b7e1c4)`, 26 functions, 3,678,856 bytes. Go's library is entry 4's. New York, relay only, both ends on this Mac, on the same connection for both. Test keys. Load 1.4 to 1.9.

## Outcome

- **25 kB one way is level in the app: Blood 703 ms, Go 641.** Last night 1418 against 597.
- **250 kB one way: Blood 3.07 s, Go 3.53.** Blood was a little quicker, but not in half of Go's time as in the cloud (0.77 against 1.69).
- **Pairing: Blood 8252 ms, Go 7849.** One run a side, so this says nothing.
- **18 public connections, 18 planned**, all to one relay. No run was repeated.

## One way, ms

| | Blood | Go | Blood, last night | Go, last night |
|---|---:|---:|---:|---:|
| **25 kB, in the app** | **703** | **641** | 1418 | 597 |
| 18 kB right after it, in the app | 1339 | 1247 | 1588 | 1390 |
| 25 kB, library to library | 691 | 617 | | |
| **250 kB, library to library** | **3065** | **3526** | | |
| 10 kB, first | 524 | 394 | | |
| five of 2 kB | 606 | 529 | | |

- The 25 kB row in the app is made as last night (`big.py`: from the sender's log line to the receiver's, one clock).
- **250 kB is not sent by the app here.** `onepub.py` is `far.py`'s `one`, there alone, with the public relay in place of the held-back one: a server and a client of the same library, 10 kB, five of 2 kB, 25 kB, 250 kB.
- One run a side. The way itself varies: Blood's own ping took 671 ms there and back. Blood is behind by 60 to 130 ms in every small row; whether that is Blood or the minute it ran in cannot be told from this.
- At 671 ms there and back 250 kB in 3065 ms is about nine one-way trips. The cloud's floor was five.

## In the app, ms

| | Blood | Go |
|---|---:|---:|
| Pairing: dial / connected / **both done** | 2584 / 3853 / **8252** | 3011 / 3974 / **7849** |
| Unlock: dial / connected / **open on B** | 3022 / 4071 / **5209** | 3012 / 3837 / **5021** |
| First message there and back, pair / unlock | 1270 / 1049 | 964 / 831 |
| "fingerprints differ when quiet" | 0 | 0 |

## Rehearsed first on a relay on this Mac, no public connection

One run of the app with Blood's library, held back 76 ms each way: 25 kB in **162 ms**, the 18 kB after it in 496. My first try of it stopped at once, as the probe wants its old folder's name in the path; that was before any public connection.

## Public connections

| | Planned | Made |
|---|---:|---:|
| App, Blood / Go | 7 / 7 | 7 / 7 |
| Library to library, Blood / Go | 2 / 2 | 2 / 2 |
| **Total** | **18** | **18** |

Counted by `watch.py` from the system's list of connections, ten times a second; a shorter one could be missed.

## Not run

(b) the relay map and (c) `partner-mac.md`: left, as ordered. A second run a side. 250 kB in the app.

`relay-again-2/`: `plan.txt`, `scripts/`, `results/`. The relay's address and local paths are replaced. The probes' caches and test vaults are deleted.
