# Direct paths: disco, STUN, UDP

2026-12-26. **Unfinished: today every packet still goes through the relay.** An experiment; no cryptographer has read it.

## Done

`blood/net/disco`: Tailscale's disco messages (ping, pong, call-me-maybe) in their NaCl box, by `blood/net/nacl`. Ten packets made by Tailscale's own code at tailcat's version (`tailcat-peer disco`) are opened, and made again to the byte; cut and changed ones are refused. Kinds the app never meets (Tailscale's UDP relays, 4 to 9) are dropped.

`blood/net/tailcat`: each peer has the disco key it named first, as in Go. Pings through the relay are answered, naming 127.3.3.40 and the region as Go does, and sent (`tc_client_disco_ping`). Ran with Go's library both ways (`libtailcat.md`).

## Read in the original, for what follows (magicsock `endpoint.go`, tailcat `tailcat.go`)

| | |
|---|---|
| Own addresses | each local one with the UDP port, and what STUN tells; STUN again every 20 to 26 s while a session was active in the last 45 s |
| Telling the peer | call-me-maybe through the relay: to all peers when one's own addresses change, to a new client after its first hello; before pinging, if what STUN told is older than 27 s, STUN first |
| Trying | on sending without a trusted path: a ping to each address known of the peer, each at most every 5 s; at a call-me-maybe, all at once. A ping from an address not known makes it one |
| Choosing | the first pong; then another only if better: 1 point for each percent quicker, 50 for loopback, 30 for link-local, 20 for a private address, 10 for IPv6, and by more than 1 |
| Trusting | 6.5 s after each pong; a ping every 3 s while something was sent in the last 45 s; without trust, packets go both ways, direct and relay |
| Giving up | a pong not there after 5 s on an untrusted best path: no best path, the relay carries alone |

## Not planned

Port mapping on the router (UPnP, NAT-PMP, PCP), Tailscale's UDP relays, probing the path's size: to be weighed when the first two networks have been tried.
