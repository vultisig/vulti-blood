# The iPhone's link after a sleep

2026-12-31. Read and tested on Linux; **not run on an iPhone or a Mac.** Whether it is all of what the owner saw is open (below).

iOS takes the sockets of an app that sleeps (screen off, app left). The simulator does not. Nothing in the app noticed:

- A listening socket whose `accept` fails was kept for ever, and its dead port was announced on (`road/auto.blood`, `road.blood`).
- tailcat's UDP sockets were opened once for a run, so direct paths did not come back.
- A relay's connection that says nothing is believed for 120 s (`RELAY_FOR`), by a clock that stands still in sleep.
- The road was told nothing when the app came to the front: a device is dialled once a minute.

Now: `Road.woke`, called at FOREGROUND, ends and begins the local network anew, has tailcat open new UDP sockets and join its relay anew
(`Net.woke`), tells iroh, and dials each device a second later. Sessions stay; one whose socket is gone ends by itself. A listening socket
that fails with anything but "nobody there", an aborted caller, a signal or too many files is closed with its announcement, and both are
made anew after 200 ms, on every system.

Tests, `blood test road`: 12 of 12 (7 before). Broken copies: without the renewal, without `Net.woke` (the old `network_changed`), without
`anew`: one test red each, the one meant for it.

A host of the local network that refuses, or takes the connection and is silent, does not hold up the other way: the session by a second way
(a stand-in for iroh) is there within 1.5 s of the start, 1 s of which is the head start. That was so before, too.

Not explained by this: a connection that ended after 3 s with both devices awake.
Android has the same `take_in`, and so the renewal; it does not call `woke` when it comes to the front.
