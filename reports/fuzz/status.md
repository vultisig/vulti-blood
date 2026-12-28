# Fuzzing: what ran and what it found

An experiment: nothing ships, no cryptographer has reviewed it. Linux x86-64, 4 cores, clang 18. How: `checks/fuzz/README.md`. Entry points: `surfaces.md`.

**One fault, in the port alone, now mended: the QR reader stopped on a picture** (`zxing.find.points`, desktop, "every code in a picture"). Where three corners make a grid whose points run off to infinity, the row's middle points reach
`Matrix.at` as 2^63-1 and `y * row` overflows: `trap: integer_overflow` at `bits.blood:69`. ZXing answers "no code": Java's ints stop at 2^31-1 and wrap. Smallest input so far: `checks/fuzz/found/modules/far-point` (177 bytes), run by
`checks/fuzz/found.sh`. **Mended by the packages session in `a9b6e79f3`** with Java's 32-bit steps: the input was red before and is green now, and 5,528 of the fuzzer's pictures by six calls (33,168 answers) are ZXing's.

Apart from that: no crash, trap, hang or memory fault, and no difference from the Rust, in 1,277 million inputs and 29.9 core hours. That is little for the crypto targets, which take some 100 to 1,700 a second.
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

2026-12-27T17:56:00 to 2026-12-28T02:36:33 UTC

| Program | Target | Core hours | Inputs | A second | Edges | Features | Corpus | Stops |
|---|---|--:|--:|--:|--:|--:|--:|--:|
| app | browser | 0.31 | 28,206,958 | 25,388 | 3,203 | 35,471 | 29,390 | 0 |
| core | activitybox | 0.11 | 10,793,369 | 27,962 | 72 | 428 | 150 | 0 |
| core | backup | 1.38 | 1,381,946 | 278 | 1,711 | 18,083 | 8,836 | 0 |
| core | backuphead | 0.14 | 14,475,974 | 28,552 | 82 | 784 | 1,764 | 0 |
| core | barcode | 0.46 | 11,624,825 | 7,058 | 1,060 | 16,384 | 28,534 | 0 |
| core | codefile | 0.44 | 11,609,572 | 7,361 | 2,615 | 38,101 | 46,018 | 0 |
| core | csv | 0.44 | 3,104,076 | 1,969 | 3,730 | 39,040 | 23,603 | 0 |
| core | dealing | 1.35 | 8,053,185 | 1,652 | 1,177 | 15,609 | 18,729 | 0 |
| core | handshake | 1.38 | 2,134,901 | 430 | 2,047 | 18,895 | 9,002 | 0 |
| core | hidden | 0.11 | 9,440,438 | 24,393 | 174 | 1,132 | 1,151 | 0 |
| core | log | 0.44 | 24,523,803 | 15,531 | 1,845 | 22,457 | 35,458 | 0 |
| core | note | 0.35 | 1,542,708 | 1,210 | 1,163 | 12,914 | 7,971 | 0 |
| core | otp | 0.46 | 11,100,790 | 6,740 | 1,505 | 23,305 | 38,551 | 0 |
| core | package | 0.38 | 1,580,192 | 1,156 | 1,789 | 14,861 | 8,564 | 0 |
| core | pairtext | 0.40 | 26,656,675 | 18,308 | 960 | 16,818 | 18,563 | 0 |
| core | printed | 0.43 | 4,785,693 | 3,095 | 1,683 | 23,283 | 29,915 | 0 |
| core | quick | 0.44 | 4,762,984 | 3,020 | 2,102 | 20,704 | 18,363 | 0 |
| core | record | 1.38 | 527,049 | 106 | 4,998 | 31,029 | 6,404 | 0 |
| core | share | 0.44 | 23,172,322 | 14,703 | 1,691 | 19,861 | 32,293 | 0 |
| core | shared | 0.35 | 1,500,061 | 1,178 | 1,811 | 15,800 | 8,070 | 0 |
| core | site | 0.44 | 7,682,597 | 4,874 | 2,521 | 32,556 | 21,218 | 0 |
| core | slot | 0.23 | 4,475,562 | 5,411 | 503 | 4,637 | 1,753 | 1 |
| core | ssh | 0.40 | 11,744,844 | 8,072 | 867 | 15,404 | 22,020 | 0 |
| core | sync | 1.38 | 8,337,764 | 1,677 | 3,455 | 32,096 | 30,067 | 0 |
| core | text | 0.44 | 12,528,451 | 7,949 | 4,279 | 36,572 | 30,160 | 0 |
| core | transfer | 0.46 | 10,613,152 | 6,440 | 1,333 | 19,229 | 19,521 | 0 |
| core | unlock | 1.00 | 34,923,998 | 9,676 | 1,954 | 21,333 | 28,559 | 0 |
| core | vault | 0.44 | 27,605,236 | 17,516 | 1,300 | 19,178 | 37,669 | 0 |
| core | wifi | 0.46 | 28,434,808 | 17,254 | 467 | 8,227 | 16,178 | 0 |
| core | zone | 0.41 | 2,644,724 | 1,810 | 1,948 | 21,708 | 17,247 | 1 |
| help | mcp | 1.18 | 6,058,425 | 1,427 | 3,069 | 37,734 | 47,928 | 1 |
| help | member | 0.31 | 105,576,928 | 95,028 | 242 | 2,908 | 7,842 | 0 |
| net | bonjour | 0.39 | 9,135,700 | 6,539 | 1,358 | 16,692 | 12,022 | 0 |
| net | cert | 0.34 | 19,755,126 | 16,022 | 1,305 | 18,612 | 13,918 | 0 |
| net | dbus | 0.29 | 111,998,196 | 107,587 | 947 | 7,147 | 2,211 | 1 |
| net | derp | 0.39 | 4,512,446 | 3,234 | 1,686 | 18,289 | 15,726 | 0 |
| net | disco | 0.39 | 4,192,144 | 3,002 | 357 | 4,172 | 4,515 | 0 |
| net | dns | 0.39 | 17,260,598 | 12,373 | 535 | 8,109 | 9,645 | 0 |
| net | fetch | 0.34 | 3,392,622 | 2,733 | 874 | 16,541 | 31,338 | 1 |
| net | frames | 0.31 | 26,273,507 | 23,648 | 1,030 | 14,384 | 12,779 | 0 |
| net | hello | 0.31 | 32,376,705 | 29,141 | 967 | 16,547 | 22,131 | 0 |
| net | node | 1.27 | 1,680,891 | 366 | 2,232 | 20,832 | 8,097 | 1 |
| net | proxy | 0.31 | 9,799,755 | 8,812 | 1,556 | 22,481 | 47,130 | 0 |
| net | relaymap | 0.37 | 26,501,617 | 19,866 | 2,031 | 23,226 | 48,395 | 0 |
| net | tcaddr | 0.36 | 92,331,746 | 71,408 | 913 | 11,256 | 11,948 | 1 |
| net | tcp | 0.37 | 12,203,109 | 9,147 | 958 | 13,740 | 16,378 | 0 |
| net | tls | 1.19 | 11,748,028 | 2,753 | 1,999 | 20,044 | 13,384 | 1 |
| net | wireguard | 0.37 | 1,378,358 | 1,033 | 667 | 7,150 | 3,783 | 0 |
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
| **all** | 64 | 29.93 | 1,276,516,154 | | | | | 10 |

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
- The card reader with a hostile photo or model, only its parts between the networks; PDF417 in a picture but for a few; iroh in Blood, which is being written.
- arm64, macOS, the fork's compiler, the built-in back end: this is upstream's 0.0.22 and 0.0.23 with clang on x86-64 alone.
- Time as a side channel: other sessions'.
