# What tailcat v0.8.0 speaks on the wire, as the Vulti app uses it

Tags: **RAN** = seen in a run here. **READ** = read in source at the line cited. **INFERRED** = concluded, not shown.
An untagged statement with a citation is READ.

Paths: `tc/` = /opt/net/tailcat/src (commit b9491c13), `ts/` = tailscale.com v1.105.0-pre.0.20261118173401-6a92f86aceb2,
`wg/` = tailscale/wireguard-go v0.0.0-20261117232807-a1800e9c5305, `gv/` = gvisor v0.0.0-20261117040555-0303b2605d5e/pkg/tcpip.
Links to all are in /opt/net/tailcat. `peer/` = checks/net/tailcat-peer (the test program written for this).

In one line: address (CBOR) → DERP over TLS (or WebSocket) → "meow" hello → WireGuard with a pre-shared key → IPv6 → TCP to
port 47823 or 47824. STUN and disco only add the direct path.

## 1. The C API the app calls

Header `tc/cmd/libtailcat/tailcat.h`; behaviour in `tc/internal/capi/api.go`. Every call returns a status (0 OK, 1 argument,
2 closed, 3 timeout, 4 cancelled, 5 failure, 6 EOF) and an optional error string to release with `tc_free`.

| Call | Meaning | api.go |
|---|---|---|
| `tc_abi_version` | 1 | 23 |
| `tc_key_generate` | JSON `private_key` (`privkey:`hex), `public_key` (`nodekey:`hex), `preshared_key` (`psk:`hex). Local | 602 |
| `tc_server_new` | JSON `key`, `preshared_key`, `region`, `region_id`, `derp_map_url`, `allowed_clients`, `udp_idle_timeout`. An unknown field is refused (202). Starts nothing | 242 |
| `tc_server_start` | No `region`: fetches the DERP map and picks one (tc/tailcat.go:671). Then connects to the relay | 321 |
| `tc_server_listen` | Listens on an inner port (47823, 47824); starts the server if needed | 331 |
| `tc_listener_accept` | Next connection; belongs to the server, not the listener | 364 |
| `tc_client_new` | JSON `address`, optional `key`, `derp_map_url`. Refuses an address without `k`. The app gives no `key`: a new identity per client | 226 |
| `tc_client_dial` | First use: relay, meow (at most 10 s, tc/tailcat.go:2327), WireGuard, inner TCP SYN | 287 |
| `tc_conn_read`, `_write`, `_close_write` | Byte stream; short reads and writes; close_write is a FIN | 401, 427, 441 |
| `tc_client_disco_ping` | JSON `latency`, `endpoint` (direct) or `derp_region_*` (relay). Also starts the direct path | 527 |
| `tc_info` | Server: `address`, `local_address`, `public_key` | 485 |
| `tc_address_parse` | Public parts and `regions`; never the pre-shared key | 576 |
| `tc_token_new`, `_cancel`, `tc_close`, `tc_free` | Deadline, cancel, release | registry.go |

The server config has no "hybrid" field, so **an app's server always uses the classic handshake** (section 3.4).

## 2. The address

`"tc"` + base64url without padding of one CBOR map (tc/tailcat.go:1108-1150; types tc/wire.go:28-70). Keys are one-letter text strings.

| Key | In | Type | Meaning |
|---|---|---|---|
| `p` | top | bytes 32 | Server node public key (X25519), used by WireGuard and DERP |
| `k` | top | bytes 32 | Server disco public key; a client refuses an address without it (tailcat.go:2123) |
| `q` | top | bytes 32 | WireGuard pre-shared key. **Secret** (16 bytes when `y`) |
| `y` | top | bool | Hybrid ML-KEM handshake; absent in app addresses |
| `r` | top | array of region | The relay, in full; the app's server always writes one |
| `i` | top, region, node | uint | Region number. Top: only when `r` is absent (needs the map). Region and node: left out by the encoder |
| `c`, `m` | region | text | Code, name; left out by the encoder |
| `N` | region | array of node | Relay nodes; STUN-only ones are dropped (wire.go:88) |
| `n` | node | text | Name; left out when `h` is there |
| `h` | node | text | Host name (SNI, HTTP Host, certificate) |
| `t` | node | text | Certificate name if other than `h`, or `sha256-raw:`hex pin (ts/derp/derphttp/derphttp_client.go:745) |
| `4`, `6` | node | text | IP address as text; `none` turns the family off; absent = DNS |
| `s`, `d` | node | int | STUN port (0 = 3478, -1 = none), DERP port (0 = 443) |
| `x` | node | bool | Do not verify the relay's certificate |

- **Order.** Declaration order of the Go structs: top `p k q y r i`, region `i c m N`, node `n i h t 4 6 s d x` (RAN: `vectors`, all present fields came in
  that order). It is not sorted CBOR. The parser accepts any order (INFERRED from the by-name lookup, cbor decode.go); write this one to get tailcat's own bytes.
- **Decoding** (tailcat.go:1192-1291; RAN `vectors`): missing region numbers become 1, 2...; node name becomes `h`; region code becomes the number.
- **Unknown keys are skipped**, whatever their value or key type: `vn` last, a nested map, an integer key all parse (RAN).
- Duplicate key: the first one wins (RAN for `p`; the library calls it unspecified, cbor decode.go:309).
- A key that matches only without regard to case is taken as the field (cbor decode.go:476-479, READ). So a future extra key must not be a one-letter one. `vn` is safe.
- Refused (RAN): a byte after the map, `=` padding, `+` or `/`, a wrong `q` length. Accepted (RAN): a line break inside the text; an empty map (all-zero keys).

Made-up example (published test keys: private key 0x11 repeated, pre-shared key 0x22 repeated; relay `derp7a.example`):

```
tcpGFwWCB7TpCbvn_-RMRloiADfWCO41iX0x75cvB_dIkssPc_E2FrWCAvyn8NlZs9VXNL-Liu_GJpsXFAI7Ev2Tws42VIfpENK2FxWCAiIiIiIiIiIiIiIiIiIiIi
IiIiIiIiIiIiIiIiIiIiImFygaFhToGjYWhuZGVycDdhLmV4YW1wbGVhNGkxOTIuMC4yLjdhNmsyMDAxOmRiODo6Nw        (one line)
a4                                map, 4 pairs            (Vulti's vn makes it a5)
 61 70  58 20 7b4e909b...f73f13   "p": 32 bytes
 61 6b  58 20 2fca7f0d...910d2b   "k": 32 bytes = X25519 public of HMAC-SHA256(p's private key, label)
 61 71  58 20 2222...22           "q": 32 bytes
 61 72  81 a1 61 4e 81 a3         "r": [ {"N": [ {3 pairs
    61 68 6e "derp7a.example"        "h"
    61 34 69 "192.0.2.7"             "4"
    61 36 6b "2001:db8::7"           "6"
[62 76 6e  ..  "vn..."            Vulti: "vn": text, last]
```
All vectors: `tailcat-peer vectors`. They hold test keys only.

## 3. The layers on the wire

### 3.1 DERP (relay)

- TCP to `4`/`6`/DNS, port `d` or 443; TLS, SNI = `h`; then `GET /derp HTTP/1.1`, `Connection: Upgrade`, `Upgrade: DERP`; answer 101
  (derphttp_client.go:584; ts/derp/derpserver/handler.go:65; RAN). Optional and skippable: `Ideal-Node`, and "fast start" (server key
  read from a TLS 1.3 meta certificate `derpkey<hex>`, header `Derp-Fast-Start: 1`, no HTTP answer; client.go:609, 1269).
- WebSocket (subprotocol `derp`, binary messages carrying the same byte stream) only after the plain upgrade was refused (client.go:387). RAN: worked with a relay that refuses `Upgrade: DERP`. Not needed.
- Frame: type (1), length (4, big-endian), body (ts/derp/derp.go:35-49). Packet at most 64 KiB (derp.go:28).

| Type | Body | Needed |
|---|---|---|
| 0x01 server key | `DERP🔑` (8) + server public key (32); may grow | read |
| 0x02 client info | own node public key (32) + nonce (24) + NaCl box(JSON) | write |
| 0x03 server info | nonce + box(JSON `{"version":2}`, optional `TokenBucketBytesPerSecond`, `...Burst`) | read or skip |
| 0x04 send | destination key (32) + packet | write |
| 0x05 receive | source key (32) + packet | read |
| 0x06 keep alive | empty, about every 60 s; no traffic for 120 s = dead (derp_client.go:587) | read |
| 0x07 preferred | 0x01; statistics only | no |
| 0x08 peer gone | key + reason | skip |
| 0x12 ping, 0x13 pong | 8 bytes echoed; only if we claim `CanAckPings` | small |
| 0x14 health, 0x15 restarting | text; 2 x u32 ms | skip |
| 0x09, 0x0a, 0x10, 0x11 | mesh only | no |

- The box: X25519 + XSalsa20-Poly1305, our **node** private key to the server key, random nonce in front (derp_client.go:255; ts/types/key/node.go:136).
  JSON `{"version":2,"CanAckPings":true,"AppName":"tailcat-client"}` (or `tailcat-server`; tailcat.go:2016). RAN: 131 bytes from tailcat, and 105 without a name was accepted. Skip unknown frame types.
- The relay queues only 32 packets a client and drops the rest (derpserver.go:89): the inner TCP must retransmit.

### 3.2 "meow": how the server learns a client

Raw DERP packets, tailcat's own (tc/disco.go), no encryption or MAC of their own:

- client → server, 69 bytes: `meow` 01 + client node public key (32) + client disco public key (32), again every second until answered (tailcat.go:2326). The server takes the node key from the DERP frame's source and ignores the one in the packet (tailcat.go:716).
- server → client, 5 bytes: `meow` 02, sent once the client is a peer.
- Without this the server drops the client's WireGuard (peerConfig knows only `clients`, tailcat.go:1537). With no allowlist **any** key is admitted (tailcat.go:1817). What keeps strangers out of the tunnel is the pre-shared key.

### 3.3 Disco and STUN (direct path only)

- Disco packet: `TS💬` (54 53 f0 9f 92 ac) + sender disco public key (32) + nonce (24) + NaCl box, by UDP or DERP (ts/disco/disco.go:35; magicsock.go:2077).
  Disco private key = clamp(HMAC-SHA256(key = node private key, "github.com/tailscale/tailcat disco key v1")) (tailcat.go:2741). Any key works for a client, which announces its own.
- Inside: type, version 0, body. Ping 01: transaction id (12) + node public key (32) + zero padding. Pong 02: id (12) + the address seen (16, v4-mapped) + port (2, BE).
  CallMeMaybe 03: n x (16 + 2) endpoints, by DERP only. Types 04-09 are Tailscale's UDP relays: ignore. RAN sizes: ping 46, pong 32, call-me-maybe 20 for one endpoint.
- Flow: each side sends CallMeMaybe with its endpoints after the meow (tailcat.go:1661); the other pings them; a pong makes the address "best" (ts/wgengine/magicsock/endpoint.go:1952). It is trusted 6.5 s, pinged every 3 s while there is traffic (magicsock.go:4299-4303); untrusted = send both ways (endpoint.go:635).
- On UDP the same socket carries STUN, disco (by magic) and bare WireGuard packets. No framing.
- STUN: RFC 5389 binding request with SOFTWARE `tailnode` and FINGERPRINT last (Tailscale's server insists; ts/net/stun/stun.go), read XOR-MAPPED-ADDRESS. Only to learn one's public endpoint.

### 3.4 WireGuard

- Standard `Noise_IKpsk2_25519_ChaChaPoly_BLAKE2s`, prologue `WireGuard v1 zx2c4 Jason@zx2c4.com` (wg/device/noise-protocol.go:52). RAN over the relay: type 1 of 148 bytes, type 2 of 92, type 4, keepalive 32.
  Static keys = node keys; pre-shared key = `q`, mixed in as in the paper (KDF3, before the response's empty AEAD; noise-protocol.go:677). mac1 required, mac2 and cookies only under load. Timers standard (constants.go).
- Deviations, **none for the app's addresses**:
  - With `y`: `Noise_IKhfs+psk2_25519+MLKEM768_...`, longer messages, and the top bit of the type word marks a retry (noise-protocol.go:53, 85; send.go:201 sets it only with a KEM). Refuse such an address.
  - Tailscale proper sends a TSMP message (IP protocol 99) with its disco key after each handshake; tailcat does not (the hook is set only in ts/ipn/ipnlocal/local.go:662). RAN: no such inner packet. `tc_client_disco_ping` does send a TSMP ping (`p` + 8 bytes); ignoring it is fine. Drop unknown inner protocols.
- Allowed IPs: the server accepts from a client only its own inner address (tailcat.go:1859).

### 3.5 Inner IP and TCP

- IPv6 only. Address = `fd7a:115c:a1e0` + first 10 bytes of the node public key (tailcat.go:1941; RAN both ways). No DNS, ICMP, neighbour discovery or extension headers needed.
- MTU 1280 (ts/net/tstun/mtu.go:79): largest WireGuard packet 1312 (RAN), plus 28 or 48 on UDP.
- TCP is gVisor's: CUBIC, RACK off (ts/wgengine/netstack/netstack.go:407), SACK on, 8 MiB receive maximum, TIME-WAIT 5 s (tailcat.go:1966). The real client's SYN (RAN):
  `02 04 04c4` MSS 1220, `04 02` SACK permitted, `08 0a` timestamps, `01 03 03 08` window scale 8; window 24320, hop limit 64.
  The server uses only what the client offered: to a SYN with MSS alone, or no option at all, it answered MSS alone (RAN).
- Ports 47823 and 47824 are plain TCP ports there. The server's `Listen` takes the connection (tailcat.go:743); a port without listener gets RST. No bytes are added: the Vulti frames start at once.

## 4. Per layer: spec, need, primitives

| Layer | Spec | Relayed only | Direct on loopback | Primitives |
|---|---|---|---|---|
| Address | tc/wire.go; RFC 8949, 4648 | yes | yes | none |
| TLS + HTTP upgrade | RFC 8446, 9112 | yes (real relays); plain HTTP in tests | yes | TLS 1.3 client, web certificates or SHA-256 pin |
| DERP | ts/derp/derp.go is the spec | yes | yes: tailcat's server learns clients only by DERP | X25519, HSalsa20, XSalsa20-Poly1305 |
| meow | tc/disco.go | yes | yes | none |
| WireGuard | whitepaper | yes | yes | X25519, BLAKE2s (hash, keyed 128, HMAC, HKDF), ChaCha20-Poly1305, XChaCha20-Poly1305 (cookies), TAI64N |
| IPv6 + TCP | RFC 8200, 9293, 6298, 5681 | yes | yes | checksum |
| Disco | ts/disco/disco.go | no | yes | the same NaCl box, HMAC-SHA256 only for a stable server key |
| STUN | RFC 5389 | no | no (local addresses are enough) | CRC-32 |
| WebSocket, hybrid, UDP relays, TSMP, portmapping | | no | no | |

**RAN proof of the smallest set:** `miniclient` has DERP, meow, WireGuard (wireguard-go itself) and 150 lines of hand-made IPv6+TCP;
no disco, no STUN, no UDP socket. The real server echoed 1 MiB to it. `miniserver` did the reverse up to the real client's SYN.

**How much TCP is unavoidable** (INFERRED). Needed: one fixed IPv6 header; both checksums' pseudo-header; active and passive open;
MSS; sequence arithmetic; ACKs; window respect and window update with zero-window probe; retransmission with backoff (RFC 6298) and
fast retransmit; a congestion window (NewReno); FIN both ways, half-close, RST, short TIME-WAIT; answer to keepalive probes (2 h idle).
Should have: window scale (else 64 KiB a round trip), reassembly of out-of-order segments. Not needed: SACK, timestamps, CUBIC, UDP,
ICMP, routing, fragments, IPv4. Guess: 1200 to 2000 lines, the largest new piece here. `miniclient`'s one-segment-at-a-time version only
shows the format is right; it has no loss recovery worth the name and is slow over a real round trip.

## 5. Security

| Key | Authenticates |
|---|---|
| Node key (static) | The device to the relay (NaCl box) **and** to the peer (WireGuard). One key, two protocols |
| `q` pre-shared | That the client was given the address. Also guards recorded traffic against a later quantum attack |
| Disco key | Path messages only. A forged one can waste or misdirect a path, not read or forge data |
| Relay's TLS certificate and DERP key | The relay to the client; end-to-end secrecy does not rest on it |

A relay sees: both node public keys, both IP addresses, app name, times and sizes, which packets are handshakes, disco public keys,
and the client's disco key in the meow. Not: the endpoints in CallMeMaybe, the pre-shared key, any inner byte (RAN: the tap in `relay.go` classifies from clear bytes alone).
It can drop, delay, replay (WireGuard refuses replays), and forge a meow from any key.

What Blood must do: take the X25519 all-zero result as an error in WireGuard; compare MACs in constant time; keep a replay window; treat
everything in an address as hostile (it comes from a scan); never log an address.

**For the owner** (nothing changed):

1. **A server gives its endpoints to anyone who knows its node public key, without the pre-shared key.** RAN (`stranger`): a fresh key said meow and got the server's UDP endpoints in a CallMeMaybe it could open. Those are the device's LAN and public addresses. Who knows `p`: the relay's operator, everyone who ever saw the address. The relay sees the public address anyway; the LAN ones are new to it. Cause: tailcat.go:1817-1875 answers before WireGuard proves anything.
2. **Clients are never forgotten.** RAN: 50 keys that said meow and left stayed as 50 peers, and the first was sent 44 further CallMeMaybes: each newcomer makes the server write to all (tailcat.go:1661-1700). INFERRED: memory and traffic grow with every stranger, and also with every dial by an app, since the app gives each client a new key. A server that stays up (Apple, the agent) sheds them only by a restart.
3. An address can say `x`, "do not check the relay's certificate" (derphttp_client.go:740), and name any host and port to connect to. Whoever writes the address picks the relay already, so the harm is small; Blood should refuse `x` outside tests.
4. An address with no or a zero `p` passes the parser and the C API and then dials for its whole time (RAN `hostile`, 6 cases: no panic, all time out). Blood should refuse it at once.
5. The first meow for a key fixes its disco key until a restart (tailcat.go:1821). A hostile relay could plant a wrong one: no direct path. It can drop packets anyway.
6. APP-PROTOCOL.md's "never a frame" about the relay holds. It could add that the relay can learn a device's LAN addresses (1).

## 6. Order to build, each with a test against the real Go code

| # | Layer | Test |
|---|---|---|
| 1 | Address codec | `vectors` for decode; ours through `parse`. **The smallest that stands alone**: no network, no crypto |
| 2 | NaCl box (HSalsa20, XSalsa20-Poly1305) | client info box opened by the real DERP server in 3 |
| 3 | DERP client, plain HTTP | `serve`: its `derp_plain_port`. Two of our clients exchange packets through the real relay |
| 4 | meow | 3 + `meow` 01 to the real server, expect 02 |
| 5 | WireGuard, initiator then responder | handshake with the real server; its answer to our first data packet proves the keys and `q` |
| 6 | IPv6 + TCP, client then listener | echo on 47823, 1 MiB; then add loss in a proxy; then the real `dial` to our server |
| 7 | TLS under DERP | `derp_tls_port`; then WebSocket if ever wanted |
| 8 | Disco, then STUN | `serve` and see bulk data leave the relay (`-plain` counts frames) |

Layers 1 to 6 give the relayed transport on loopback; 7 is needed for any real relay; 8 is speed.
`miniclient` in Go is the reference for 3 to 6 and can replace any one of our layers while testing the next.

## 7. What was run

Setup: Go 1.27.5 (go.mod wants 1.27.4), Linux amd64. The 44 module archives fetched all match tailcat's go.sum (each `.ziphash` looked up);
from proxy.golang.org only. `GOSUMDB=off` so that sum.golang.org is not asked; with `-mod=readonly` a module missing from go.sum is an error, not a download.
Built with tailcat's own `build-tags.txt`, as Vulti does. Commands: `peer/README.md` and `peer/run-all.sh`. Logs: /opt/net/tailcat/run.

| Run | Result |
|---|---|
| `selftest` (TLS relay) | 1 MiB each way on 47823, 1000 bytes on 47824, 1 MiB again: SHA-256 equal; path became direct on 127.0.0.1 |
| `selftest -plain` | same; the relay carried meow, disco and no WireGuard packet at all |
| `selftest -plain -relayed` | same, all by relay (thousands of type 4 frames), direct never |
| `selftest -refuse-derp -relayed` | same, over WebSocket |
| `miniclient`, `miniclient -mss 0 -size 20000`, `miniserver`, `stranger`, 6 x `hostile` | sections 3 to 5 |
| `serve` + `dial` (two processes) + `capi_test.py` | the real `libtailcat.so`, called as the app calls it: 1 MiB each way equal |

First dial took 16 ms to 1.0 s: when the first meow is lost, the next goes a second later.

**Nothing left loopback.** Every run was in its own network namespace whose only interface is `lo` (`loopback.sh`), and the program refuses to start where
another exists (RAN: it refused in the normal one). There `connect` to 192.0.2.1 gives "Network is unreachable", and /proc/net/route has 0 lines after each run.
strace (connect, sendto, sendmsg, sendmmsg, bind) over all but the hostile runs: every IP destination shown is 127.0.0.1; binds are 127.0.0.1 and 0.0.0.0
(magicsock's UDP socket); the rest is netlink. strace printed `sendmmsg` lists as `[...]`, so for those the namespace is the evidence.

What would go outside otherwise (READ), and how it is kept off:

- `https://tailcat.dev/derpmap.json` (tailcat.go:107): only without a region (671). The peer always gives one, and region picking then never runs.
- STUN, HTTPS and ICMP probes: only to nodes of the given region.
- UPnP/NAT-PMP/PCP: the package that registers it is not linked (magicsock.go:709), and the tag omits it.
- AWS metadata address (ts/util/cloudinfo): omitted by tag; **built without the tags it is compiled in**, and used only on AWS.
- Captive portal check, log upload, update check, control server: omitted or never started (tailcat makes no LocalBackend).
- `HTTPS_PROXY` is honoured for the relay (tc/useproxy.go); the peer removes it.
- The repository's own tests were not run.

Not covered: real relays and their certificates, NAT, loss, IPv6 outside, Android/iOS builds, WireGuard rekey after 120 s, a run longer than seconds.
Whether tailcat's public relays accept a client with another or no `AppName` is unknown (the server can refuse names, derpserver.go:1804).
