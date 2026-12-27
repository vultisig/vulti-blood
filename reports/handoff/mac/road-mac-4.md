# The emergency key with Blood as host, and three devices again (entries 85(b), 85(c))

- **Does the Swift device open its Scan page by itself now? Yes, 3 tries of 3, about 0.05 s after Export is pressed.** This afternoon it never did.
- **Three devices, 5 runs (wanted 169 / 0): 169/0 five times. No hang.**

2026-12-27, 19:25 to 19:29 +04, macOS 26.6. vulti-blood `cde53782` (holds dc62ca78), toolkit `4b4cde86` (PIN), fork 0.0.23, fresh folders. Made-up vaults, software keys, all devices on this one Mac. No public connection.

## 85(b): the emergency key, Blood host, Swift guest

As in `road-mac-2.md`: Swift is attempt 3's test app over the Rust core, limited to this Mac; Blood is `vulti-ui walk`, no window. `_vbtesta._tcp`, port 47833. Export is pressed 5 s after the unlock. The guest's script now only waits for the Scan page; nobody presses Lock or Scan.

| | Try 1 | Try 2 | Try 3 |
|---|--:|--:|--:|
| from the press on Export to the Swift's "camera opened for export", ms | 49 to 70 | 5 to 43 | 8 to 44 |
| order at the Swift device | `scan_ask`, `bye` | `scan_ask`, `bye` | `scan_ask`, `bye` |
| host, guest lines | 32 / 0, 20 / 0 | 32 / 0, 20 / 0 | 32 / 0, 20 / 0 |
| the new key opens the vault on Blood and on Swift | yes, yes | yes, yes | yes, yes |
| the first picture is refused by both | yes | yes | yes |

- The range: Blood's log has the time at the end of each line, so the press lies between two of them.
- This afternoon the Swift device got `bye` alone. Now the ask comes first, at most 1 ms before it.
- The first picture is from before the second device was added, so its refusal does not prove that the export did it.
- Seen with the walk as the host, not with our app in a window, and with a picture given as a file, not with a camera.

## 85(c): the trio

`trio.sh` as in main, `VULTI_NET=l VULTI_KIND=_vbtrioc._tcp VULTI_PORT=47883 VULTI_STAMPS=1`, `nice -n 19`, 19:25:17 to 19:27:05.

| | Runs whole | Hangs |
|---|---|---|
| this afternoon, `782f032a` | 2 of 5 | 3 |
| evening, `d01d1af4` | 5 of 5 | 0 |
| now, `cde53782` | **5 of 5** | **0** |

- Time from C's lock to its `drop` of B's code: 9 of 15 vaults at or under 66 ms, the shortest 56 (`trio/gaps.txt`). This afternoon 3 of 7 that short hung (54, 58, 66 ms). So the short gap alone no longer brings the hang.
- With the evening's run: 10 runs, 30 vaults, none hung. The build from before the mends was not run beside it.

## Not run

- Swift as host, "Make a new code and key", more than two devices for the key: not in this entry.
- `pair.sh`, the automatic sync, `walk.sh`.
- The runs with a 1 s wait: nothing hung.

`road-mac-4/`: `key/` (all logs of the three tries, the scripts), `trio/`, `build/`.
