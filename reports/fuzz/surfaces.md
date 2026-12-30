# Where bytes from outside reach Blood code

2026-12-27, main at `9ad025c`. An experiment: nothing ships, no cryptographer has reviewed it. Read from the source, not measured.
**Rank**: 1 anyone, before any key is checked; 2 a server or a relay we call; 3 another device that has a key, or sees a code; 4 a program on this computer; 5 a file or text the person brings; 6 our own files.
"Same parser" names the original a harness can ask the same thing. State of each harness: `status.md`.

## 1. Anyone on the network, no key needed

| Entry point | File | From | Same parser |
|---|---|---|---|
| DNS packets: `dns.decode`, `Browser.receive`, `Responder.receive` | `blood/net/bonjour/dns`, `browser`, `responder` | any UDP datagram to port 5353 of the local network | JmDNS (the checks' own) |
| Frames of the local network: 4 bytes of length, 1 MiB at most; then `t` and `sid` of a plain JSON hello | `blood/net/road/pipe`, `way`, `road`, `blood/ui_app/core/link` (`read`) | any TCP connection to a host that waits to pair or to sync | the Swift and Kotlin; none in Rust |
| Direct paths: `Node.datagram`, STUN answers, disco | `blood/net/tailcat/node`, `disco/stun`, `disco/disco` | any UDP datagram to the socket | tailscale's Go |
| WireGuard: `Tunnel.receive` | `blood/net/wireguard/tunnel`, `noise` | by the same socket, or through the relay by whoever knows our public key | wireguard-go |

## 2. The relay and other servers

| Entry point | File | From | Same parser |
|---|---|---|---|
| TLS 1.3 client: records, handshake, tickets, X.509 and DER | `blood/net/tls`, `secure/channel` | the relay, or whoever sits on the way: all of it is read before the certificate is judged | Go's `crypto/tls`, `crypto/x509` |
| DERP: HTTP's 101, then frames; NaCl boxes | `blood/net/derp/client`, `nacl` | the relay | tailscale's Go |
| Relay map over HTTP (length, chunks), its JSON; the probe's answer | `blood/net/relaymap/fetch`, `map`, `probe` | the map's server | Go; the apps |
| An HTTP proxy's answer, `HTTPS_PROXY` | `blood/net/libtailcat/proxy` | the proxy | Go's `httpproxy` |
| Breached-password lists | `blood/health` | the list's server, by way of the system's HTTP | **Rust** |

## 3. Another device

| Entry point | File | From | Same parser |
|---|---|---|---|
| Pairing codes: `read_offer`, `split_qr`, `qr_link` | `blood/pairing`, `vaults` | whoever shows the code; also a link another program opens | **Rust** |
| tailcat address in a code: base64url and CBOR | `blood/net/tcaddr` | the same | tailcat's Go |
| Handshake: response, finish message, ML-KEM and ML-DSA parts | `blood/pairing`, `mlkem`, `mldsa`, `p384` | whoever saw the code, or answers first | **Rust** |
| Sealed messages of an open session | `blood/pairing` | the paired device | **Rust** |
| Packets inside the tunnel: IPv6, TCP | `blood/net/tcp6` | a peer that has the tunnel's keys | gVisor |
| Sync: summary, sketch, delta, their packed forms | `blood/sync` | a paired device, **also one revoked or stolen** | **Rust** |
| A record's body once opened: entry, activity, usage, shared state | `blood/vault`, `merge`, `item`, `sync`, `actlog` | the same | **Rust** |
| Device packages, unsynced notes, shared-login packages and grants | `blood/pairing`, `shares`, `share`, `quick` | the same; for shared logins **another person** | **Rust** |
| Dealings and shares when a vault is made, changed, or a cosigner joins | `blood/shares`, `cosign`, `frost`, `seal3` | a device in the ceremony | **Rust** |
| Unlock pieces | `blood/unlock`, `vault3` | the second device | **Rust** |

## 4. A program on this computer

| Entry point | File | From | Same parser |
|---|---|---|---|
| SSH agent's socket: frames, requests, what may be signed | `blood/sshroot`, `helpers/ssh_agent`, `ui_shell/account_door` | **any program of this account** | **Rust** |
| The browser's and helpers' sockets: frames, JSON | `blood/ui_shell/door`, `ui_app/screens/d_browser` | a caller that the signature check let in; what is in the message comes from a web page | Swift |
| D-Bus messages on Linux | `linux/ui_shell/dbus/wire` | a program on the user's session bus | none here |
| Native host, `vulti-mcp`, relay: stdin frames and lines | `blood/helpers/native_host`, `mcp`, `relay` | the browser; an AI program | Rust and Swift (`harness/helpers`) |
| The agent: MCP lines, its owner's messages | `blood/helpers/agent`, `agent_net` | an AI program; the owner's device | Rust (`harness/agent-*`) |

## 5. What the person scans, pastes or opens

| Entry point | File | Same parser |
|---|---|---|
| CSV of ten managers and browsers, and any with a known header | `blood/password_import`, `csv` | **Rust** |
| Authenticator exports: Google's transfer code (protobuf), Aegis, 2FAS and others (JSON) | `blood/code_import` | **Rust** |
| `otpauth:` links, typed secrets, Wi-Fi codes, licences' barcodes (AAMVA), passports' lines (MRZ), printed cards | `blood/totp`, `item`, `idscan` | **Rust** |
| Web addresses, site rules, the public suffix list's lookup | `blood/sites`, `psl`, `login_page` | **Rust** |
| Backup: preamble, header, sealed contents, files | `blood/actlog`, `blob` | **Rust** |
| Emergency key: typed text, and hidden in a picture | `blood/emergency`, `picture_key` | **Rust** |
| QR codes and licences' barcodes in a camera's picture (Android, desktop) | `blood/pkg_zxing` | ZXing 3.5.3 |
| A photo of a card (Android) | `blood/pkg_ocr` | ONNX Runtime |
| Pictures themselves | Linux and Windows: the toolkit's `pkg/image` (PNG, JPEG, WebP, GIF, BMP, QOI, PPM), then `desktop/ui_shell`; Windows gives what is no WebP to its own decoder. Apple: ImageIO and Vision, no Blood | Pillow |
| Notes, someone else's in a share | `blood/ui_app/core/note_text` | the Swift, not run here |
| iroh: a relay's words and address, QUIC from anyone who reaches the node through a relay, a stream's first byte, its end, its reset | `blood/net/iroh/relay`, `quic`, `node`, `stream`, `app`. In the app beside tailcat, on unless switched off (`net.iroh.off`) | the real iroh by `checks/net/iroh`, not on this corpus |
| the same for the web demo, by relays alone: a relay's messages, QUIC by it, frames, the `hello` at a code | `blood/net/iroh/page`. Off until it is turned on | none: two of its own and a hostile third |
| A released device: files in pieces, the others' addresses, sketches in place of summaries | `blood/ui_app/core/auto` (`Pieces`), `addresses`, `flow`; the sketches themselves in `blood/sync` | the sketches **Rust** (`sync`); the rest by hand-made rules |
| Messages between paired devices, `main/roster.json`, a slot's text, a scanned `VULTI-RESTORE-1:` | `blood/ui_app/core`: `link`, `beside`, `stored`, `adding`, `backup`, `places` | |
| The watch: messages over WatchConnectivity, its hello, and what it says in the session; the other device that helps to add one | `blood/watch_phone/wrist`, `helper` | the Swift, not run here (`checks/watch/phone.sh` lays them side by side) |

## 6. Our own files

Somebody who can write them has the disk; a damaged one must not crash the app.

| Entry point | File | Same parser |
|---|---|---|
| Vault, key share, log, quick store, activity box, hidden picture, vault slots | `blood/vault`, `shares`, `sync`, `quick`, `actlog`, `emergency`, `vaults` | **Rust** |
| The app's own notes: outbox, looks, throttle, devices, bots | `blood/ui_app/core/*` | none |
| The SSH agent's list, a vault's parked passkey list, the saves taken in, as this app or a released one wrote them | `blood/ui_app/core/ssh`, `fill`, `released`, `inbox` | none |
| The packed translations | `reports/i18n/app.patch` (not applied) | the JSON they are made from |

## Under all of it

`blood/sjson` (JSON; the Rust is serde_json) and Blood's own `std`: base64, hex, inflate, UTF-8, CBOR.

The card reader's models come from the app itself. More `blood/pkg_*` get a row when they come. **Not Blood:** the apps' Swift and Kotlin, the system's HTTP and picture readers.
