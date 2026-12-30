# Fuzzing: what ran and what it found

An experiment: nothing ships, no cryptographer has reviewed it. Linux x86-64, 4 cores, clang 18. How: `checks/fuzz/README.md`. Entry points: `surfaces.md`.

**One fault, in the port alone, now mended: the QR reader stopped on a picture** (`zxing.find.points`, desktop, "every code in a picture"). Where three corners make a grid whose points run off to infinity, the row's middle points reach
`Matrix.at` as 2^63-1 and `y * row` overflows: `trap: integer_overflow` at `bits.blood:69`. ZXing answers "no code": Java's ints stop at 2^31-1 and wrap. Smallest input so far: `checks/fuzz/found/modules/far-point` (177 bytes), run by
`checks/fuzz/found.sh`. **Mended by the packages session in `a9b6e79f3`** with Java's 32-bit steps: the input was red before and is green now, and 5,528 of the fuzzer's pictures by six calls (33,168 answers) are ZXing's.

Apart from that: no crash, trap or memory fault in the port, and no difference from the Rust, in some 1,300 million inputs and 31 core hours. That is little for the crypto targets, which take some 100 to 1,700 a second.
This page is about the port. What concerns the released app goes to the coordinating session, not into a file.

**30 December, main at `b156039d6`:** all 64 targets built anew and the kept inputs, 86,859, given to them again: no trap, no difference from the Rust. (The smaller suffix table and the one reader of JSON are in the core's program and are compared there.) 18 new targets:

| New | What | Beside an original? |
|---|---|---|
| `relayurl`, `irohrelay` | an iroh relay's address and the answer to its ping; all a relay says to our client, whole and in pieces | no |
| `quicframes`, `quicpackets`, `quic` | iroh's QUIC: frames, packets before any key, and a client and a server that talk while someone throws, hurts, repeats and, with the session's own keys, forges packets | no: by the engine's own rules on sizes, and that data comes whole and in order |
| `image` `png` `jpeg` `webp` `gif` `photo` `board` | the picture decoders of Linux and Windows, the app's turning and stripping, Windows' clipboard | Pillow: of 93 undamaged pictures 92 the same to the bit, one JPEG nearly (mean distance under 1); three PBM and a QOI file are refused |
| `places` `slottext` `message` `backupid` `scanned` `notetext` | names of files in the app group's two folders; a slot's text; roster, news and messages between devices; a backup's public head; the envelope `VULTI-RESTORE-1:`; a note | no |

Small files that say they are large, at the app's own limit of 32 million points: at most 1.5 s and 390 MB (a 16-bit PNG of 240 KB).
Four parsers of `blood/net` take a little more than the originals do; none of it matters by what I can see (below).

**Stops looked at and found to be the harness's own** (each mended, and what it asks made exact): a password "nobody granted" that the same input had stored itself; a timer "never done" that was a packet waiting to be sent;
a TCP answer to a sender I had not expected; an address that leaves out a relay's name, as tailcat's own do; a line past a limit, cut otherwise; a TLS record one byte longer than there may be, which my stand-in server had asked the port itself to seal; a sealed text that looked like my own mark for an object; an alarm that looked at the test's own clock; a clean QR code that is not read, by the original neither.

## Can it fail?

Planted faults, one at a time (`checks/fuzz/broken.txt`, `net/broken.txt`, by `broken.sh`):

| | Caught | How |
|---|---|---|
| the core beside the Rust | **14 of 14** | 13 already among the seeds, one by search after 254 inputs |
| the browser's messages | **1 of 2** | by search after 289,000 inputs; missed in 25 s: a rule broken for hosts of just seven letters |
| the QR reader | **3 of 3** | by search, each in under 3,100 inputs; one was missed until the harness asked that a damaged code be mended |
| the picture decoders | **6 of 6** | one among the seeds, five by search, each in under 3,200 inputs; three were missed until the harness was made sharper |
| iroh | **11 of 11** | two among the seeds, the others by search in up to 37,000 inputs; five were missed at first |
| the app's new readers | **7 of 7** | five among the seeds, two by search; one was missed at first |
| the network packages | **7 of 8** | 3 among the seeds (one is a parser that never ends), 4 by search, each in under 2,500 inputs |

- **The one missed:** a length no longer checked in a DNS record (NSEC). Blood then takes a packet it should refuse and nothing traps, so only an original beside it would show it, and DNS has none here.
- It was not so at once. Three of the core's faults were missed first, by a target that asked too much at a time, one without a seed of its kind, and one that sealed a single message a session; one was called caught
  when the program had only failed to start. In the network two were missed: TCP packets never had a right checksum, and the proxy had no original. All are mended and were run again.

## Runs

"Edges": of the coverage in both sides together. "Corpus": inputs kept. "Stops": times it stopped on something.

2026-12-27T17:56:00 to 2026-12-30T08:40:18 UTC

| Program | Target | Core hours | Inputs | A second | Edges | Features | Corpus | Stops |
|---|---|--:|--:|--:|--:|--:|--:|--:|
| app | browser | 0.31 | 28,206,958 | 25,388 | 3,203 | 35,471 | 29,390 | 0 |
| core | activitybox | 0.11 | 11,158,683 | 28,036 | 72 | 428 | 161 | 0 |
| core | backup | 1.45 | 1,434,233 | 275 | 1,719 | 18,083 | 8,949 | 0 |
| core | backuphead | 0.14 | 14,801,388 | 28,519 | 82 | 784 | 1,773 | 0 |
| core | barcode | 0.47 | 12,138,929 | 7,107 | 1,060 | 16,384 | 29,007 | 0 |
| core | codefile | 0.46 | 11,710,504 | 7,149 | 2,615 | 38,101 | 46,267 | 0 |
| core | csv | 0.45 | 3,162,496 | 1,931 | 3,730 | 39,040 | 23,747 | 0 |
| core | dealing | 1.42 | 8,516,007 | 1,664 | 1,177 | 15,609 | 19,278 | 0 |
| core | handshake | 1.45 | 2,216,751 | 425 | 2,048 | 18,895 | 9,029 | 0 |
| core | hidden | 0.11 | 9,737,320 | 24,404 | 174 | 1,132 | 1,210 | 0 |
| core | log | 0.46 | 25,502,237 | 15,550 | 1,981 | 22,457 | 36,189 | 0 |
| core | note | 0.37 | 1,596,779 | 1,196 | 1,163 | 13,034 | 8,242 | 0 |
| core | otp | 0.47 | 11,405,120 | 6,677 | 1,505 | 23,305 | 39,115 | 0 |
| core | package | 0.40 | 1,633,598 | 1,143 | 1,789 | 14,861 | 8,637 | 0 |
| core | pairtext | 0.42 | 28,025,592 | 18,474 | 967 | 16,818 | 18,661 | 0 |
| core | printed | 0.45 | 4,919,187 | 3,061 | 1,711 | 23,283 | 30,272 | 0 |
| core | quick | 0.46 | 4,875,565 | 2,976 | 2,104 | 20,704 | 18,513 | 0 |
| core | record | 1.45 | 548,028 | 105 | 5,088 | 31,029 | 6,485 | 0 |
| core | share | 0.45 | 24,341,803 | 14,869 | 1,691 | 19,861 | 32,909 | 0 |
| core | shared | 0.37 | 1,554,137 | 1,165 | 1,811 | 15,800 | 8,212 | 0 |
| core | site | 0.45 | 7,798,601 | 4,763 | 2,521 | 32,556 | 21,545 | 0 |
| core | slot | 0.25 | 4,751,299 | 5,350 | 503 | 4,637 | 1,824 | 1 |
| core | ssh | 0.42 | 12,063,129 | 7,957 | 867 | 15,659 | 22,415 | 0 |
| core | sync | 1.45 | 8,646,535 | 1,658 | 3,518 | 32,096 | 30,890 | 0 |
| core | text | 0.45 | 12,839,020 | 7,843 | 4,279 | 36,572 | 30,672 | 0 |
| core | transfer | 0.47 | 10,871,906 | 6,361 | 1,333 | 19,486 | 20,068 | 0 |
| core | unlock | 1.07 | 36,345,667 | 9,440 | 1,954 | 21,345 | 29,497 | 0 |
| core | vault | 0.45 | 28,504,266 | 17,412 | 1,300 | 19,178 | 38,030 | 0 |
| core | wifi | 0.47 | 28,982,107 | 16,958 | 467 | 8,227 | 16,493 | 0 |
| core | zone | 0.42 | 2,742,947 | 1,802 | 1,948 | 21,708 | 17,532 | 1 |
| help | mcp | 1.18 | 6,058,425 | 1,427 | 3,069 | 37,734 | 47,928 | 1 |
| help | member | 0.31 | 105,576,928 | 95,028 | 242 | 2,908 | 7,842 | 0 |
| net | bonjour | 0.41 | 9,340,946 | 6,406 | 1,358 | 16,692 | 12,398 | 0 |
| net | cert | 0.36 | 20,282,109 | 15,673 | 1,305 | 18,641 | 14,053 | 0 |
| net | dbus | 0.29 | 111,998,196 | 107,587 | 947 | 7,147 | 2,211 | 1 |
| net | derp | 0.40 | 4,637,380 | 3,185 | 1,686 | 18,289 | 15,915 | 0 |
| net | disco | 0.40 | 4,342,367 | 2,980 | 357 | 4,172 | 4,702 | 0 |
| net | dns | 0.40 | 18,022,493 | 12,378 | 535 | 8,109 | 9,782 | 0 |
| net | fetch | 0.36 | 3,434,763 | 2,638 | 874 | 16,541 | 31,905 | 1 |
| net | frames | 0.33 | 28,118,713 | 23,992 | 1,033 | 14,384 | 13,035 | 0 |
| net | hello | 0.33 | 33,941,364 | 28,960 | 967 | 16,547 | 22,671 | 0 |
| net | node | 1.34 | 1,720,605 | 356 | 2,233 | 20,832 | 8,157 | 1 |
| net | proxy | 0.31 | 9,799,755 | 8,812 | 1,556 | 22,481 | 47,130 | 0 |
| net | relaymap | 0.39 | 26,943,819 | 19,314 | 2,031 | 23,537 | 48,936 | 0 |
| net | tcaddr | 0.38 | 95,082,097 | 70,223 | 920 | 11,486 | 12,398 | 1 |
| net | tcp | 0.39 | 12,633,626 | 9,056 | 958 | 13,774 | 16,874 | 0 |
| net | tls | 1.19 | 11,748,028 | 2,753 | 1,999 | 20,044 | 13,384 | 1 |
| net | wireguard | 0.39 | 1,414,661 | 1,014 | 671 | 7,150 | 3,822 | 0 |
| pkg | boxes | 0.25 | 12,844,218 | 14,130 | 263 | 2,665 | 3,189 | 0 |
| pkg | group | 0.25 | 32,200,778 | 35,424 | 675 | 9,036 | 19,653 | 0 |
| pkg | letters | 0.25 | 47,236,395 | 51,965 | 279 | 2,143 | 1,798 | 0 |
| pkg | mend | 0.25 | 1,121,050 | 1,233 | 311 | 3,721 | 767 | 0 |
| pkg | modules | 0.24 | 204,568 | 237 | 2,125 | 20,897 | 3,435 | 2 |
| pkg | pdftext | 0.25 | 10,649,793 | 11,703 | 740 | 9,276 | 10,785 | 0 |
| pkg | pixels | 0.25 | 2,367,884 | 2,602 | 1,114 | 11,058 | 5,111 | 0 |
| pkg | qrtext | 0.25 | 12,948,551 | 14,229 | 484 | 7,127 | 4,852 | 0 |
| pkg | round | 0.25 | 528,468 | 580 | 1,811 | 18,425 | 2,600 | 0 |
| twin | cert | 0.22 | 53,688,424 | 66,446 | 850 | 10,144 | 13,683 | 0 |
| twin | disco | 0.28 | 3,291,151 | 3,258 | 368 | 4,501 | 4,292 | 0 |
| twin | fetch | 0.28 | 23,001,969 | 22,774 | 654 | 12,286 | 31,169 | 0 |
| twin | proxy | 0.28 | 9,724,783 | 9,628 | 1,566 | 21,454 | 46,450 | 0 |
| twin | relaymap | 0.28 | 21,953,357 | 21,735 | 2,182 | 26,362 | 47,492 | 0 |
| twin | stun | 0.31 | 123,079,111 | 110,782 | 275 | 1,989 | 763 | 0 |
| twin | tcaddr | 0.31 | 75,531,096 | 67,923 | 926 | 12,451 | 12,221 | 0 |
| **all** | 64 | 30.95 | 1,296,498,663 | | | | | 10 |

Of the ten stops two are the QR reader's one fault; eight were the harness's own (above).

- **Under the address sanitizer:** the corpus of every target of `core` (27, about 169,000 inputs) and `net` (16, 37,475 inputs) once each: clean. Blood has an allocator of its own, so this sees the stack, the C side and reads past an
  argument, not every overrun inside Blood's heap; there Blood's own bounds checks stand, and one that fails is a trap. `core` is built without the checks of globals.
- **Large inputs** (`checks/fuzz/big.py`, up to 1 MiB, 460 of the kinds that make readers slow; not yet for `quick`, `record`, `backup`, `ssh`): the slowest were tried at several sizes, and none grows faster than its length where an app can reach it.
  `relaymap.Fetch` does (900 KB of one-byte chunks at once: 4.7 s), but its caller hands it 16 KB at a time. A CSV of commas alone takes Blood 28 times the Rust's time, 0.29 s a MB; files of logins take less than the Rust's.

- **The QR and barcode reader** (`pkg_zxing`) beside ZXing 3.5.3 (`pkg/compare.sh`, with `checks/packages/zxing`'s own reader): the port as it is, 1,165 pictures by all six of the app's calls, 6,990 answers the same; then the fault above, on pictures
  found later. In 20 of the 5,528 pictures tried on the mended port the licence's call read a text, so PDF417 in a picture is hardly reached. One clean code the port draws and does not read, the original does not read either.

## Looser than the original

`blood/net` beside Go, and D-Bus. The compared text of what both take is the same but for the first two.

| Parser | What Blood does | Matters? |
|---|---|---|
| relay map | of a name given twice in one object it takes the first, Go the last | the map's server is known by its certificate |
| relay map | takes a region listed under a name that is no number, and goes by the number inside | no |
| relay map over HTTP | takes `200x` for 200, and headers Go finds malformed | no: one answer a connection |
| certificates | takes odd names, and damaged extensions it does not use when they are not critical | no: names are compared byte by byte, and only the ones it uses decide |
| proxy setting | `::1:3128` without brackets: Blood asks a proxy of that name, Go none | a mistyped setting: no way out here, a direct one there |
| D-Bus on Linux (`ui_shell/dbus/wire`) | takes a message whose path is no path, or was sent as a plain text. No original beside it: by the specification's rule | no: the bus itself refuses such a message before the app sees it |

Addresses, STUN and disco: no difference. `NO_PROXY`'s rules: none.

## Not fuzzed

- Native host and `vulti-mcp` as programs, the agent's network side (`agent_net`), the app's own notes, the packed translations.
- Pictures with a key in them (`picture_key`), emergency keys (slow by design), what a locked device seals into the activity box.
- DNS, DERP, WireGuard, TCP and TLS beside an original: `checks/net/*` do that on inputs of their own, not on this corpus.
- TLS after a finished handshake, and with X25519MLKEM768; the TLS server, which no app uses.
- The card reader with a hostile photo or model, only its parts between the networks; PDF417 in a picture but for a few; iroh's QUIC beside an original, its certificates' TLS, and its layers `node`, `stream`, `server` and `datagram`, which no app uses yet.
- arm64, macOS, the fork's compiler, the built-in back end: this is upstream's 0.0.22 and 0.0.23 with clang on x86-64 alone.
- Time as a side channel: other sessions'.
