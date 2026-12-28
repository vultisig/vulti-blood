# Fuzzing: what ran and what it found

An experiment: nothing ships, no cryptographer has reviewed it. Linux x86-64, 4 cores, clang 18. How: `checks/fuzz/README.md`. Entry points: `surfaces.md`.

**One fault, in the port alone: the QR reader stops on a picture** (`zxing.find.points`, desktop, "every code in a picture"). Where three corners make a grid whose points run off to infinity, the row's middle points reach
`Matrix.at` as 2^63-1 and `y * row` overflows: `trap: integer_overflow` at `bits.blood:69`. ZXing answers "no code": Java's ints stop at 2^31-1 and wrap. Smallest input so far: `checks/fuzz/found/modules/far-point` (177 bytes), run by
`checks/fuzz/found.sh`, **red today**. With Java's arithmetic (32 bits, saturated, then wrapping) in a copy it is green, 5,528 of the fuzzer's pictures by six calls (33,168 answers) are ZXing's, and 47,602 further inputs find nothing more. The port itself is not changed: it is the packages session's.

Apart from that: no crash, trap, hang or memory fault, and no difference from the Rust, in 983 million inputs and 22.6 core hours. That is little for the crypto targets, which take some 100 to 1,700 a second.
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
| the network packages | **7 of 8** | 3 among the seeds (one is a parser that never ends), 4 by search, each in under 2,500 inputs |

- **The one missed:** a length no longer checked in a DNS record (NSEC). Blood then takes a packet it should refuse and nothing traps, so only an original beside it would show it, and DNS has none here.
- It was not so at once. Three of the core's faults were missed first, by a target that asked too much at a time, one without a seed of its kind, and one that sealed a single message a session; one was called caught
  when the program had only failed to start. In the network two were missed: TCP packets never had a right checksum, and the proxy had no original. All are mended and were run again.

## Runs

"Edges": of the coverage in both sides together. "Corpus": inputs kept. "Stops": times it stopped on something.

2026-12-27T17:56:00 to 2026-12-28T00:37:32 UTC

| Program | Target | Core hours | Inputs | A second | Edges | Features | Corpus | Stops |
|---|---|--:|--:|--:|--:|--:|--:|--:|
| app | browser | 0.22 | 20,332,090 | 25,163 | 3,194 | 34,958 | 23,596 | 0 |
| core | activitybox | 0.09 | 8,995,391 | 27,094 | 72 | 428 | 140 | 0 |
| core | backup | 1.04 | 1,061,906 | 282 | 1,677 | 17,500 | 7,316 | 0 |
| core | backuphead | 0.13 | 12,773,687 | 28,197 | 82 | 784 | 1,747 | 0 |
| core | barcode | 0.37 | 9,355,753 | 6,961 | 1,060 | 16,345 | 25,254 | 0 |
| core | codefile | 0.35 | 9,198,998 | 7,220 | 2,574 | 37,060 | 40,479 | 0 |
| core | csv | 0.35 | 2,442,506 | 1,918 | 3,695 | 39,040 | 20,797 | 0 |
| core | dealing | 1.02 | 6,131,940 | 1,670 | 1,173 | 15,395 | 16,335 | 0 |
| core | handshake | 1.04 | 1,630,372 | 433 | 2,046 | 18,604 | 7,677 | 0 |
| core | hidden | 0.09 | 8,002,298 | 24,030 | 174 | 1,132 | 1,039 | 0 |
| core | log | 0.35 | 19,343,751 | 15,171 | 1,826 | 22,065 | 31,499 | 0 |
| core | note | 0.27 | 1,193,083 | 1,228 | 1,155 | 12,040 | 6,850 | 0 |
| core | otp | 0.37 | 9,021,675 | 6,712 | 1,505 | 23,104 | 35,069 | 0 |
| core | package | 0.30 | 1,212,212 | 1,140 | 1,789 | 14,861 | 7,795 | 0 |
| core | pairtext | 0.32 | 23,130,570 | 20,061 | 957 | 16,380 | 16,157 | 0 |
| core | printed | 0.35 | 3,900,638 | 3,138 | 1,656 | 22,806 | 26,579 | 0 |
| core | quick | 0.35 | 3,868,921 | 3,036 | 2,100 | 19,896 | 16,102 | 0 |
| core | record | 1.05 | 407,596 | 108 | 4,971 | 30,781 | 5,668 | 0 |
| core | share | 0.35 | 17,941,253 | 14,093 | 1,691 | 19,728 | 28,931 | 0 |
| core | shared | 0.27 | 1,145,934 | 1,181 | 1,802 | 15,671 | 6,880 | 0 |
| core | site | 0.35 | 6,387,465 | 5,017 | 2,516 | 31,847 | 19,159 | 0 |
| core | slot | 0.15 | 2,564,057 | 4,893 | 503 | 4,637 | 1,693 | 1 |
| core | ssh | 0.32 | 9,484,505 | 8,233 | 864 | 15,180 | 20,483 | 0 |
| core | sync | 1.05 | 6,447,543 | 1,712 | 3,452 | 31,714 | 26,340 | 0 |
| core | text | 0.35 | 9,484,898 | 7,450 | 4,279 | 36,572 | 28,492 | 0 |
| core | transfer | 0.37 | 9,213,668 | 6,850 | 1,297 | 18,466 | 16,408 | 0 |
| core | unlock | 0.67 | 22,124,077 | 9,195 | 1,951 | 21,140 | 21,805 | 0 |
| core | vault | 0.35 | 21,411,368 | 16,819 | 1,299 | 19,022 | 34,157 | 0 |
| core | wifi | 0.37 | 21,352,530 | 15,875 | 467 | 8,227 | 15,316 | 0 |
| core | zone | 0.32 | 2,090,819 | 1,805 | 1,947 | 21,438 | 14,787 | 1 |
| help | mcp | 0.84 | 4,529,166 | 1,489 | 3,057 | 36,749 | 38,573 | 1 |
| help | member | 0.22 | 79,039,421 | 97,821 | 242 | 2,901 | 7,217 | 0 |
| net | bonjour | 0.30 | 7,878,492 | 7,201 | 1,355 | 16,389 | 9,888 | 0 |
| net | cert | 0.26 | 15,790,026 | 16,978 | 1,295 | 18,107 | 12,867 | 0 |
| net | dbus | 0.20 | 84,668,072 | 114,726 | 938 | 7,031 | 2,074 | 1 |
| net | derp | 0.30 | 3,677,984 | 3,368 | 1,656 | 17,215 | 13,829 | 0 |
| net | disco | 0.30 | 3,292,440 | 3,012 | 357 | 4,172 | 3,706 | 0 |
| net | dns | 0.30 | 14,176,758 | 12,982 | 535 | 8,109 | 8,020 | 0 |
| net | fetch | 0.26 | 3,151,323 | 3,359 | 874 | 16,265 | 25,793 | 1 |
| net | frames | 0.22 | 20,264,545 | 25,079 | 1,027 | 14,207 | 10,775 | 0 |
| net | hello | 0.22 | 24,294,315 | 30,067 | 966 | 16,464 | 18,421 | 0 |
| net | node | 0.94 | 1,386,083 | 410 | 2,204 | 20,387 | 7,331 | 1 |
| net | proxy | 0.22 | 7,685,090 | 9,511 | 1,556 | 22,344 | 41,306 | 0 |
| net | relaymap | 0.29 | 21,022,062 | 20,389 | 2,017 | 23,226 | 41,436 | 0 |
| net | tcaddr | 0.28 | 70,626,570 | 71,339 | 880 | 10,863 | 10,909 | 1 |
| net | tcp | 0.29 | 9,536,433 | 9,249 | 957 | 13,637 | 14,468 | 0 |
| net | tls | 0.85 | 8,699,414 | 2,840 | 1,986 | 19,439 | 11,537 | 1 |
| net | wireguard | 0.29 | 1,135,488 | 1,101 | 663 | 7,150 | 3,444 | 0 |
| pkg | boxes | 0.17 | 9,555,776 | 15,768 | 263 | 2,665 | 2,149 | 0 |
| pkg | group | 0.17 | 23,990,278 | 39,587 | 675 | 8,976 | 15,700 | 0 |
| pkg | letters | 0.17 | 36,868,471 | 60,839 | 279 | 2,087 | 1,138 | 0 |
| pkg | mend | 0.17 | 659,315 | 1,087 | 311 | 3,721 | 661 | 0 |
| pkg | modules | 0.16 | 156,477 | 279 | 2,085 | 20,897 | 3,091 | 2 |
| pkg | pdftext | 0.17 | 7,863,871 | 12,955 | 740 | 8,863 | 8,902 | 0 |
| pkg | pixels | 0.17 | 1,640,954 | 2,703 | 1,081 | 8,486 | 3,658 | 0 |
| pkg | qrtext | 0.17 | 8,590,738 | 14,152 | 484 | 6,993 | 4,013 | 0 |
| pkg | round | 0.17 | 400,586 | 659 | 1,791 | 17,926 | 2,273 | 0 |
| twin | cert | 0.17 | 40,744,862 | 67,235 | 850 | 9,943 | 12,504 | 0 |
| twin | disco | 0.22 | 2,647,649 | 3,276 | 368 | 4,501 | 3,737 | 0 |
| twin | fetch | 0.22 | 19,211,874 | 23,777 | 654 | 12,286 | 28,099 | 0 |
| twin | proxy | 0.22 | 7,901,214 | 9,778 | 1,564 | 21,454 | 42,495 | 0 |
| twin | relaymap | 0.22 | 18,928,654 | 23,426 | 2,169 | 25,668 | 43,157 | 0 |
| twin | stun | 0.22 | 94,527,671 | 116,989 | 275 | 1,975 | 604 | 0 |
| twin | tcaddr | 0.22 | 56,522,890 | 69,867 | 919 | 11,948 | 10,991 | 0 |
| **all** | 64 | 22.64 | 982,716,466 | | | | | 10 |

Of the ten stops two are the QR reader's one fault; eight were the harness's own (above).

- **Under the address sanitizer:** the corpus of every target of `core` (27, about 169,000 inputs) and `net` (16, 37,475 inputs) once each: clean. Blood has an allocator of its own, so this sees the stack, the C side and reads past an
  argument, not every overrun inside Blood's heap; there Blood's own bounds checks stand, and one that fails is a trap. `core` is built without the checks of globals.
- **Large inputs** (`checks/fuzz/big.py`, up to 1 MiB, 460 of the kinds that make readers slow; not yet for `quick`, `record`, `backup`, `ssh`): the slowest were tried at several sizes, and none grows faster than its length where an app can reach it.
  `relaymap.Fetch` does (900 KB of one-byte chunks at once: 4.7 s), but its caller hands it 16 KB at a time. A CSV of commas alone takes Blood 28 times the Rust's time, 0.29 s a MB; files of logins take less than the Rust's.

- **The QR and barcode reader** (`pkg_zxing`) beside ZXing 3.5.3 (`pkg/compare.sh`, with `checks/packages/zxing`'s own reader): the port as it is, 1,165 pictures by all six of the app's calls, 6,990 answers the same; then the fault above, on pictures
  found later. In 20 of the 5,528 pictures tried on the mended copy the licence's call read a text, so PDF417 in a picture is hardly reached. One clean code the port draws and does not read, the original does not read either.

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
- The card reader with a hostile photo or model, only its parts between the networks; PDF417 in a picture but for a few; iroh in Blood, which is being written.
- arm64, macOS, the fork's compiler, the built-in back end: this is upstream's 0.0.22 and 0.0.23 with clang on x86-64 alone.
- Time as a side channel: other sessions'.
