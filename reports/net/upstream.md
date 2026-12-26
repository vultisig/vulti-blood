# What upstream Blood 0.0.23 gives us for networking

2026-12-26, Linux x86-64. Source: tag `v0.0.23` (f3fc22cb) at `/opt/net/blood-v0.0.23`; compiler: upstream's own binary.
**RAN** = built and run here. **READ** = taken from the source only. Estimates are marked as such.

## 1. In short

- Missing altogether: a WireGuard or Noise handshake, STUN, a DNS message codec, a userspace TCP stack, ML-KEM, NaCl box
  (XSalsa20), IPv6 multicast, and in `pkg/tls`: raw public keys, client authentication, exporter, QUIC mode, post-quantum.
- Works: UDP, TCP, polling, timers, tasks, TLS 1.3 with X.509, HTTP/1.1, HTTP/2, WebSocket client, CBOR, base64url.
- QUIC works through C (ngtcp2 1.25.0, OpenSSL 4.1.0). A 29-line probe in its C shim got raw Ed25519 keys both ways.
- Any missing socket option can be set from our own package (tested, section 3). No fork of `std` is needed for that.
- All crypto and TLS is declared "early pre-alpha and unaudited. Do not use it in production".

## 2. How it was run

All runs used `BLOOD_JOBS=2`, no verdict cache, and a network namespace that holds only loopback, so no test could reach outside.
Scripts and logs: `/opt/net/up` (`t.sh`, `q.sh`, `nn.sh`, `log/`).

- **debug**: `blood --db DIR test FILES`. Uses Blood's own direct x64 back end.
- **release**: `blood --db DIR test --release FILES`. Uses LLVM in-process.
- **clang**: the same with `BLOOD_RELEASE_CC=clang` and a cache folder of its own.
  `blood test -h` offers `BLOOD_TEST_CC=clang|libllvm`, but with `--release` it did NOT switch the compiler (strace: 3 clang
  processes against 35). It does switch debug builds. A shared object cache also hides the switch: earlier objects are reused.

| Suite (v0.0.23, files) | debug | release | clang |
|---|---|---|---|
| sockets: `std/sys/{net,socket_addr,ip,dns,net_vectored_sendfile}_tests`, `std/os/net_tests` | 108/108 | 108/108 | 108/108 |
| `std/sys/{poll,timer_heap,uring,unix}_tests` | 91/91 | 91/91 | 91/91 |
| `std/tasks*_tests` | 189/189 | 134/134, 55 refused (a) | 134/134, 55 refused (a) |
| `std/crypto/*_tests`, `std/enc_tests`, `std/hash_tests` | 333/333 | 333/333 | 333/333 |
| `pkg/cbor/*_tests` | 48/48 | 48/48 | 48/48 |
| `pkg/tls/*_tests`, `pkg/tls/io/*_tests` | 527/527 | 527/527 | 527/527 |
| `pkg/http/*_tests` (not `h3/`, `tls/`) | 1210/1210 | 1210/1210 | 1210/1210 |
| WebSocket, upgrade, native TLS subset (7 files, 5 of them also in the row above) | 124/124 | 124/124 | 124/124 |
| `pkg/quic/*_tests`, ngtcp2 prefix | 30/31 (b) | 30/31 (b) | 30/31 (b) |
| `pkg/http/h3/*_tests`, ngtcp2 prefix | 78/79 (b) | 78/79 (b) | 78/79 (b) |
| `pkg/quic` pure files copied to a package without C | 3/3 | 3/3 | not run |
| our probes: socket options, event loop | 4/4 | 4/4 | 4/4 |
| our probe: `wss://` round trip | 1/1 | 1/1 | 1/1 |

(a) Not a failure: "the test runs VM fibers (Tasks.Deterministic or SimClock) ... use --engine vm". They pass in the debug run.
(b) The one failure in each is the IPv6 loopback test. **This machine has no IPv6** (`socket(AF_INET6)`: "Address family not
supported by protocol"), so the server cannot bind. For the same reason nothing here proves any IPv6 path: `std`'s own IPv6
socket tests passed, but without real IPv6 sockets.

## 3. UDP and socket options

API (READ; the calls marked + were RAN by our own probe as well as by upstream's tests). All are on `service std.sys.Net`:

```
+ socket(family, kind: .Stream|.Datagram) -> Fd          + bind(fd, addr: SocketAddr)
+ send_to(fd, addr, bytes: [u8]) -> u64                  + recv_from(fd, mut into: Bytes, max: u64) -> DatagramInfo { addr, len }
+ set_nonblocking(fd, on: bool)                          + local_port(fd) -> u16
  local_addrs() -> Vec<Ipv4Addr>                           connect_fd(fd, addr)      set_mark(fd, mark: u32)
  join_multicast_v4(fd, multiaddr: Ipv4Addr, interface: Ipv4Addr)      native_fd(fd) -> Option<NativeSocketFd>
+ listen(addr, ListenOptions { reuse_addr, reuse_port, backlog })      connect_start / connect_finish (non-blocking dial)
+ std.sys.bind_udp(addr) -> Fd                             std.sys.dial_udp(addr) -> Fd
```
All fail with `std.sys.IoError`. A datagram longer than `max` fails `EMSGSIZE` instead of being cut.

| Need | In `std` 0.0.23 | From our package |
|---|---|---|
| `set_broadcast`, `SO_BROADCAST` | **absent** (only on dev) | RAN: `std.os.set_option(fd, SOL_SOCKET, 6, 1)` |
| `SO_REUSEADDR`, `SO_REUSEPORT` on UDP | constants only; `bind_udp` leaves no gap to set them | RAN: `socket`, `set_option`, `bind` |
| `IP_MULTICAST_TTL`, `_LOOP`, `IP_TOS`, `IP_RECVTOS`, `IP_PKTINFO` | absent | RAN: `std.os.set_option` with the number |
| `IP_MULTICAST_IF`, join by interface index | absent (join takes an IPv4 address only) | RAN: our own `extern service` over `setsockopt` |
| IPv6 multicast join | absent | compiled and written, **not run** (no IPv6 here) |
| Interface names, indexes, IPv6 addresses | absent (`local_addrs` is IPv4 only, no names) | RAN: C shim over `getifaddrs` |
| Scope ids | yes, numeric: `SocketAddr.v6_scoped(ip, port, scope_id)`; `%eth0` is refused | READ |
| Receive packet info, ECN | absent (no general `recvmsg`) | RAN: C shim over `recvmsg` |
| GSO, GRO | constants `std.os.UDP_SEGMENT`, `UDP_GRO` only | RAN: both options accepted by the kernel; no offloaded transfer tried |
| Batched `sendmmsg`/`recvmmsg` | absent; `pkg/quic` has them in its C shim | same way |
| UDP over io_uring | absent: `std.sys.Uring` covers accept, poll, stream receive and send | |

The option numbers are per system: ours above are Linux's. macOS and Windows need their own.

**The sanctioned way out** is an `extern service` in the package that needs it. `fd.borrow().raw_fd()` is public. An integer option
needs no C declaration at all, only `std.os.set_option(fd: Fd, level: i32, name: i32, value: i32) needs { std.os.Libc }`.
The shape that was RAN (full: `/opt/net/up/exp/{package,opts,opts_tests}.blood`, `netx.c`):

```blood
// package.blood:  ffi: Ffi { symbols: ["setsockopt"] }
@derive(Copy) @repr(C)
pub struct IpMreqn { pub group: u32, pub local: u32, pub ifindex: i32 }
pub shareable extern service Sock {
    fn set_mreqn(fd: i32, level: i32, name: i32, value: IpMreqn, len: u32) -> i32 fails { std.os.Errno } = "setsockopt";
}
let fd: std.os.Fd = std.sys.Net.socket(.V4, .Datagram)?
std.os.set_option(fd, std.os.SOL_SOCKET, std.os.SO_REUSEPORT, 1)?
std.sys.Net.bind(fd, std.sys.SocketAddr.v4(std.sys.Ipv4Addr.UNSPECIFIED, 5353))?
let _ = Sock.set_mreqn(fd.borrow().raw_fd(), 0, 35, IpMreqn { group: std.os.htonl(group.bits()), local: 0, ifindex }, 12)?
```

The test opens two sockets on one port, joins 224.0.0.251 on `lo`, sends once, and both receive it with the right interface
index, destination address and ECN bits. Every package above it must then grant `allow_ffi: true`.

## 4. Event loop, timers, tasks

RAN (`/opt/net/up/exp/loop_tests.blood`): one thread, one `Poller`, two UDP sockets, a TCP listener with its connection, two timers.

- `std.sys.Poll`: `open() -> Poller`, `register_fd(mut p, fd.borrow(), Token { raw }, Interest)`, `modify_fd`, `deregister_fd`,
  `wait(mut p, mut out: Vec<PollEvent>, timeout_ns: Option<u64>) -> u64`. epoll, kqueue or WSAPoll.
- `std.sys.TimerHeap`: `new()`, `set(mut h, slot: u64, due: Option<u64>)`, `next()`, `pop_due(mut h, now)`. Timers are numbered slots.
- **`std.sys.Poll.wait_timers(mut p, mut timers, mut out, timeout_ns)`** joins the two: a due timer arrives as an event, told apart by
  `event.token.timer_slot() -> Option<u64>`. This is what our loop should use.
- `Poller.waker(mut p, token) -> Waker`, `Waker.wake()`: wakes the loop from another thread (READ; upstream tests RAN).
- `std.sys.Clock.now() -> u64` nanoseconds, `wall()`, `sleep(d)`.
- `std.tasks`: threads, not async. `scope { fork { .. } }`, `with_timeout`, `race`, `Channel`, `CancelToken`. A cancelled scope ends a blocking
  socket call. A `linear` value (such as `tls.TlsServer`) cannot be captured by a `fork`; build it inside.
- `std.sim.NetEnv` (its tests RAN: 66/66, debug, 1 more skipped by upstream): a simulated network with a virtual clock, packet loss, delay and partitions. `std.sys.Net` is a
  service, so protocol code can run on it unchanged. It has no multicast (`ENOTSUP`).

## 5. DNS

`std.sys.Dns.resolve(host: str) -> Vec<str>` is `getaddrinfo` and returns address text. There is **no** message encoder or decoder
anywhere in the tree, so nothing carries over to mDNS except the simulation layer. Its result also drops the IPv6 scope.

## 6. pkg/tls

Pure Blood, no sockets inside: `TlsHandshake.client(move cfg, seed, now)`, `.step(mut rx, mut tx) -> Progress`, then `Session.seal/open`.
`pkg/tls/io` adds non-blocking sockets (`Handshake.drive/advance`, `Stream.read/write`). TLS 1.3 only.
RAN against the system's OpenSSL 3.0.13 `s_client` on loopback: 5 of 5 handshakes and replies (AES-128, AES-256, ChaCha20; X25519, P-256,
and a retry from P-384 to P-256). `s_client` reported the test root as self-signed, as expected: it was not given that root.

| Feature | State (READ) | What would have to change (estimate) |
|---|---|---|
| Raw public keys, RFC 7250 | absent; an unknown extension in the reply is `UnsupportedExtension` | extensions 19 and 20 in both hellos, a key-only Certificate, a config that takes expected keys instead of roots. Signing and Ed25519 checks can be reused. 300 to 500 lines |
| Client certificates | absent, a stated non-goal. The client answers a request with an empty list; the server never asks | server: request, read Certificate and CertificateVerify; client: send them. `VerifySide.Client` already exists. 300 to 400 lines |
| X25519MLKEM768 | absent, a stated non-goal; `types.blood` reserves the place | ML-KEM-768 first (SHA-3 and SHAKE exist in `std.crypto`), then 1,216-byte shares and a 64-byte secret where `Secret32` is fixed at 32 |
| Exporter | absent; the master secret is wiped when the session opens | derive and keep the exporter secret in both roles, one public function. About 50 lines |
| QUIC mode | absent | handshake bytes and message handling are private and tied to records; needs messages in and out per level, traffic secrets out, extension 57, no change-cipher-spec. The message functions are already separate from the record loop, which helps |
| Resumption, 0-RTT | absent, a stated non-goal | |

`KeySchedule`, `HalfConn`, `Sha2`, `hkdf_expand_label`, `verify_signature` and `Cert.parse` are public, so a second handshake could be built outside
the package on them. QUIC in Blood would also need a raw AES block for header protection: `std.crypto` keeps its own private.

## 7. pkg/http and WebSocket

- **Client**: complete. `WsConn.connect(url, extra_headers, protocol, config)` and `connect_with_roots(.., roots: tls.TrustStore)`, `next_event(deadline)`,
  `send_text/send_binary/send_ping`, `close`. Also socket-free as `WsClient`. `ws://` needs `allow_insecure`, private addresses `allow_private_ips`.
- **Server**: parts only, no server type. `http.write_websocket_upgrade(mut tx, client_key, extra_headers, date) -> bool`, `ws_encode_frame`, `ws_decode_frame`;
  the caller checks masking, fragment order and total size. On plaintext the reactor hands over the socket (`on_upgrade_detach`, then `Duplex`).
- **Server over TLS**: the built-in `BoundServer.run_tls` **refuses upgrades with 501** (its own test asserts this). Accept by hand with
  `tls.io.Handshake.server_manual` and `http.Socket.handshake`. RAN: upstream has no `wss://` round trip test, so we wrote one
  (`/opt/net/up/wt/pkg/http/wss_tests.blood`): greeting, ping and pong, text and binary echo, close.
- No `permessage-deflate`, no WebSocket over HTTP/2 or HTTP/3.
- `ClientFetch` and the HTTP/2 dialer connect over IPv4 only (its README).

## 8. pkg/quic

Without the libraries it is refused, pure tests included, because the shim is compiled for every test:
`cc exit 1: .../quic_shim.c:33:10: fatal error: 'ngtcp2/ngtcp2.h' file not found` (31 of 31 refused).

With `/opt/net/prefix`: **`CPATH`, `LIBRARY_PATH` and `LD_LIBRARY_PATH` do not work** (same error; Blood clears `CPATH`). What works, the way
`pkg/ui/README.md` shows, is `BLOOD_CC` pointing at a wrapper (`/opt/net/up/quic-cc`):
`exec clang-18 -I$p/include -L$p/lib -Wl,-rpath,$p/lib "$@"`. Results are in section 2.

Size: 3,066 lines of C against 3,326 of Blood without tests (2,791 against 2,794 without blanks and comments), and 1,864 of tests.
The protocol itself is in ngtcp2 and OpenSSL. `connect`, streams, datagrams and key update are there. Its README lists as absent: 0-RTT, client
certificates, Retry tokens, connection migration, Windows.

**What iroh needs.** The shim as shipped has none of these hooks (READ):

| Need | As shipped | Change |
|---|---|---|
| Raw public keys | none | `SSL_CTX_set1_client_cert_type`, `SSL_CTX_set1_server_cert_type` with type 2 |
| Client authentication | none: client has no key input, server never asks | give `tls_client_new` a private key; server `SSL_VERIFY_PEER \| SSL_VERIFY_FAIL_IF_NO_PEER_CERT` |
| Own verify | none: OpenSSL roots, or `InsecureSkipVerify` | a C callback, plus `SSL_get0_peer_rpk` after the handshake for the peer's key |
| No SNI | only with `InsecureSkipVerify`, or an IP address as the name | allow an empty name when the check is by key |
| Exporter | none | one call, `SSL_export_keying_material` |

RAN as a probe on a copy (`/opt/net/up/rpk`): 29 lines of C added, the 55 that load server PEM and the like taken out, nothing new linked. Handshake plus
multi-MiB transfer passed (1/1, debug and release) with this from the two ends:

```
client: peer_rpk=1 ... types c=2 s=2 group=X25519MLKEM768 sni=none exporter=1 f4449d7c
server: peer_rpk=1 ... types c=2 s=2 group=X25519MLKEM768 sni=none exporter=1 f4449d7c
```
The probe accepts any Ed25519 key, so it shows that the handshake works, not that an identity is checked.

In the Blood API: a key alternative in `ServerConfig` (now `cert_pem`, `key_pem`) and `ClientConfig`, a `VerifyMode` that carries the expected key, and
`Connection.peer_public_key()` and `export_keying_material()`. Estimate: 150 to 250 lines of C and as many of Blood. The safe form is to pass
the expected key down and compare in C (`SSL_add_expected_rpk`), and on the server to read the key before giving out streams.
Not examined: whether a real iroh peer accepts this. Any QUIC extensions iroh adds would be separate work.

## 9. Crypto in std (all unaudited)

| Present | Absent |
|---|---|
| Ed25519, X25519, ChaCha20-Poly1305, AES-128/256-GCM, SHA-1/2/3, SHAKE, BLAKE2b, BLAKE2s (also keyed), HMAC and HKDF (SHA-2 only), SipHash, Argon2, scrypt | ML-KEM, XSalsa20-Poly1305 (NaCl box), XChaCha20, HMAC and HKDF over BLAKE2s (WireGuard needs it), a public AES block |
| `std.hash.blake3(bytes) -> [u8; 32]`, `blake3_keyed`, `blake3_derive_key` | |

Upstream's checks (READ): Wycheproof vectors, BINSEC and ctgrind for constant time, with limits its README states. Debug builds are not constant time.

## 10. Other pieces

| Piece | State |
|---|---|
| WireGuard, Noise IK | absent. `pkg/noise` is texture noise |
| STUN, TURN, ICE | absent |
| Userspace TCP/IP, TUN devices | absent |
| CBOR | `pkg/cbor`: `Encoder`, `Decoder`, `Doc`, `StreamDecoder`, deterministic form, size and depth limits. Pure Blood |
| base64url | `std.enc.base64_str(bs, .UrlNoPad)`, `base64_decode_vec(s, .UrlNoPad)`; also base32 |

## 11. dev HEAD against v0.0.23 (log and diff only; dev was not built)

dev is 58a9f4d4, 935 commits ahead.

- New: `std.sys.Net.set_broadcast(fd, on: bool)` and `SO_BROADCAST` (c19a8618); `IPPROTO_IPV6`, `IPV6_V6ONLY`, `ListenOptions.v6_only` (505fd574).
- `pkg/tls`: no change at all. `pkg/quic`: one fix, timeouts that overflowed (fbc3a8fb).
- `pkg/http`: fixes, and breaking removals of unused API (aa125881). `pkg/cbor`: rewritten inside, one bounds check added.
- `std/sys/poll`: fixes, among them timed waits when the clock stalls (bd6aed9b).
- No new package. Still nothing for IPv6 multicast, interface names, `recvmsg`, ML-KEM, raw public keys, STUN or WireGuard.
