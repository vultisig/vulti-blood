# A relay that will not talk to us: what the app can say

2026-12-27, after the Mac's run (`../archive/mac/relay-again-3.md`, 2). Linux x86-64, Blood 0.0.23; not run on a Mac.

**The library now names both cases, and the road hands it on. The app still has to show it: `blood/ui_app`, not mine.**

| At the relay | `relay_error`, and the end of a dial's "context deadline exceeded: ..." |
|---|---|
| TLS 1.2 alone, with an alert | the relay, or a filter on the way to it, speaks no TLS 1.3, and nothing older is spoken here |
| hangs up or cuts before the keys are agreed, or ends with another alert (new) | the relay, or a filter on the way to it, ended the connection before it was secured |
| nobody there, no network | nothing, as before |

## For the app

- **`Road.not_found(sid) -> bool`**, once `over(sid)` is true: no host ever took this guest's session or said a word. Then the screen must read **"Other device not found"**: the Swift app's words (`Unlock.swift` 437, `FailureText`: `noHub`, `timeout`).
  "Connection lost" is for a session that had been there. This is wrong for every host that is not found, not only for a bad relay.
- **`Road.trouble() -> str`**: the sentence above, "" for none. It is known within about a second while a code is shown (this device's relay), and once a scanned code's dial has failed, up to 25 s (the host's relay). The bell rings
  for it. It holds no address and no key, so it can be written to a log.
- **The released app shows no such sentence anywhere:** its host waits, its guest says "Other device not found", and the library's message goes to the log only. The same here is parity. A line on the screen would be new, with ten languages: for the owner.

## Ran

`refused.py` 26 of 26 (two new cases, statuses as Go's); `road.py` 133 of 133, 18 parts (`told_why` is new); `blood test` 223 of 223; four broken copies caught; the freed-memory probe 0 places, after it had found the address in a
first form of this.

`Tailcat.swift.patch`: `Tailcat.relayMapURL` in `readMap()`, as the Mac compiled it. The three Swift patches apply one after the other at `3f6bfc16`.
