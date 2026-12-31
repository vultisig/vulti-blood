# The iPhone's link after a sleep

2026-12-31. Read and tested on Linux; **not run on an iPhone or a Mac.** Whether it is all of what the owner saw is open (below).

iOS takes the sockets of an app that sleeps (screen off, app left). The simulator does not. Nothing in the app noticed:

- A listening socket whose `accept` fails was kept for ever, and its dead port was announced on (`road/auto.blood`, `road.blood`).
- tailcat's UDP sockets were opened once for a run, so direct paths did not come back.
- A relay's connection that says nothing is believed for 120 s (`RELAY_FOR`), by a clock that stands still in sleep.
- The road was told nothing when the app came to the front: a device is dialled once a minute.

Now: `Road.woke`, called at FOREGROUND, ends and begins the local network anew, has tailcat open new UDP sockets and join its relay anew
(`Net.woke`), tells iroh, and dials each device a second later. Sessions stay; one whose socket is gone ends by itself. A listening socket
that says what only one that is over says (EINVAL, EBADF, ENOTSOCK, ENOTCONN, EPIPE) is closed with its announcement, and both are
made anew after 200 ms, on every system.

Tests, `blood test road`: 14 of 14 (7 before). Broken copies: without the renewal, without `Net.woke` (the old `network_changed`), without
`anew`: one test red each, the one meant for it.

A host of the local network that refuses, or takes the connection and is silent, does not hold up the other way: the session by a second way
(a stand-in for iroh) is there within 1.5 s of the start, 1 s of which is the head start. That was so before, too.

## A code that is waited for, Mac locked (the same day)

Between a locked and an open device only the locked one's connection counts (docs/APP-PROTOCOL.md 2322): the Mac must reach the phone.

| Found by reading | Now |
|---|---|
| The iPhone refused every download but pictures and the Help page, so it never read the relays' map and chose from the copy in the app | it reads the map |
| The device with the higher number waited 3 s in each handshake, also when a person waits; the released app does not (`"now":1`, AutoSync.swift 57 and 2184) | as the released app |
| `hurry` counted for one round of the caller, and was lost while a dial was under way: the next try came up to a minute later | kept until each device was dialled for it |
| A device with an iroh address alone was passed over for a minute if iroh's node was not up at the first round | a second later |
| A road that did not open at launch stayed closed until the next launch | tried at each return to the front |

## The cable that is pulled, and the key that does not sign

A session by an address of the local network got no word when that way went (a cable, a Wi-Fi left): it counted as open for 50 s more, and nobody dialled.
Now, once Bonjour takes the address back, a new connection to it asks whether somebody is there; a refusal is an answer too. Without any in 3 s the session is
over and the device is dialled by every way. The 50 s stay for all else, and nothing on the wire is new. The side that was connected TO does not ask: it lets its
silent link go (5 s without a word) when the other comes anew.

`pair.blood` sent an answer without its signature when the device's key did not sign, and the other side could only call it malformed. Now that try ends with
"This device's key did not sign". That a real key refuses while the screen is locked is likely and was not seen.

A test build writes to stderr what failed: `[vulti] road: <step>: <the system's word or number>, <ms>`. No address, name or key; a test looks for them.

The seconds from the ask to "Show code" by a relay are not measured here.

Android has the same `take_in`, and so the renewal of listeners; it does not call `woke` when it comes to the front.
