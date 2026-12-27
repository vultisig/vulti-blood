# What iroh 1.7.0 speaks on the wire, as vulti-net uses it

**History: iroh is out since 2026-12-27 (`without-iroh.md`). Its test peer, `checks/net/iroh`, is gone.**

Source reading only. Nothing was run, no packet was captured.

- **[R]** = read in the source at the place cited. **[I]** = inferred from what was read. **[?]** = not known.
- Untagged statements with a citation are [R].
- Paths are short for `~/.cargo/registry/src/index.crates.io-1949cf8c6b5b557f/<crate>-1.7.0/src/...`:
  `iroh/`, `base/` (iroh-base), `relay/` (iroh-relay), `np/` (noq-proto, n0's fork of quinn-proto), `rustls/` (0.23.48, `src/`).
- `vn/` = /home/user/vultisig/vulti/crates/vulti-net.

## 0. What vulti-net does

- `presets::Minimal`, `RelayMode::Default`, ALPNs `vulti/qr/1` and `vulti/sync/1` (vn/src/lib.rs:117-120, constants near the top). Everything else in the QUIC config is iroh's default.
- Address text is `vn` + 64 lowercase hex + `,` + relay URL. `parse_address` keeps the **id and the relay URL only, no IP address**. So the app always starts through a relay; a direct path only comes from hole punching later (section 4).
- `relay_only` calls `clear_ip_transports()` (lib.rs:121-123).
- After connect the dialer opens one bidirectional stream and sends byte `0x56`. The acceptor reads that byte before handing the connection on, all within 15 s, else drops it (`accept_loop`). That is vulti's rule, not iroh's.
- 0-RTT is never sent: the app calls plain `connect()`, not `into_0rtt()`.

## 1. TLS

| Item | Value | Where |
|---|---|---|
| Version | TLS 1.3 only | iroh/tls/verifier.rs:18 |
| Certificate | Raw public key (RFC 7250), Ed25519, both sides | iroh/tls.rs:1-6, tls/resolver.rs, `requires_raw_public_keys` = true |
| Extensions | `client_certificate_type` 0x0013, `server_certificate_type` 0x0014, each offered as the list {0x02} | rustls/msgs/enums.rs:125-126, client/hs.rs:351-363, enums.rs:622 |
| Certificate body | One entry holding the 44-byte SPKI; no intermediates (rejected) | tls/verifier.rs:50-54, 131-135 |
| Signature | `ed25519` 0x0807 only, `verify_strict` | verifier.rs:20-24; base/key.rs:134-138 |
| Client auth | Mandatory (`offer_client_auth` true, mandatory defaults to it) | verifier.rs:121; rustls/verify.rs:170; server/tls13.rs:1144 |
| SNI | **Not sent.** `enable_sni = false` | iroh/tls.rs:91-94 |
| ALPN | Required on both sides; no match = alert 120 (QUIC error 0x178) | rustls/server/hs.rs:98-140, client/hs.rs:629-640; iroh/endpoint/connection.rs:371 |

**SPKI bytes** (alg id bytes read from rustls-pki-types `alg-ed25519.der` = `06 03 2b 65 70`; the wrapper is standard DER, [I]):
`30 2a 30 05 06 03 2b 65 70 03 21 00` ‖ 32-byte public key.

**Certificate-type negotiation is strict.** An iroh server refuses a client that does not offer RawPublicKey in *both* lists (alert handshake_failure, rustls/server/hs.rs:263-300). An iroh client refuses a server that does not answer RawPublicKey (client/hs.rs:1084-1097). An X.509-only peer cannot connect.

**Name.** `<base32-dnssec(id)>.iroh.invalid` exists only locally, for the expected-id check and the ticket cache. Versions up to 1.0.3 sent it as SNI (iroh/tls/name.rs:3-5). A Blood server must not need SNI; a Blood client may omit it.

**What authenticates the endpoint id.** Dialer: the server's SPKI must equal the SPKI built from the dialed id, byte for byte (verifier.rs:56-72), and CertificateVerify proves possession. Acceptor: any key is accepted; the id is read from the client certificate afterwards (connection.rs:383-413). QUIC address, SNI and relay play no part.

**Cipher suites**, offer order: AES_256_GCM_SHA384 (0x1302), AES_128_GCM_SHA256 (0x1301), CHACHA20_POLY1305_SHA256 (0x1303) (rustls/crypto/ring/mod.rs:73-77). The server follows the **client's** order (server/hs.rs:629-641; `ignore_client_order` defaults to false, server/builder.rs:110). So one suite is enough for a Blood client, and a Blood server may choose any one of the three. AES-128-GCM-SHA256 is needed anyway for QUIC Initial packets.

**Key exchange.**
- Provider order: X25519MLKEM768, then ring's list: secp384r1, x25519, secp256r1 (relay/tls.rs:242-247; rustls/crypto/ring/mod.rs:181-182).
- ClientHello carries **two shares**: X25519MLKEM768 (1216 bytes = 1184 ML-KEM encapsulation key ‖ 32 X25519) and a plain X25519 share, which is the hybrid's own X25519 half (client/hs.rs:289-314; np/crypto/rustls/x25519mlkem768.rs:34-38, 97-99). Server share is 1120 bytes = 1088 ciphertext ‖ 32. Secret = ML-KEM secret ‖ X25519 secret (:128-130).
- **ML-KEM is not mandatory.** As server, iroh takes the first group in the *client's* `supported_groups` that it also knows (server/hs.rs:564-585, 646-657); a client offering only x25519 works. As client, it accepts a ServerHello that picks the x25519 share (client/tls13.rs:253-280). Neither needs a HelloRetryRequest. If a client lists a group first without a share for it, iroh answers with HelloRetryRequest (server/tls13.rs:221-245), so a Blood client should list first the group it sends a share for.
- Omitting ML-KEM loses post-quantum secrecy of the transport. It is a security choice, not an interop one.
- After a first connection the client remembers the group the server used and leads with it next time (client/tls13.rs:311-324, 1443). A returning iroh client may therefore send only an x25519 share [I].

**Tickets / 0-RTT.** iroh servers keep 256 stateful sessions and send 2 tickets by default (rustls/server/builder.rs:113, 123) with `max_early_data_size` = 0xffffffff (iroh/tls.rs:125); clients store up to 256 tickets (tls.rs:35). A Blood client may ignore NewSessionTicket but must accept CRYPTO frames in 1-RTT packets. A Blood server may send none.

**The ClientHello does not fit one 1200-byte datagram** (1216 + 32 bytes of shares alone) [I]. A Blood server must reassemble CRYPTO across several Initial packets. Extensions come in random order (rustls/msgs/handshake.rs:1068-1090).

## 2. QUIC

**Versions.** Client sends v1 (np/config/mod.rs:575). Server also accepts drafts 29-34 (np/lib.rs:229-237). Implement v1 only.

### Transport parameters sent

From np/transport_parameters.rs:160-203, 692-735, with np/config/transport.rs:577-635 and iroh/endpoint/quic.rs:154-164. Written in random order; integer parameters at their RFC default are omitted (:431).

| Id | Name | iroh value |
|---|---|---|
| 0x01 | max_idle_timeout | 30000 ms |
| 0x03 | max_udp_payload_size | 1472 |
| 0x04 | initial_max_data | 2^62-1 |
| 0x05 / 0x06 / 0x07 | stream data (bidi local / remote / uni) | 1 250 000 each |
| 0x08 / 0x09 | max streams bidi / uni | 100 / 100 |
| 0x0e | active_connection_id_limit | 5 |
| 0x0f | initial_source_connection_id | 8-byte CID |
| 0x00, 0x10, 0x02 | original dst CID, retry CID, reset token | server only, as RFC 9000 |
| 0x20 | max_datagram_frame_size (RFC 9221) | 65535 |
| 0xff04de1b | min_ack_delay (ACK frequency draft) | 1000 µs |
| **0x3e** | initial_max_path_id (QUIC multipath draft) | **7** (8 paths, minus 1) |
| **0x3d7f91120401** | n0 NAT traversal; **one raw byte**, not a varint; 0 is illegal | **32** |
| 0x9f81a176 | observed address role: 0 send, 1 receive, 2 both | **not sent** on iroh connections (role defaults to off); used on QAD only |
| 31·N+27 | grease, 0-15 random bytes | always; ignore |

`grease_quic_bit` (0x2ab2) is **off**: iroh drops packets with the fixed bit clear (iroh/socket.rs:1018-1023). Blood must always set it.

### Which are required of a peer

Decided in `handle_peer_params` / `set_peer_params`, np/connection/mod.rs:6724-6822:

1. **Required** (RFC 9000): `initial_source_connection_id`, and from a server `original_destination_connection_id` (and the retry CID after a Retry). Missing or wrong = TRANSPORT_PARAMETER_ERROR "CID authentication failure" (:6731-6739). The connection fails.
2. **Multipath: optional.** Enabled only if both sides sent 0x3e (:6775-6786, 2922-2926). Absent = plain QUIC, no error.
3. **n0 NAT traversal: optional.** Enabled only if both sent it *and* multipath is on (:6788-6808). Otherwise a debug line.
4. **Observed address, datagrams, min_ack_delay: optional** (:6813-6819; unknown ids skipped, transport_parameters.rs:475-479).

**Does connect() or accept fail without 2-4? No, by the code read.**
- `connect()` = noq handshake, then `conn_from_noq_conn` (connection.rs:317-373). Its error cases are: no or bad peer key, no ALPN, connection already closed, internal actor stopped, local hook. None look at transport parameters.
- `handle_msg_add_connection` (remote_state.rs:387-452) then calls multipath and NAT functions whose failures are only logged: `warn!("failed to get local nat candidates")` (:1126-1129), `warn!("set_status failed")` (:1034), `warn!("failed to get nat candidate addresses")` (:536-539), `warn!("Opening path failed")` (:1091).
- Supporting evidence: iroh's own socket tests connect with a noq `TransportConfig::default()`, which has multipath and NAT traversal off, plus `server_handshake_migration(true)` (iroh/socket.rs:2649-2658; defaults np/config/transport.rs:623-629). They exercise the noq layer, not `Endpoint::connect`.
- No test was found that does it through `Endpoint::connect`. **This is the first thing to prove by experiment.**

**Cost of omitting multipath + NAT traversal:** the connection stays on the path it was established on. Started through a relay, it stays relayed for life.

**All or nothing.** If Blood sends 0x3e, it must implement multipath: iroh then acknowledges 1-RTT packets with PATH_ACK, not ACK (mod.rs:6694-6701), issues PATH_NEW_CONNECTION_ID for other paths, and uses the path id in the AEAD nonce. Zero-length CIDs become a PROTOCOL_VIOLATION (:6740-6744). If Blood does not send it, receiving any of those frames from iroh would be a bug, and sending one *to* iroh is a PROTOCOL_VIOLATION (:5067-5071, 5408-5525).

Multipath nonce: 32-bit big-endian path id ‖ 64-bit big-endian packet number, XOR the 12-byte IV (rustls/crypto/cipher.rs:225-242). For path 0 this equals RFC 9001. The code cites multipath drafts 14, 17 and 21 in comments; which one the wire format matches exactly is [?].

### Non-standard frames

np/frame.rs:93-137, layouts :2109-2495. Types are QUIC varints; addresses are 4 or 16 raw bytes; ports are big-endian u16.

| Type | Frame | Body |
|---|---|---|
| 0x1f / 0xaf | IMMEDIATE_ACK / ACK_FREQUENCY | sent only if the peer sent min_ack_delay |
| 0x3e / 0x3f | PATH_ACK / with ECN | path id, then as ACK |
| 0x3e75 | PATH_ABANDON | path id, error code |
| 0x3e76 / 0x3e77 | PATH_STATUS_BACKUP / AVAILABLE | path id, sequence |
| 0x3e78 / 0x3e79 | PATH_NEW_ / RETIRE_CONNECTION_ID | path id, then as RFC 9000 |
| 0x3e7a / 0x3e7b / 0x3e7c | MAX_PATH_ID / PATHS_BLOCKED / PATH_CIDS_BLOCKED | path id (last one also a sequence) |
| 0x3d7f90 / 0x3d7f91 | ADD_ADDRESS v4 / v6 (server to client) | sequence, ip, port |
| 0x3d7f92 / 0x3d7f93 | REACH_OUT v4 / v6 (client to server) | round, ip, port |
| 0x3d7f94 | REMOVE_ADDRESS (server to client) | sequence |
| 0x9f81a6 / 0x9f81a7 | OBSERVED_ADDRESS v4 / v6 | sequence, ip, port |

### Behaviour a plain peer will still meet

- **Keep-alive:** iroh sends PING after 5 s idle (socket.rs:109, quic.rs:157). Connection idle timeout is the smaller of the two sides', 30 s from iroh. The 15 s per-path idle timer only runs with multipath (np mod.rs:912-918).
- **Early key update, required:** iroh starts a 1-RTT key update after a random 10-999 packets (np/connection/packet_crypto.rs:166, 485-490). Blood must follow the key phase bit or long transfers will break.
- **MTU:** starts at 1200; discovery up to 1452, every 600 s (transport.rs:599-601, 918-926). Probes are ordinary packets; losing them is harmless.
- **ACK frequency:** `ack_frequency_config` is None (:603), so iroh requests nothing. If Blood omits min_ack_delay it gets neither frame (mod.rs:1105, 1599, 5099, 5931).
- **Datagrams:** advertised by iroh, unused by vulti-net.
- **Retry / tokens:** iroh sends Retry only if the application calls `incoming.retry()`; vulti-net does not. As client it follows a Retry (mod.rs:4655-4735). NEW_TOKEN count is 0 because the `bloom` feature is off (config/mod.rs:528; no `fastbloom` in the lock file). A Blood client may skip Retry for this app; RFC 9000 clients must support it.
- **CIDs:** iroh's are 8 bytes (3 random + 5 of a private keyed hash; no meaning to a peer, np/cid_generator.rs:97-170). The client's first destination CID is 20 random bytes (config/mod.rs:572-574). iroh rejects an initial DCID under 8 bytes (endpoint.rs:715). Initial datagrams under 1200 bytes are ignored (:450).
- **Same Initial on every known address, not RFC 9000:** until a path is selected the dialer sends each packet to *all* addresses it knows for the peer, IPs and relay (remote_state.rs:805-845). It lets the server's replies come from a different address, until the first authenticated Handshake packet (transport.rs:493-510; mod.rs:3857-3865, 4386-4412). A Blood server must treat copies with the same DCID as one connection.

## 3. Relay protocol

One WebSocket per client. The relay forwards by endpoint id and sees only QUIC ciphertext.

### Upgrade request

relay/client.rs:325-448; bytes built in tokio-websockets 0.13.3 `src/client.rs` `build_request`:

```
GET /relay HTTP/1.1            (path "relay" joined to the relay URL; prefixes kept)
Host: <host[:port]>
Upgrade: websocket
Connection: Upgrade
Sec-WebSocket-Key: <base64 16 bytes>
Sec-WebSocket-Version: 13
sec-websocket-protocol: iroh-relay-v3, iroh-relay-v2, iroh-relay-v1
x-iroh-relay-client-auth-v1: <only over TLS; optional, see below>
authorization: Bearer <token>  (only if a token is configured; vulti-net has none)
```

- `https`/`wss` = TLS, web PKI with embedded Mozilla roots by default (relay/tls.rs:56-62); anything `http`/`ws` = **plain TCP** (client.rs:343-348).
- The server picks the newest version both support and returns it in the 101 (server/http_server.rs:1080-1086, 893-904). No subprotocol = 400; no common version = 426 (:824-829, 1015-1022).
- v3 is offered only by servers configured with their public URLs (:705, 1073-1076). Which version n0's production relays pick is [?]. Offering only `iroh-relay-v2` is enough unless a relay sets a higher minimum.
- The client must send nothing after the request until the 101 arrives: leftover bytes are an error (:1121-1124).

### WebSocket framing

RFC 6455 binary messages, one relay frame per message. Text messages are an error (protos/streams.rs:161-165). Client must mask, server must not (tokio-websockets codec.rs:105-110). WebSocket-level ping needs a pong. Message limit 1 MiB (protos/relay.rs:29). No WebSocket extensions are requested.

### Handshake frames

protos/handshake.rs. A frame is a type (QUIC varint, always 1 byte today) then a body encoded with postcard. For these structs postcard gives: fixed arrays raw; `serde_bytes` and strings with a varint length first ([I] from the serde types and postcard's format; prove with a vector).

| Type | Frame | Body |
|---|---|---|
| 0 | ServerChallenge | 16 random bytes |
| 1 | ClientAuth | 32-byte public key, `0x40`, 64-byte signature |
| 2 | ServerConfirmsAuth | empty |
| 3 | ServerDeniesAuth | varint length, UTF-8 reason |

**Challenge route** (always available): receive 0, send 1, receive 2 or 3 (:370-409). Signed message is 32 bytes (:216-236):
- v1, v2: `blake3::derive_key("iroh-relay handshake v1 challenge signature", challenge)`
- v3: `blake3` in derive-key mode, context `"iroh-relay handshake v3 challenge signature"`, over `challenge ‖ canonical relay URL`

Canonical URL (base/relay_url.rs:47-71): scheme http or https; one trailing dot of the host removed; default port dropped; path ends in `/`; no userinfo, query or fragment.

**TLS exporter shortcut** (optional, saves a round trip; :276-304): export 32 bytes, label `iroh-relay handshake v1`, context = public key. Sign the **first 16** bytes directly. Header = base64url without padding of postcard(public key 32, `0x40` + signature 64, last 16 bytes of the export). If absent or wrong the server falls back to the challenge (:518-530); a header that does not *decode* is a hard error (:502-516). Never present on plain http, because there is no exporter (client/streams.rs:119-121).

### Relay frames after the handshake

protos/common.rs:18-65, protos/relay.rs. No postcard here: type byte, then raw bytes.

| Type | Direction | Body |
|---|---|---|
| 4 | client to relay, one datagram | dest id 32, ECN 1, payload |
| 5 | client to relay, batch | dest id 32, ECN 1, segment size u16 BE, payloads joined |
| 6 | relay to client, one datagram | source id 32, ECN 1, payload |
| 7 | relay to client, batch | source id 32, ECN 1, segment size u16 BE, payloads joined |
| 8 | relay to client, EndpointGone | id 32 |
| 9 / 10 | both, Ping / Pong | 8 bytes, echoed |
| 11 | relay to client, Health (v1 only) | UTF-8 text |
| 12 | relay to client, Restarting | reconnect ms u32 BE, try-for ms u32 BE |
| 13 | relay to client, Status (v2+) | 0 healthy, 1 same id connected elsewhere, 2 rate limited, other = unknown |

- A QUIC UDP datagram goes in unchanged as payload. In a batch every segment has the given size except perhaps the last. **iroh sends batches**, so a receiver must split type 7; sending type 5 is optional.
- **Size:** the server drops the connection if a client frame (type byte included) exceeds 65536 (relay.rs:543-547; test client.rs:689-700). So payload is at most 65502 (single) or 65500 (batch). In practice each datagram must be at most 1472, iroh's advertised limit.
- ECN byte: 0 none, else the codepoint. iroh discards it on receipt (transports/relay.rs:193).
- **Pings:** server pings after 15 s plus jitter without traffic and drops the client if no pong within its timeout, 5 s at most (server/client.rs:368-434; ping_tracker.rs:5). iroh clients also ping at once and every 15 s (actor.rs:75, 613-649). A Blood client must answer 9 with 10; its own pings are optional.
- Exact test vectors are in the crate: relay.rs:611-760, e.g. ping `09 2a2a2a2a2a2a2a2a`, status `0d 01`.
- Unknown frame types: iroh's client treats them as an error and reconnects (common.rs:104-111; actor.rs:714-725).

### A plaintext relay for loopback tests

- **It exists.** `iroh_relay::server::Server` with `RelayConfig::new((LOCALHOST, 0))` has `tls: None` and serves everything over http (relay/server.rs:129-185). The crate's own test connects a client to `http://127.0.0.1:port` (client.rs:656-682).
- **It cannot be built from vulti-net's lock file.** The `server` feature needs clap, dashmap, rcgen, reloadable-state, rustls-cert-file-reader, rustls-cert-reloadable-resolver, tokio-rustls-acme, sha1, toml and serde_json (relay/Cargo.toml, `[features] server`). **None of these ten is in `vn/Cargo.lock`**, nor in the local registry sources, so an offline build cannot add them. Present already: tokio-websockets, simdutf8, time, tracing-subscriber, iroh-metrics, rustls-platform-verifier. iroh's `test-utils` pulls the same feature plus axum and simple-dns.
- `handshake::serverside*` is behind the same feature, so it cannot be called either.
- **Way round without new crates [I]:** write a small test relay. The lock file has tokio, tokio-websockets, blake3, postcard, data-encoding and ed25519-dalek; tokio-websockets' own `server` feature only needs base64, http and httparse, all locked. Or write the relay in Blood and point Rust iroh at it. Neither proves conformance against n0's *server*.
- **vulti-net limits:** the dialing side connects to whatever relay URL the address names, `http://` included (actor.rs:1386-1420). The listening side only joins n0's four relays (iroh/defaults.rs:22-51). A loopback test of the listening side needs a harness using iroh with `RelayMode::Custom`.

## 4. Path selection and hole punching

1. The dialer sends Initials through the peer's relay URL (and any IPs given). The acceptor must already be connected to that relay.
2. If multipath and NAT traversal were both negotiated, the **server** sends ADD_ADDRESS for each of its candidates; the **client** starts rounds with REACH_OUT carrying its own (np/n0_nat_traversal.rs:198-217, 437-506). They travel as 1-RTT frames inside the existing, relayed connection. The relay has no candidate messages.
3. Both sides send PATH_CHALLENGE to the candidates over UDP, up to 9 times per address per round (:32). When a PATH_RESPONSE arrives the client opens a new QUIC path (:620-648). Only the client opens or closes paths (remote_state.rs:1058-1062, 707-716).
4. Rounds are at most every 5 s without new candidates (:52); re-checked every 60 s unless an IP path has RTT of 10 ms or less (:55, 66, 756-788).
5. Any IP path beats a relay path; within a tier the lowest RTT, with 5 ms stickiness and 3 ms in favour of IPv6 (biased_rtt_path_selector.rs:18-23, 79-107). The relay path stays open as backup.

**Candidates** (socket.rs:1838-1986): QAD-observed addresses, local interface addresses with the bound port, configured addresses. Loopback is used only if there is nothing else (:1960-1964). Port mapping is compiled out in vulti-net.

**QAD** = QUIC address discovery, the replacement for STUN; there are no STUN messages. A normal QUIC connection to the relay host on UDP **7842**, ALPN `/iroh-qad/0`, web PKI certificate, client sends parameter 0x9f81a176 = 1, relay answers with OBSERVED_ADDRESS frames (relay/quic.rs:9-14, 97-112, 273-308; defaults.rs:7). Closed with code 1, "finished". **Not required**: it only supplies the public address and relay latency, and is skipped with no IP transports (socket.rs:1044-1055).

**net_report** picks the home relay, by QAD latency and `GET <relay>/ping`, starting 200 ms later (net_report/probes.rs:18, 98-112; reportgen.rs:817-875). The captive-portal probe is `GET http://<host>/generate_204` with `X-Iroh-Challenge: ts_<host>`, expecting 204 and `X-Iroh-Response: response ts_<host>` (:574-647). Neither is spoken to a peer. An own implementation may hard-code one relay and do none of this. A test relay for a Rust *listener* must answer `/ping` with 2xx, or it will not become the home relay [I].

**What still works**
- **Relay only:** complete connections, no upgrade. iroh supports this itself via `clear_ip_transports`. `Conn::is_direct()` stays false.
- **One known direct IP only:** plain QUIC over UDP, no relay code. Works only where the address is reachable, and the vulti address format cannot carry an IP, so the shipped app cannot start this way.

## 5. Keys

- Secret key = 32-byte Ed25519 seed (base/key.rs:332-340). Endpoint id = 32-byte compressed Ed25519 public key; must decode to a valid point (:115-127).
- Text: `Display` is 64 lowercase hex (:221-225). Parsing: exactly 64 characters = lowercase hex only, otherwise base32 without padding, any case (:475-490). z-base-32 is for pkarr/DNS only, unused here.
- The one key signs: (a) the TLS 1.3 CertificateVerify, as client or server; (b) the relay challenge digest; (c) 16 bytes of TLS exporter output in the relay header. Domain separation for (b) and (c) is by BLAKE3 context and exporter label. pkarr records are not published by `presets::Minimal`.
- Verification uses `verify_strict`: a verifier in Blood that is looser would accept signatures iroh rejects.

## 6. Smallest compatible subset

### (a) Dial a Rust iroh endpoint on loopback by IP

| | Item | Evidence |
|---|---|---|
| must | QUIC v1 client: Initial/Handshake/1-RTT protection, ACK, CRYPTO, STREAM, flow control, loss recovery, 1200-byte Initials, fixed bit set | np/endpoint.rs:450, 715; socket.rs:1023 |
| must | Following peer key updates | packet_crypto.rs:166 |
| must | TLS 1.3 client with ALPN and x25519 | section 1 |
| must | RFC 7250 both directions, Ed25519 SPKI, **client certificate** and CertificateVerify | rustls/server/hs.rs:263-300, tls13.rs:1144 |
| must | `initial_source_connection_id` | mod.rs:6731 |
| must | Non-zero stream limits for whatever the peer sends (RFC defaults are 0) | transport_parameters.rs:44-56 |
| must (vulti) | Open a bidi stream, first byte 0x56 | vn/src/lib.rs `accept_loop` |
| may omit | SNI, ML-KEM, tickets, 0-RTT, datagrams, ACK frequency, MTU discovery, migration, multipath, NAT traversal, observed address, relay | sections 1-2 |
| may omit here | Retry, version negotiation | app never sends Retry; both speak v1 |
| unknown | That the whole works against `Endpoint::accept` with multipath absent | read, not run |

Test note: vulti-net does not expose its UDP port. The Rust side must be a harness using `Endpoint::bound_sockets()` (iroh/endpoint.rs:1527).

### (b) Accept from one

Everything in (a), mirrored, plus:

| | Item | Evidence |
|---|---|---|
| must | Reassemble a ClientHello spread over several Initials | section 1 |
| must | Choose x25519 or ML-KEM hybrid from the shares sent; answer RawPublicKey for both types; send CertificateRequest listing ed25519 (without it the dialer sends no certificate and its id stays unknown [I]) | client/tls13.rs:253-280; client/hs.rs:1084-1097 |
| must | `original_destination_connection_id`, HANDSHAKE_DONE, select an ALPN | mod.rs:6732-6734; client/hs.rs:635 |
| must | Same Initial arriving by several routes = one connection | remote_state.rs:805-845 |
| may omit | Everything omitted in (a); sending tickets, NEW_TOKEN or Retry | |
| unknown | That iroh's `connect()` succeeds end to end with multipath absent | read, not run |

Test note: vulti-net cannot dial an IP. The Rust side must call iroh with `EndpointAddr::with_ip_addr`.

### (c) Through a relay

| | Item | Evidence |
|---|---|---|
| must | (a) or (b), with UDP replaced by frame types 4 and 6/7 | section 3 |
| must | HTTP/1.1 upgrade, WebSocket binary with masking, subprotocol `iroh-relay-v2` | section 3 |
| must | Challenge handshake: BLAKE3 derive-key and Ed25519 | handshake.rs:216-251 |
| must | Pong to relay ping (9 to 10); split type 7; tolerate 8, 12, 13 | section 3 |
| must for n0's relays | TLS client with web PKI and SNI (a separate, ordinary HTTPS stack, X.509) | client/tls.rs; relay/tls.rs:56 |
| must to accept | Stay connected to the relay named in one's own address, reconnect on loss | actor.rs |
| may omit | v1, v3, exporter header, batches out, own pings, QAD, `/ping`, captive portal, Health | section 3 |
| should | v3, because v1/v2 signatures can be replayed by a malicious relay to another | http.rs:83-87 |
| unknown | Versions, limits and access rules on n0's production relays | not in source |

### What would be a protocol change (breaks shipped Rust peers)

X.509 instead of raw keys; no client certificate; another signature scheme; other ALPNs; a different relay domain-separation string or frame layout; requiring multipath or SNI from peers; omitting the 0x56 byte. Leaving out an optional extension is not a protocol change. Adding an IP to the `vn` address *is* one, at vulti's level.

## 7. Lowest layer that can be tested alone

In order, cheapest first:

1. **Endpoint id and relay URL text**: 32-byte seed to public key to hex and back, plus `signature_canonical`. Uses only `iroh-base`, already locked. Known answer: seed `2a`×32 gives `197f6b23e16c8532c6abc838facd5ea789be0c76b2920334039bfa8b3d368d61` (relay.rs:612-627). No I/O. Proves little.
2. **Relay frame codec**: vectors in relay.rs:611-760. The codec functions are crate-private, so vectors must be copied, not called.
3. **Relay handshake over plain http on loopback: the first real conversation**, and needs no QUIC and no TLS. With the locked crates only one direction is ready-made: Rust's public `iroh_relay::client::ClientBuilder` (relay/client.rs:184; it wants a TLS config set even for http, :357-360) against a relay written in Blood. Vulti needs the other side, a Blood *client*. Test that against the Blood relay once Rust's client has accepted it, against a small hand-written Rust relay, or, if ten new crates are allowed, against n0's real server, which is the only conclusive one. Recommended first interop test.
4. **TLS 1.3 with raw public keys, over QUIC, by IP**: section 6(a). rustls could run it over TCP for a first test, but iroh's own config (`make_client_config`) is private, so that harness copies it.

There are no STUN-like messages to test. QAD is a full QUIC connection, so it comes last.

## 8. Open questions, to settle by running something

1. Does `Endpoint::connect` / `accept` really succeed with a peer that sends neither 0x3e nor 0x3d7f91120401? Cheap check in Rust alone: a plain noq endpoint with iroh-style TLS against an iroh endpoint.
2. Postcard bytes of ClientAuth (expected body length 97, i.e. 32 + 1 + 64).
3. Relay version negotiated by n0's production relays.
4. Which multipath draft the frames match, only if direct upgrade from relay is wanted.
