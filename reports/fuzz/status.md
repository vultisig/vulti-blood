# Fuzzing: what ran and what it found

An experiment: nothing ships, no cryptographer has reviewed it. Linux x86-64, 4 cores, clang 18. How: `checks/fuzz/README.md`. Entry points: `surfaces.md`.

**No crash, no trap, no hang, no memory fault, and no difference from the Rust so far.** The first day: 639 million inputs in 15.1 core hours. That is little for the crypto targets, which take some 100 to 1,700 a second.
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

2026-12-27T17:56:00 to 2026-12-27T22:38:17 UTC

| Program | Target | Core hours | Inputs | A second | Edges | Features | Corpus | Stops |
|---|---|--:|--:|--:|--:|--:|--:|--:|
| app | browser | 0.14 | 13,921,564 | 27,567 | 3,178 | 33,817 | 16,573 | 0 |
| core | activitybox | 0.08 | 6,978,691 | 25,103 | 67 | 397 | 127 | 0 |
| core | backup | 0.71 | 699,794 | 273 | 1,660 | 16,592 | 5,960 | 0 |
| core | backuphead | 0.11 | 11,044,059 | 27,679 | 76 | 755 | 1,728 | 0 |
| core | barcode | 0.26 | 6,572,868 | 6,992 | 1,051 | 15,943 | 19,484 | 0 |
| core | codefile | 0.27 | 7,040,390 | 7,250 | 2,567 | 36,266 | 34,012 | 0 |
| core | csv | 0.27 | 1,784,981 | 1,840 | 3,666 | 37,938 | 17,010 | 0 |
| core | dealing | 0.69 | 4,072,819 | 1,650 | 1,150 | 14,143 | 11,953 | 0 |
| core | handshake | 0.71 | 1,078,643 | 421 | 2,034 | 18,267 | 6,661 | 0 |
| core | hidden | 0.08 | 6,516,235 | 23,439 | 168 | 1,132 | 915 | 0 |
| core | log | 0.27 | 14,926,175 | 15,356 | 1,793 | 21,489 | 26,247 | 0 |
| core | note | 0.19 | 804,730 | 1,204 | 1,128 | 11,182 | 5,607 | 0 |
| core | otp | 0.26 | 6,183,890 | 6,578 | 1,498 | 22,868 | 29,209 | 0 |
| core | package | 0.21 | 822,536 | 1,083 | 1,789 | 13,887 | 6,457 | 0 |
| core | pairtext | 0.24 | 18,049,198 | 21,234 | 951 | 15,875 | 13,131 | 0 |
| core | printed | 0.26 | 2,976,619 | 3,166 | 1,642 | 20,435 | 21,285 | 0 |
| core | quick | 0.27 | 2,837,712 | 2,922 | 2,089 | 19,896 | 14,252 | 0 |
| core | record | 0.71 | 272,872 | 106 | 4,957 | 29,647 | 4,635 | 0 |
| core | share | 0.27 | 13,473,491 | 13,890 | 1,682 | 19,306 | 24,989 | 0 |
| core | shared | 0.19 | 773,909 | 1,160 | 1,793 | 15,180 | 5,447 | 0 |
| core | site | 0.27 | 4,668,760 | 4,813 | 2,495 | 31,431 | 16,818 | 0 |
| core | slot | 0.06 | 1,085,292 | 4,910 | 503 | 4,637 | 1,195 | 1 |
| core | ssh | 0.24 | 6,811,825 | 8,023 | 852 | 15,121 | 18,738 | 0 |
| core | sync | 0.71 | 4,353,339 | 1,700 | 3,418 | 30,920 | 21,222 | 0 |
| core | text | 0.27 | 7,439,001 | 7,669 | 4,279 | 36,572 | 25,629 | 0 |
| core | transfer | 0.26 | 6,002,937 | 6,379 | 1,280 | 17,768 | 13,502 | 0 |
| core | unlock | 0.33 | 10,245,663 | 8,516 | 1,925 | 20,558 | 12,538 | 0 |
| core | vault | 0.27 | 16,181,863 | 16,682 | 1,291 | 18,225 | 29,079 | 0 |
| core | wifi | 0.26 | 13,889,547 | 14,760 | 461 | 8,136 | 13,752 | 0 |
| core | zone | 0.24 | 1,498,286 | 1,752 | 1,937 | 20,986 | 12,031 | 1 |
| help | mcp | 0.51 | 2,834,258 | 1,542 | 3,047 | 33,633 | 26,988 | 1 |
| help | member | 0.14 | 42,813,404 | 84,779 | 242 | 2,889 | 5,452 | 0 |
| net | bonjour | 0.22 | 6,341,679 | 8,017 | 1,349 | 15,613 | 7,647 | 0 |
| net | cert | 0.17 | 12,333,142 | 19,670 | 1,258 | 16,163 | 10,886 | 0 |
| net | dbus | 0.12 | 48,664,918 | 111,873 | 932 | 6,870 | 1,917 | 1 |
| net | derp | 0.22 | 2,556,522 | 3,240 | 1,641 | 16,625 | 11,307 | 0 |
| net | disco | 0.22 | 2,337,208 | 2,958 | 351 | 3,998 | 2,589 | 0 |
| net | dns | 0.22 | 10,454,145 | 13,249 | 535 | 7,879 | 5,836 | 0 |
| net | fetch | 0.18 | 2,886,897 | 4,546 | 873 | 16,008 | 19,204 | 1 |
| net | frames | 0.14 | 14,679,645 | 29,068 | 1,024 | 13,582 | 6,475 | 0 |
| net | hello | 0.14 | 15,877,800 | 31,441 | 965 | 16,343 | 13,460 | 0 |
| net | node | 0.60 | 961,566 | 441 | 2,174 | 18,324 | 5,870 | 1 |
| net | proxy | 0.14 | 5,142,789 | 10,183 | 1,553 | 22,051 | 32,979 | 0 |
| net | relaymap | 0.20 | 16,532,467 | 22,709 | 2,016 | 22,278 | 34,164 | 0 |
| net | tcaddr | 0.19 | 42,274,844 | 61,535 | 880 | 10,528 | 9,556 | 1 |
| net | tcp | 0.20 | 7,106,685 | 9,761 | 956 | 13,417 | 12,379 | 0 |
| net | tls | 0.52 | 5,147,653 | 2,767 | 1,953 | 18,662 | 9,534 | 1 |
| net | wireguard | 0.20 | 806,047 | 1,107 | 661 | 6,871 | 2,717 | 0 |
| pkg | boxes | 0.08 | 5,252,278 | 17,334 | 263 | 2,571 | 1,354 | 0 |
| pkg | group | 0.08 | 12,441,092 | 41,059 | 675 | 8,380 | 10,246 | 0 |
| pkg | letters | 0.08 | 14,855,077 | 49,026 | 279 | 2,087 | 911 | 0 |
| pkg | mend | 0.08 | 291,085 | 960 | 311 | 3,707 | 531 | 0 |
| pkg | modules | 0.08 | 107,389 | 354 | 2,062 | 20,392 | 2,601 | 0 |
| pkg | pdftext | 0.08 | 3,472,296 | 11,459 | 739 | 8,863 | 5,306 | 0 |
| pkg | pixels | 0.08 | 843,772 | 2,784 | 678 | 6,459 | 2,429 | 0 |
| pkg | qrtext | 0.08 | 5,203,339 | 17,172 | 484 | 6,776 | 2,843 | 0 |
| pkg | round | 0.08 | 238,969 | 788 | 1,742 | 16,142 | 1,857 | 0 |
| twin | cert | 0.11 | 28,097,391 | 69,547 | 801 | 8,916 | 10,530 | 0 |
| twin | disco | 0.14 | 1,665,685 | 3,298 | 368 | 4,475 | 2,619 | 0 |
| twin | fetch | 0.14 | 12,853,027 | 25,451 | 653 | 12,286 | 22,316 | 0 |
| twin | proxy | 0.14 | 5,807,069 | 11,499 | 1,555 | 21,330 | 34,733 | 0 |
| twin | relaymap | 0.14 | 13,292,406 | 26,321 | 2,158 | 24,940 | 35,770 | 0 |
| twin | stun | 0.14 | 64,882,401 | 128,480 | 275 | 1,970 | 434 | 0 |
| twin | tcaddr | 0.14 | 37,120,723 | 73,506 | 893 | 11,552 | 9,737 | 0 |
| **all** | 64 | 15.13 | 639,183,357 | | | | | 8 |

All eight stops were the harness's own (above).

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
- Pictures with a key in them (`picture_key`), emergency keys (slow by design), what a locked device seals into the activity box.
- DNS, DERP, WireGuard, TCP and TLS beside an original: `checks/net/*` do that on inputs of their own, not on this corpus.
- TLS after a finished handshake, and with X25519MLKEM768; the TLS server, which no app uses.
- The card reader with a hostile photo or model, only its parts between the networks; PDF417 in a picture; iroh in Blood, which is being written.
- arm64, macOS, the fork's compiler, the built-in back end: this is upstream's 0.0.22 and 0.0.23 with clang on x86-64 alone.
- Time as a side channel: other sessions'.
