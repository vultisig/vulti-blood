# NaCl's box and the DERP client in Blood (`blood/net/nacl`, `blood/net/derp`)

2026-12-26, Linux x86-64, upstream's own Blood 0.0.23 binary. An experiment: **nothing here ships, and no cryptographer has read it.**
**RAN** = run here. **READ** = read in the source at the place named. **INFERRED** = concluded. The runs below are RAN unless marked.
Paths: `ts/` = tailscale.com v1.105.0-pre.0.20261118173401-6a92f86aceb2, `x/` = golang.org/x/crypto v0.59.0.

## Answer

- **It works with the real relay.** Two Blood clients, and a Blood with a Go client each way, exchanged packets of 0 to 65,536 bytes through
  Tailscale's own `derpserver` on 127.0.0.1: 400 of 400 there and back in each of 12 runs (two seeds, both back ends), every byte compared, the counts
  equal at both ends.
- **0 mismatches with the Go** in 160,000 boxes, 480,000 damaged ones and 120,000 relay streams, half of them damaged. No trap.
- A relay that names another key, a damaged box and a zero key are refused, on real sockets too.
- **One thing to look at in the Go:** a relay that says its key is 32 zero bytes makes Tailscale's client panic ("For the owner", 1).
- **Not accepted yet for speed:** HSalsa20 alone and boxes of no bytes (1.17 to 1.5 times the Go's time). A box of 46 bytes is even, all longer ones
  are faster.

## The parts

| File | |
|---|---|
| `nacl/nacl.blood` | HSalsa20, Salsa20 (one block in plain registers, eight in vectors), secretbox, the box's shared key |
| `derp/client.blood` | the client: no socket, no clock |
| `derp/tool.blood` | a small program with a TCP socket, for the live test; keeps to 127.0.0.1 |
| `derp/seam.blood` | the harness's C calls, for both packages (a library has the exports of one package only) |

Choices:

- **The nonce is an argument of `Client.new`**, 24 fresh random bytes: a connection needs no other randomness, and the same arguments give the same
  bytes, so the whole output can be compared with Go's. The caller must not use one twice.
- **`Client` is linear**: `close` ends it and wipes the key; the compiler refuses to forget it. The private key is held only until the relay's key is
  known, then replaced by the box's key.
- **`Ready` comes with the server info**, when the relay has shown that it holds its key. `send` works a round trip earlier, once the relay has been told who we are (`may_send`), as with Go's client.
- **Fast start**, as Go's: a relay adds a certificate with its key to its TLS chain. With that key `hurry` sends the request (`Derp-Fast-Start: 1`) and the client info at once and waits for neither the HTTP answer nor the greeting. A relay that does not hold the key fails at the server info, as before.
- For the caller: give up when `Ready` has not come in some 10 s, and when nothing came for 120 s (`ts/derp/derp_client.go`, `Recv`); the rate in
  `Ready`, if any, is the caller's to keep.
- Pings are answered in `tx` at once, as magicsock does (we say `CanAckPings`). Keep-alives, mesh frames and unknown types are passed over.
- Bounds: HTTP answer 8 KiB, one frame 64 KiB + 32, a frame passed over at most 1 MiB (Go's limit). Memory grows with what came, not with what a
  length says.

**The all-zero X25519 result.** READ: `x/nacl/box` ignores it (`curve25519.ScalarMult` gives zeros), and `ts/types/key/node.go` refuses only keys that
are themselves zero, by a panic. So `nacl.shared` gives `None` for a zero key and otherwise the same key as Go, also for the other points of low
order: equal on the wire (RAN: 25,998 such, both back ends). The harm is small: such a relay could be anybody, but TLS says who the relay is and
nothing end to end rests on this box.

**Upstream's primitives.** X25519, Poly1305, the constant-time comparison, `Secret<T>` and the JSON reader are std's. Salsa20 and HSalsa20 are written
here: std has Salsa20/8 only, private in `scrypt.blood`.

## Run

`checks/net/derp/README.md` has the commands. The two libraries' machine code was checked to differ (hashes of the disassembly), each with a cache
folder of its own.

| What | Result, on each back end |
|---|---|
| Packages' own tests | 18 of 18 in debug, and in release with libllvm and with clang |
| `vd-derp box`, 2 seeds x 40,000 | shared keys 78,872, key streams 80,000 (block numbers up to 64 bits), boxes sealed and opened 80,000, damaged 240,000: all refused by both. **0 mismatches** |
| `vd-derp stream`, 2 seeds x 30,000 | 1.36 GB in pieces of 1 byte to 1 MiB; events, answers, client info and 20,800 packets sent equal to Go's. **0 mismatches** |
| `vd-derp request` | the HTTP request equals the one `derphttp.Client` writes, 6 hosts; 3,000 app names judged alike |
| `vd-derp live` | above; the relay itself, asked as a mesh member, gave back the app names it had read in our client info |
| Broken copies | 39 of 39 caught (`broken.txt`; libllvm only) |

**Vectors**, copied from the tests in `x/`: `nacl/box` TestBox and `nacl/secretbox` TestSecretBox (made with NaCl's C code, they say), `salsa20`
TestSalsa20 (ECRYPT set 6, four of 131,072 bytes) and TestXSalsa20. The frames of `ts/derp/client_test.go` are covered by the comparison, not copied.

**Broken copies: what slipped through at first.** Two did not build and one was judged by the wrong check. A private key copied to the heap was not
found, since the search came after the thread had given its memory back; it now comes while the thread lives. The 36 were run in four goes, not in
one; only the harness and its seam changed between.

**Where Blood differs from Go's client on purpose** (counts of 60,000 streams):

| | |
|---|---|
| HTTP answers taken by Go, refused here: a line without CR, a folded line, control characters, two blanks before 101 | 2,252 |
| Frames of over 64 KiB (packet, health, server info): Go takes up to 1 MiB, the real server sends none | 68 |
| A server info that is not UTF-8 | 64 |
| A zero relay key: refused here, a panic there | 178 |
| Looser: a 101 with two Content-Lengths, which a 101 does not have | 348 |

**Speed**, best of 15, load 2.2 (others were working). The Blood's time includes the crossing from Go to C, 30 ns. libllvm; clang alike:

| | Go | Blood | |
|---|---|---|---|
| HSalsa20 | 104 ns | 158 ns | 1.52, **not accepted yet** |
| shared key | 82.7 us | 35.4 us | 0.43 |
| seal, open 0 bytes | 248, 256 ns | 300, 299 ns | 1.21, 1.17, **not accepted yet** |
| seal, open 46 bytes (a disco ping) | 423, 428 ns | 425, 421 ns | 1.00, 0.98 |
| seal, open 1280 bytes | 2,117, 2,154 ns | 1,178, 1,171 ns | 0.56, 0.54 |
| seal, open 64 KiB | 84.0, 83.9 us | 43.7, 43.5 us | 0.52 |
| connect; then 200 packets of 1312 bytes | 216; 613 us | 54; 191 us | 0.25; 0.31 |

**Secrets** (`secrets.sh`, both back ends):

- valgrind with keys and plaintext marked undefined: 4 branches, no address made from a secret. All four are verdicts, read in libllvm's machine code:
  is a key all zeros (3), was the tag right (1). Seven sizes of box and the client up to its client info; one kind of processor code (with AVX).
- After each call all writable memory of the process was searched for pieces of 8 bytes of the private key, X25519's secret, the box key, the subkey,
  Poly1305's key and the key stream: nothing, 3 sets of inputs. The first run found **X25519's secret twice on the stack, left by std's `x25519`**;
  `nacl` now writes over that stretch of stack. Registers were not searched, nor std's own intermediate values.

## Gaps in upstream, for the fork's list

| Missing or wrong in 0.0.23 | What was done |
|---|---|
| Salsa20/20, HSalsa20, NaCl's box | written here |
| `std.crypto.x25519` leaves its result on the dead stack | written over by the caller |
| A path dependency needs a `workspace.blood` above both packages | the checks copy the two into one |

## For the owner

1. **A relay can probably crash an app that uses tailcat.** RAN: `derp.NewClient` panics (in `SealTo`) when the greeting names a zero key, 178 of 178 times.
   READ: magicsock connects in goroutines of its own, and `libtailcat`'s `recover` (cmd/libtailcat/main.go:29) covers only the calling one. INFERRED:
   the whole process ends. Whoever writes an address picks the relay, so a scanned code would do. Not tried through `libtailcat.so`. **Qualified in `relay-key-crash.md`**: driven at runtime on loopback it ends the whole process (an unrecovered magicsock goroutine); reachable through a
   scanned or relayed address that names the attacker's relay; denial of service only, no secret exposed. Upstream Tailscale has fixed the root cause (2026-12-11);
   the app's pinned tailcat, and tailcat's `main` today, are both still before it. Blood refuses such a relay.
2. The request says `User-Agent: Go-http-client/1.1`, since the bytes were to be Tailscale's. It is not true of us; leaving it out would be as valid.
3. `nacl` could refuse all points of low order (std has the check). It would differ from Go only towards a relay or peer that cheats.

## Not covered

TLS, real relays and their rules for app names; a relay that limits the rate, or restarts (made-up frames only); `Gone` with reason 1 from the real
server (made-up only; reason 0 was live); a connection of more than seconds; arm64, macOS, processors without AVX; block numbers over 2^32 through a
whole box (the key stream alone was compared there). Left out by order: WebSocket. **Downloads: none.**
