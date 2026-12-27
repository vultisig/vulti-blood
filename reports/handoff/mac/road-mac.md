# The Blood app over the network, with itself and beside the Swift app (queue entry 29)

2026-12-27, 09:55 to 10:16 +04, Apple M5 Max, macOS 26.6. vulti-blood main `e670a325`, toolkit `5ae75d24` (what `PIN` says; the queue's note names
`fa05cf9d`), fork compiler `0.0.23 (#a6b7e1c4)`. Test vaults and software keys, the local network alone, both devices on this one Mac. Load 1.6 to 3.1.

## Outcome

- **It links.** `dns_sd`, the shell and the road together: built in 16 s without a message, 14.7 MB. No bundle was made.
- **Two Blood devices: right.** 185 lines, 0 `FAIL`, in both runs; automatic sync 26 and 0, both runs.
- **Blood beside Swift: right both ways, with three mends of the test scripts and none of the app.** `blood-first` 176 lines and 0 `FAIL`, `swift-first` 131 and 0, exit 0:
  joining, unlocking by the other, changes both ways, automatic sync after a lock.
- **As written, `app-mac.sh` cannot pass its second part** (26 and 30 `FAIL`): the causes are below.
- **Three vaults at once: not right.** `trio.sh` wanted 169 and 0; it gave 166 and 3, then 160 and 9. In 7 of 8 runs over the network something failed. One vault of three alone:
  3 runs of 3 right. Over a folder: 169 and 0. This is the finding to look at.
- **macOS put no question about the local network on the screen.**

| Run | pair | trio | sync | blood-first | swift-first |
|---|---|---|---|---|---|
| Wanted | 185 / 0 | 169 / 0 | 26 / 0 | - / 0 | - / 0 |
| 1. As written | 185 / 0 | **166 / 3** | 26 / 0 | 98 / 26 | 43 / 30 |
| 2. Mend A | 185 / 0 | **160 / 9** | 26 / 0 | 162 / 1 | 58 / 27 |
| 3. Mends A, B, second part alone | | | | 162 / 1 | 112 / 7 |
| 4. Mends A, B, C, second part alone | | | | **176 / 0** | **131 / 0** |

`walk.sh` before it: 489 lines, 0 `FAIL`, 59 s.

## The three mends, in scratch copies

| | What was wrong | Mend |
|---|---|---|
| A | `swift()` in `app-mac.sh`: its second `sed` rule finds the `/x/` that the first has just written, so the Swift app looks for `.../blood-first/SCRATCH/.../x/pair.png`: "waitfile pair.png 30001 ms" | `app-mac.diff` |
| B | A walk reads codes with a stand-in (`core/qr.blood`): level Q, bytes only. The Swift app's code to add a device is level M, and holds letters and figures: "This picture doesn't open a vault" | `recode.swift` reads the Swift app's picture as that app does and hands on its text; `stand-in-reader.diff`, one line, takes it |
| C | `syncA.txt` and `syncB.txt` lack `axout AXEnhancedUserInterface`. Without it the Swift app's tree is empty: "press Unlock ... not there", "expect Linked to ..." | `sync-scripts.diff` |

- **B is about the walk alone, but it leaves a gap:** the app in a window reads codes with the system's reader, which this run does not touch. That a Blood app's *window* reads the Swift app's code to add a device is not shown.
- The `FAIL` of 162 / 1 was C's, not a difference of words.

## Three vaults at once

Always the last step: B shows a code, C opens the vault with it, and each looks for "Linked to" the other.

| Run, first Bonjour type | Runs | With a `FAIL` |
|---|---:|---:|
| three vaults at once, same device names (as written) | 5 | **4** |
| three vaults at once, each with names of its own | 3 | **3** |
| one vault alone | 3 | 0 |
| three at once over a folder, no network | 1 | 0 |

1. **"Not linked"** on one of the two sides right after the unlock, the other side sees the link (all 7). Printed once: "Not linked, Synced 6:11", 0.4 s after the unlock
   (`logs/trio-3-*`). `expect` gives up at once when nothing is waited for, so its 5 s say nothing.
2. **The unlock hangs** in 2 of the 5 runs with the same names, both times the renamed vault: B stays at "hosting", C at "working", then "The other device stopped"
   (`logs/trio-2-*`, `trio-4-*`). Never in the 3 with own names: too few to blame the names.

It comes with other vaults' devices announcing nearby. Why was not found. Linux has its own Bonjour in that place and gave 169 and 0. In the runs with own names one line more fails, "Now scan Mac A with
the new device": the changed names' doing, not counted.

## Times

| | ms |
|---|---|
| `drop` to `wait`, Swift joins Blood (3 runs) | 1635, 1389, 1396 |
| Blood joins Swift | Blood's log has no times; from the code on the Swift side to "joined", 1202 and 1316 |

## The signed first app, which ran beside it

- **It reacts, as it is on the same Bonjour type:** its system log shows it looking up the test devices and making or taking 157 short connections from 09:57 to 10:15, 47 in the busiest
  minute, none in the 7 minutes before. The Swift test apps log "auto: not one of this device's hosts" and let go.
- **Nothing of it changed:** files, sizes, times, sockets and settings are the same before and after. Its window was not looked at.
- `log` read the system's log for its process; no permission was asked for. Port 47833 was in use at least once ("Address already in use") and the Swift app took another.

## Not run

A second machine or a phone; tailcat; a Blood window; a cause for the three vaults.

`road-mac/`: outputs of the four runs, the diffs, `modes.py` (which kind of code a picture holds, never its text) and `swift-code.txt`, `trio-again.sh`, logs of run 4 and of the failed trios. The other logs, the test
vaults and all pictures of codes are deleted. Local paths are replaced.
