# Fuzzing: what ran and what it found

An experiment: nothing ships, no cryptographer has reviewed it. Linux x86-64, 4 cores, clang 18. How: `checks/fuzz/README.md`. Entry points: `surfaces.md`.

**No crash, no trap, no hang, no memory fault, and no difference from the Rust so far.** The first day: 303 million inputs in 7.8 core hours. That is little for the crypto targets, which take some 100 to 1,500 a second.
Four parsers of `blood/net` take a little more than the originals do; none of it matters by what I can see (below).

**Stops looked at and found to be the harness's own** (each mended, and what it asks made exact): a password "nobody granted" that the same input had stored itself; a timer "never done" that was a packet waiting to be sent;
a TCP answer to a sender I had not expected; an address that leaves out a relay's name, as tailcat's own do; a line past a limit, cut otherwise; an alarm that looked at the test's own clock; a clean QR code that is not read, by the original neither.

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

2026-12-27T17:56:00 to 2026-12-27T20:43:18 UTC

| Program | Target | Core hours | Inputs | A second | Edges | Features | Corpus | Stops |
|---|---|--:|--:|--:|--:|--:|--:|--:|
| app | browser | 0.06 | 7,132,504 | 35,309 | 3,131 | 31,296 | 7,177 | 0 |
| core | activitybox | 0.06 | 5,325,422 | 23,880 | 67 | 394 | 101 | 0 |
| core | backup | 0.38 | 346,025 | 255 | 1,605 | 16,592 | 4,342 | 0 |
| core | backuphead | 0.10 | 9,024,829 | 26,158 | 76 | 755 | 1,726 | 0 |
| core | barcode | 0.18 | 4,027,773 | 6,323 | 1,047 | 15,943 | 15,293 | 0 |
| core | codefile | 0.19 | 4,835,323 | 7,238 | 2,562 | 35,102 | 26,051 | 0 |
| core | csv | 0.19 | 1,172,487 | 1,757 | 3,632 | 37,182 | 13,101 | 0 |
| core | dealing | 0.35 | 1,793,173 | 1,417 | 1,131 | 9,915 | 7,306 | 0 |
| core | handshake | 0.38 | 541,867 | 399 | 2,018 | 17,716 | 4,482 | 0 |
| core | hidden | 0.06 | 4,976,524 | 22,316 | 168 | 1,113 | 793 | 0 |
| core | log | 0.19 | 9,755,353 | 14,603 | 1,788 | 17,418 | 19,971 | 0 |
| core | note | 0.10 | 440,375 | 1,209 | 1,029 | 11,004 | 4,123 | 0 |
| core | otp | 0.18 | 4,364,907 | 6,852 | 1,495 | 22,354 | 23,849 | 0 |
| core | package | 0.13 | 453,791 | 995 | 1,789 | 13,887 | 5,366 | 0 |
| core | pairtext | 0.15 | 11,347,419 | 20,744 | 910 | 2,234 | 9,728 | 0 |
| core | printed | 0.18 | 1,844,437 | 2,895 | 1,630 | 20,435 | 16,420 | 0 |
| core | quick | 0.19 | 1,880,686 | 2,815 | 2,076 | 18,852 | 11,368 | 0 |
| core | record | 0.38 | 145,713 | 107 | 4,957 | 29,647 | 3,782 | 0 |
| core | share | 0.19 | 8,885,909 | 13,322 | 1,664 | 18,964 | 19,937 | 0 |
| core | shared | 0.10 | 415,974 | 1,142 | 1,774 | 14,668 | 3,437 | 0 |
| core | site | 0.19 | 3,250,399 | 4,873 | 2,486 | 30,654 | 13,579 | 0 |
| core | ssh | 0.15 | 4,315,060 | 7,903 | 848 | 14,807 | 16,346 | 0 |
| core | sync | 0.38 | 2,202,559 | 1,624 | 3,264 | 29,317 | 15,261 | 0 |
| core | text | 0.19 | 5,369,549 | 8,050 | 4,279 | 36,572 | 21,751 | 0 |
| core | transfer | 0.18 | 3,514,491 | 5,508 | 1,276 | 17,768 | 11,742 | 0 |
| core | vault | 0.19 | 8,952,397 | 13,421 | 1,289 | 18,225 | 22,813 | 0 |
| core | wifi | 0.18 | 9,834,508 | 15,414 | 461 | 7,950 | 11,767 | 0 |
| core | zone | 0.15 | 931,399 | 1,687 | 1,932 | 20,849 | 9,085 | 1 |
| help | mcp | 0.18 | 962,446 | 1,515 | 2,972 | 33,633 | 13,565 | 1 |
| help | member | 0.06 | 13,359,845 | 66,137 | 242 | 2,856 | 2,811 | 0 |
| net | bonjour | 0.14 | 4,316,208 | 8,844 | 1,342 | 15,613 | 6,311 | 0 |
| net | cert | 0.09 | 7,394,967 | 22,823 | 1,214 | 13,622 | 7,343 | 0 |
| net | dbus | 0.04 | 12,752,728 | 96,611 | 902 | 6,243 | 1,430 | 1 |
| net | derp | 0.14 | 1,507,265 | 3,101 | 1,622 | 14,578 | 7,844 | 0 |
| net | disco | 0.14 | 1,434,306 | 2,945 | 351 | 3,537 | 1,553 | 0 |
| net | dns | 0.14 | 6,529,925 | 13,436 | 529 | 7,774 | 4,200 | 0 |
| net | fetch | 0.09 | 2,577,682 | 7,787 | 859 | 12,608 | 12,292 | 1 |
| net | frames | 0.06 | 7,355,309 | 36,412 | 1,016 | 4,368 | 3,001 | 0 |
| net | hello | 0.06 | 8,830,816 | 43,716 | 965 | 4,522 | 5,858 | 0 |
| net | node | 0.27 | 450,507 | 463 | 2,064 | 16,861 | 3,227 | 1 |
| net | proxy | 0.06 | 2,229,065 | 11,034 | 1,546 | 20,261 | 14,629 | 0 |
| net | relaymap | 0.12 | 10,714,398 | 25,210 | 2,003 | 19,143 | 25,209 | 0 |
| net | tcaddr | 0.11 | 25,565,961 | 66,578 | 880 | 10,244 | 6,896 | 1 |
| net | tcp | 0.12 | 4,500,070 | 10,588 | 952 | 12,726 | 9,209 | 0 |
| net | tls | 0.26 | 2,673,331 | 2,893 | 1,903 | 16,201 | 6,047 | 0 |
| net | wireguard | 0.12 | 460,359 | 1,083 | 649 | 5,970 | 1,940 | 0 |
| twin | cert | 0.06 | 15,264,311 | 75,565 | 772 | 7,189 | 7,403 | 0 |
| twin | disco | 0.06 | 665,718 | 3,295 | 368 | 4,305 | 1,533 | 0 |
| twin | fetch | 0.06 | 7,442,584 | 36,844 | 651 | 2,926 | 12,292 | 0 |
| twin | proxy | 0.06 | 3,217,142 | 15,926 | 1,542 | 17,906 | 20,925 | 0 |
| twin | relaymap | 0.06 | 7,365,741 | 36,464 | 2,132 | 8,600 | 23,535 | 0 |
| twin | stun | 0.06 | 21,881,536 | 108,324 | 275 | 1,970 | 380 | 0 |
| twin | tcaddr | 0.06 | 16,459,567 | 81,483 | 893 | 10,597 | 5,949 | 0 |
| **all** | 53 | 7.83 | 302,992,640 | | | | | 6 |

All six stops were the harness's own (above). `pkg`, `unlock` and `slot` came later: only short runs so far.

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
