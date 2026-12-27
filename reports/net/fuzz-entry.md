# What reads a stranger's bytes in `blood/net`

2026-12-27, for the fuzzing session. All of it takes bytes and gives a result, without sockets or a clock, unless it says so. "Who": who can send it. The rule for each: an error or nothing, never a trap, never without end, never memory without a bound.

| Function | Bytes | Who |
|---|---|---|
| `tcaddr.decode` | an address, from a scanned code or another device | anyone who shows a code |
| `road.pipe.Pipe.step`, `road.way` (needs a socket) | 4 bytes of length, then a frame of at most 1 MiB | anyone on the local network |
| `bonjour.dns.decode`, `bonjour` `Browser.receive`, `Responder.receive` | DNS messages (Linux) | anyone on the local network |
| `nearby_apple`'s `System.next`, over a scripted `Sd` (`system_tests.blood`) | what the system says of others' announcements | anyone on the local network |
| `disco.open` | a boxed message; random bytes stop at its tag, so seal with the test's key to get behind it | anyone who can send UDP |
| `tailcat` `Node.datagram` | UDP: disco, STUN's answers, WireGuard | anyone who can send UDP |
| `tls` `Cert.parse`, `Cert.parse_anchor`, `DerReader`, `record_frame`, `handshake_ready` | certificates and records | whoever answers for the relay |
| `secure` `Channel.receive` | TLS, from the first byte | whoever answers for the relay |
| `derp` `Client.receive` | the relay's frames, inside TLS | the relay |
| `tailcat` `Node.receive` | the same with all behind it | the relay |
| `relaymap.parse`, `relaymap.region_of`, `Fetch.receive`, `Probe.receive` | the relay map's JSON and HTTP | the map's server, the relay |
| `tcp6.parse`, `tcp6` `Stack.receive` | IPv6 and TCP inside the tunnel | a device that has the address |
| `libtailcat`'s `tc_*_new`, `tc_address_parse` | JSON and addresses, from the app | the app; codes, through it |

- C entry points exist for some (`seam.blood`): `vn_tc_dump`, `vn_dns_read`, `vt_parse`, `vd_run`. `blood_last_trap_code()` after each call says whether it trapped (`checks/net/tcaddr/main.go`).
- **Already compared with the original on made and damaged input** (counts in each report): addresses, DNS, TCP headers, DERP. Good seeds come out of those programs. Least looked at so far: `Fetch.receive`, `Probe.receive`, `Pipe.step`, and `Node.datagram` as a whole.
- A finding: to the networking session, with the bytes. Loopback only; nothing damaged goes to a public relay.
