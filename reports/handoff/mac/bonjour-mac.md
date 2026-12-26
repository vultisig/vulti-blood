# Bonjour in Blood beside macOS's own responder (queue entry 20)

2026-12-26, 23:45 to 23:48 +04, the Mac session. macOS 26.6, on Wi-Fi (interface 15 in `dns-sd`'s output). vulti-blood main
at `68c6269a`. Blood: upstream v0.0.23 built from source here, `blood 0.0.23 (#219fa5d2, store vintage #ce5d0f30)`.
`checks/net/bonjour/mac.sh <scratch>` as written, twice. No setting of the Mac was changed. macOS asked nothing about the
local network (the script ran from the agent's shell, not from Terminal).

## Outcome

**7 of 8 `ok`, the same in both runs. Not "all as expected".**

| Line | Run 1 | Run 2 |
|---|---|---|
| Blood's name is up beside Apple's responder | ok | ok |
| Apple finds Blood's | ok | ok |
| Apple reads its host and port | ok | ok |
| Apple finds the host's address | ok | ok |
| Apple hears Blood's goodbye | ok | ok |
| Blood finds Apple's | ok | ok |
| Blood hears Apple's goodbye | ok | ok |
| a name Apple has is not taken: Blood calls itself another | **FAILED** | **FAILED** |

**The failure:** `b-three` holds `up Apple two`, not `up Apple two (2)`. Blood's third program took the name that
`dns-sd -R "Apple two"` had registered about five seconds before, on another port (47993 beside Apple's 47992). Apple's
`dns-sd -R` said only "Name now registered and active" and nothing after. Blood's own browser then lists both under one
name:

```
found other ADDRESS:47992 Apple two
found code ADDRESS:47991 Blood. é one
found code ADDRESS:47993 Apple two
lost Apple two
lost Blood. é one
```

Apple's browser shows "Apple two" added once per interface (1, 15, 26, 27) and no second name. Whether Blood's probe for
the name got no answer from Apple's responder, or got one and did not act on it, was not looked into: nothing in `blood/`
is mended here.

## The four points asked for

1. **Output:** `bonjour-mac/run1-out.txt`, `run2-out.txt`, and what each program said as `run1-*.txt` and `run2-*.txt`. This
   Mac's address is replaced by `ADDRESS` in them.
2. **Firewall, as found:** `socketfilterfw --getglobalstate` says "Firewall is disabled. (State = 0)".
3. **Who shares UDP 5353 while it runs** (`lsof -nP -iUDP:5353` eight seconds into run 2, without root, so macOS's own
   responder is not listed): Blood's three `bonjour` programs with one IPv4 socket each; a browser (1 IPv4, 7 IPv6); another
   desktop app (3 IPv4, 10 IPv6); `adb` (2 IPv4, 1 IPv6). `bonjour-mac/lsof-during-run2.txt`.
4. Not the case: Blood's lines do not all fail.

## Not run

A signed app in the sandbox; a second device; IPv6.
