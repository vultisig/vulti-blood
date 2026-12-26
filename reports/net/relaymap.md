# Choosing a relay in Blood (`blood/net/relaymap`)

2026-12-26, Linux x86-64, upstream's Blood 0.0.23. **An experiment: nothing here ships.** Last part of parity stage 1 (`plan.md`). RAN = seen in a run here, READ = read in source.

**Done on loopback.** Blood reads the relay map and picks the nearest region as the apps do (`Tailcat.swift` `relayMs`, `nearestRelay`; `Tailcat.kt` `nearestRelay`; READ): a TLS connection to the first relay of each region, one
request to warm it up, then the better of two `GET /derp/probe`. No socket in the package; the test program has those.

| RAN | |
|---|---|
| `blood test` | 6 of 6; the map is the real one, fetched once on 2026-12-26 (4 regions) |
| Broken copies | 13 of 13 caught (`checks/net/relaymap/broken.txt`); the first run caught 12, a test was added |
| `checks/net/tailcat/choose.sh`, each back end | with Tailscale's relay behind 20 and 3 ms each way: 41 and 7 ms measured, the nearer chosen, also with the two changed about; a relay that is not there and one marked `Avoid` not chosen |

- **The apps measure themselves, because tailcat's own choice needs UDP** (their comment). tailcat's (netcheck, with STUN) is not here; it comes with direct paths if at all.
- A region without a number is left out, as tailcat's server refuses one. A node for STUN alone is left out, as in an address.
- An address does not keep the region's number: tailcat writes 0 and counts from 1 when it reads (READ, and the same here).
- An answer needs a `Content-Length`, at most 64 KiB; Tailscale's relay gives one. A chunked answer would count as none.

**Two public relays** were measured once: `tls.md`.

**Not covered:** name lookup; fetching the map (the caller's, over HTTPS); asking all regions at once, which the apps do; keeping a relay and leaving a slow one, which is the apps' own code. **Speed: not measured.**
It runs once an hour at most and waits for the network, not for the processor.
