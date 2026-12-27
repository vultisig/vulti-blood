# Fuzzing: what ran and what it found

An experiment: nothing ships, no cryptographer has reviewed it. Linux x86-64, 4 cores, clang 18. How: `checks/fuzz/README.md`. Entry points: `surfaces.md`.

**No crash, no trap, no hang, no memory fault, and no difference from the Rust so far.** The runs are hours old, not days: the table says how young each is.
Four parsers of `blood/net` take a little more than the originals do; none of it matters by what I can see (below).

**Stops looked at and found to be the harness's own** (each mended, and what it asks made exact): a password "nobody granted" that the same input had stored itself; a timer "never done" that was a packet waiting to be sent;
a TCP answer to a sender I had not expected; a clean QR code that is not read, by the original neither.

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

2026-12-27T17:56:00 to 2026-12-27T18:45:30 UTC

| Program | Target | Core hours | Inputs | A second | Edges | Features | Corpus | Stops |
|---|---|--:|--:|--:|--:|--:|--:|--:|
| core | activitybox | 0.04 | 3,548,750 | 23,347 | 61 | 347 | 45 | 0 |
| core | backup | 0.04 | 30,217 | 198 | 1,454 | 13,793 | 1,539 | 0 |
| core | backuphead | 0.08 | 6,844,357 | 25,070 | 70 | 715 | 1,711 | 0 |
| core | barcode | 0.09 | 2,195,838 | 6,574 | 1,038 | 15,430 | 9,246 | 0 |
| core | codefile | 0.08 | 2,194,560 | 8,009 | 2,550 | 30,243 | 14,328 | 0 |
| core | csv | 0.08 | 424,305 | 1,554 | 3,527 | 33,257 | 7,413 | 0 |
| core | dealing | 0.02 | 37,575 | 606 | 861 | 9,915 | 2,225 | 0 |
| core | handshake | 0.04 | 41,383 | 272 | 1,974 | 4,324 | 956 | 0 |
| core | hidden | 0.04 | 3,098,834 | 20,387 | 163 | 1,079 | 681 | 0 |
| core | log | 0.08 | 2,264,050 | 8,262 | 1,674 | 17,418 | 9,638 | 0 |
| core | note | 0.02 | 76,017 | 1,246 | 963 | 1,799 | 725 | 0 |
| core | otp | 0.09 | 2,463,415 | 7,375 | 1,485 | 21,538 | 18,138 | 0 |
| core | package | 0.04 | 92,489 | 608 | 1,789 | 13,741 | 2,072 | 0 |
| core | pairtext | 0.04 | 2,686,089 | 17,671 | 896 | 2,161 | 8,217 | 0 |
| core | printed | 0.09 | 836,897 | 2,505 | 1,547 | 20,435 | 10,930 | 0 |
| core | quick | 0.08 | 690,826 | 2,521 | 1,967 | 17,558 | 6,442 | 0 |
| core | record | 0.04 | 5,689 | 37 | 4,957 | 23,616 | 809 | 0 |
| core | share | 0.08 | 2,471,651 | 9,053 | 1,640 | 17,187 | 9,837 | 0 |
| core | shared | 0.02 | 74,540 | 1,221 | 1,647 | 3,801 | 734 | 0 |
| core | site | 0.08 | 1,735,530 | 6,357 | 2,453 | 8,356 | 6,711 | 0 |
| core | ssh | 0.04 | 1,242,821 | 8,176 | 833 | 13,617 | 11,551 | 0 |
| core | sync | 0.04 | 216,447 | 1,414 | 3,046 | 21,718 | 4,370 | 0 |
| core | text | 0.08 | 1,742,686 | 6,383 | 4,279 | 36,572 | 19,199 | 0 |
| core | transfer | 0.09 | 1,776,575 | 5,319 | 1,264 | 16,955 | 8,891 | 0 |
| core | vault | 0.08 | 2,337,405 | 8,561 | 1,245 | 16,431 | 9,358 | 0 |
| core | wifi | 0.09 | 5,374,941 | 16,092 | 459 | 7,639 | 9,289 | 0 |
| core | zone | 0.09 | 623,240 | 1,865 | 1,928 | 20,340 | 7,069 | 0 |
| net | bonjour | 0.05 | 1,922,436 | 10,448 | 1,314 | 14,000 | 3,547 | 0 |
| net | cert | 0.03 | 2,862,684 | 23,464 | 1,125 | 12,133 | 2,582 | 0 |
| net | derp | 0.05 | 520,785 | 2,845 | 1,539 | 11,748 | 3,252 | 0 |
| net | disco | 0.05 | 495,461 | 2,707 | 335 | 3,296 | 825 | 0 |
| net | dns | 0.05 | 3,701,747 | 20,228 | 528 | 1,892 | 1,044 | 0 |
| net | fetch | 0.03 | 1,328,139 | 10,886 | 843 | 12,608 | 3,106 | 0 |
| net | node | 0.05 | 86,323 | 469 | 1,867 | 12,278 | 1,144 | 0 |
| net | relaymap | 0.03 | 3,317,435 | 27,192 | 1,774 | 16,592 | 8,384 | 0 |
| net | tcaddr | 0.03 | 8,028,453 | 65,806 | 863 | 9,328 | 2,534 | 0 |
| net | tcp | 0.03 | 1,720,587 | 14,103 | 923 | 8,634 | 4,566 | 0 |
| net | tls | 0.03 | 305,025 | 2,500 | 1,775 | 13,579 | 2,618 | 0 |
| net | wireguard | 0.03 | 128,856 | 1,056 | 581 | 5,144 | 884 | 0 |
| **all** | 39 | 2.16 | 69,545,058 | | | | | 0 |

- **Under the address sanitizer:** the corpus of every target of `core` (27, about 169,000 inputs) and `net` (16, 37,475 inputs) once each: clean. Blood has an allocator of its own, so this sees the stack, the C side and reads past an
  argument, not every overrun inside Blood's heap; there Blood's own bounds checks stand, and one that fails is a trap. `core` is built without the checks of globals.
- **Large inputs** (`checks/fuzz/big.py`, up to 1 MiB, 460 of the kinds that make readers slow; not yet for `quick`, `record`, `backup`, `ssh`): the slowest were tried at several sizes, and none grows faster than its length where an app can reach it.
  `relaymap.Fetch` does (900 KB of one-byte chunks at once: 4.7 s), but its caller hands it 16 KB at a time. A CSV of commas alone takes Blood 28 times the Rust's time, 0.29 s a MB; files of logins take less than the Rust's.

- **The QR and barcode reader** (`pkg_zxing`) beside ZXing 3.5.3 (`pkg/compare.sh`, with `checks/packages/zxing`'s own reader): 1,165 pictures the fuzzer made, each by all six of the app's calls: 6,990 answers, all the same. The one
  thing that stopped it, a clean code the port draws and does not read, the original does not read either. No picture held a licence's code (PDF417): that way is only fuzzed from its codewords on.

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
- Pictures with a key in them (`picture_key`), emergency keys (slow by design), unlock pieces, vault slots, what a locked device seals into the activity box.
- DNS, DERP, WireGuard, TCP and TLS beside an original: `checks/net/*` do that on inputs of their own, not on this corpus.
- TLS after a finished handshake, and with X25519MLKEM768; the TLS server, which no app uses.
- The card reader with a hostile photo or model, only its parts between the networks; PDF417 in a picture; iroh in Blood, which is being written.
- arm64, macOS, the fork's compiler, the built-in back end: this is upstream's 0.0.22 and 0.0.23 with clang on x86-64 alone.
- Time as a side channel: other sessions'.
