# Bonjour again (queue entries 21a and 25)

2026-12-27, 01:53 to 01:57 +04, the Mac session. macOS 26.6, Wi-Fi. vulti-blood main at `28499ba3`. Blood: upstream v0.0.23
built from source here. No setting of the Mac was changed; the firewall is as before (disabled). macOS asked nothing about
the local network. Addresses and the host name are replaced in the files.

## 21a. Blood's own Bonjour beside macOS's responder: 10 of 10, twice

`checks/net/bonjour/mac.sh` as written, into two new scratch folders: ten `ok` and "all as expected", exit 0, both runs. The
line that failed in entry 20 ("a name Apple has is not taken: Blood calls itself another") is `ok` both times, and so are
the two new ones ("a name Blood has is not taken: Apple calls itself another", "Apple keeps its name").
`bonjour-mac-2/bonjour-run1.txt`, `bonjour-run2.txt`.

## 25. macOS's own responder, from Blood: 15 of 16 as written, twice; 16 of 16 with a longer wait

`mac/ui-shell/nearby/mac.sh` as written, two new folders. It builds first time (its 9 tests pass). Both runs:

| Line | Run 1 | Run 2 |
|---|---|---|
| the 12 lines from "the name is up" to "and the other program's" | ok | ok |
| Apple hears the goodbye | **FAILED** | **FAILED** |
| nothing failed (one), (taken) | ok | ok |
| no call waits | ok, longest call 6 ms | ok, longest call 6 ms |

The failing line looks for `Rmv ... Blood. é one` in `dns-sd -B`'s output. The script stops that browser one second after
Blood's programs end. In a scratch copy that waits five seconds instead (the only change: `sleep 1` to `sleep 5` after
`wait $p1 $p2 $p3`), the run gives **16 `ok` and "all as expected"**, once: the removal is printed 18.9 s after the name was
added, and the program holds the name for 14 s. So Apple's browser does hear the goodbye, some seconds after the program
ends and not within one. Whether the delay is the responder's or Blood's way of letting go was not looked into.
`bonjour-mac-2/nearby-run1.txt` to `nearby-run3.txt` (run 3 is the scratch copy), and Apple's browser for each.

## Not run

21b (the second device, `reports/net/partner-mac.md`). The run with the local-network permission refused (the owner's).
