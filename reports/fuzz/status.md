# Fuzzing: what ran and what it found

An experiment: nothing ships, no cryptographer has reviewed it. Linux x86-64, 4 cores, clang 18. How: `checks/fuzz/README.md`. Entry points: `surfaces.md`.

**One fault, in the port alone, now mended: the QR reader stopped on a picture** (`zxing.find.points`, desktop, "every code in a picture"). Where three corners make a grid whose points run off to infinity, the row's middle points reach
`Matrix.at` as 2^63-1 and `y * row` overflows: `trap: integer_overflow` at `bits.blood:69`. ZXing answers "no code": Java's ints stop at 2^31-1 and wrap. Smallest input so far: `checks/fuzz/found/modules/far-point` (177 bytes), run by
`checks/fuzz/found.sh`. **Mended by the packages session in `a9b6e79f3`** with Java's 32-bit steps: the input was red before and is green now, and 5,528 of the fuzzer's pictures by six calls (33,168 answers) are ZXing's.

**A second, in the port alone: iroh's relay client stopped at a status line that ends in half a character** (`read_upgrade`, `trap: utf8_boundary`). No app uses iroh yet. Found by the iroh session with `irohrelay`, and by the run here on its own;
mended on `vulti-wip/review-net` (`9cb930e7`), not on main yet, so the target still stops here.

Apart from these two: no crash, trap or memory fault in the port, and no difference from the Rust, in 1,413 million inputs and 34 core hours. That is little for the crypto targets, which take some 100 to 1,700 a second.
This page is about the port. What concerns the released app goes to the coordinating session, not into a file.

**30 December, main at `b156039d6`:** all 64 targets built anew and the kept inputs, 86,859, given to them again: no trap, no difference from the Rust. (The smaller suffix table and the one reader of JSON are in the core's program and are compared there.) 18 new targets, and 11 more below:

| New | What | Beside an original? |
|---|---|---|
| `relayurl`, `irohrelay` | an iroh relay's address and the answer to its ping; all a relay says to our client, whole and in pieces | no |
| `quicframes`, `quicpackets`, `quic` | iroh's QUIC: frames, packets before any key, and a client and a server that talk while someone throws, hurts, repeats and, with the session's own keys, forges packets | no: by the engine's own rules on sizes, and that data comes whole and in order |
| `image` `png` `jpeg` `webp` `gif` `photo` `board` | the picture decoders of Linux and Windows, the app's turning and stripping, Windows' clipboard | Pillow: of 93 undamaged pictures 92 the same to the bit, one JPEG nearly (mean distance under 1); three PBM and a QOI file are refused |
| `places` `slottext` `message` `backupid` `scanned` `notetext` | names of files in the app group's two folders; a slot's text; roster, news and messages between devices; a backup's public head; the envelope `VULTI-RESTORE-1:`; a note | no |

**11 more, all beside the Rust: what the core does with texts of other devices and people.** The iroh session's fault of the day was a text cut in the middle of a character, which stops the program. Only such a cut calls Blood's
check for it, so the compiled objects name every function that has one. In the app's screens, the hosts of Linux, Windows and Android, the network and the card reader each was read: all cut at a place they had looked at. In the core
there are 222, and some 115 of them no target had ever entered. Now 38 are left, as counted before the last three targets were made and without `merging` and `mirroring`. The new targets are the differential's own generators (`mac/differential`), which draw from the
input in the place of random numbers, and take a text from it now and then:

| New | What |
|---|---|
| `merging` `mirroring` | entries changed on two devices whose logs meet, saves that wait and are answered; a decoy that follows a vault |
| `sharing` | who is given what, as several devices say it |
| `listing` `folders` `entries` `things` | the list with its search and filters; folders and file names; labels, notes and old passwords; items |
| `health` `codeplan` `getstore` `passkey` | password health; imported codes and logins as CSV; Get's store built and asked; passkeys made and used |

No trap and no difference from the Rust in a first look at each. `merging` and `mirroring` run at 1 to 6 inputs a second, for each one unlocks vaults. Inputs in which two records have one time are left out, as in the differential.

**Pictures of over 32 million points** (`vulti/image-large-0.0.27` at `c3283764`, not in the app yet; Blood 0.0.27 with the store of `vulti/all-0.0.27` `f26e8fb6`), target `rows`, beside the slow mean of the whole picture. One fault: of a GIF whose first image
fills its canvas, a point numbered beyond the palette comes out in the background's colour, and transparent when it is decoded whole (`found/rows/gif-beyond-its-palette`, 156 bytes). With one line changed in a copy, 3.9 million inputs find nothing more. Large JPEGs at 1/2 and
1/4 are Pillow's to the bit; PNG, BMP and GIF at a whole ratio differ from its mean by 1 at most. The targets there were before are clean on that toolkit too.

**A JPEG that breaks off** (`vulti/ui-0.0.27` at `63b83b6fe`, not in the app yet), target `cut`: what opens without the option opens with it to the same points, at each of the four scales; without its end mark it is the same picture; whatever opens still opens with more of it;
of a baseline picture the top is the whole one's and the rest, below the row of blocks it breaks in, plain gray. 35 small JPEGs of every kind, each broken off at every place and at each scale (461,032 pictures), then 275,000 inputs by search in the first runs. No trap and no promise broken; the address sanitizer has nothing to say of the 2,618 inputs kept by then.
Photos of 108 million points broken off in the middle: at most 0.5 s and 340 MB, as for the whole ones; 60 KB that say 268 million points: 0.04 s and 126 MB (baseline), refused (progressive). The palette fault above was still in that toolkit; it is **mended at `518400d1d`**: its input was red and is green, and the 44,889 kept inputs of all nine picture targets find nothing there.

**The core on Blood 0.0.27** (a trial; the app is still on its pins): it builds with nothing changed, and the kept inputs of its 40 targets, 45,708, give no trap and no difference from the Rust. The compiler is the fork's, built here from `vulti/all-0.0.27` `f26e8fb6`. For comparison I took upstream's own
release of 0.0.27 for Linux from github.com/anomalyco/blood (tag `v0.0.27`), SHA-256 `cf8ed8424b7a6bf28425c3464ba9f4d4c005bd0a3c424a14df612ece0e28878a`; it is a tool here and nothing ships from it.

Small files that say they are large, at the app's own limit of 32 million points: at most 1.5 s and 390 MB (a 16-bit PNG of 240 KB).
Four parsers of `blood/net` take a little more than the originals do; none of it matters by what I can see (below).

**Stops looked at and found to be the harness's own** (each mended, and what it asks made exact): a password "nobody granted" that the same input had stored itself; a timer "never done" that was a packet waiting to be sent;
a TCP answer to a sender I had not expected; an address that leaves out a relay's name, as tailcat's own do; a line past a limit, cut otherwise; a TLS record one byte longer than there may be, which my stand-in server had asked the port itself to seal; a sealed text that looked like my own mark for an object; an alarm that looked at the test's own clock; a clean QR code that is not read, by the original neither.

## Can it fail?

Planted faults, one at a time (`checks/fuzz/broken.txt`, `net/broken.txt`, by `broken.sh`):

| | Caught | How |
|---|---|---|
| the core beside the Rust | **14 of 14** | 13 already among the seeds, one by search after 254 inputs |
| the 11 beside the Rust | **4 of 5** | among the seeds; missed: a login with no password and more than ten old ones, after 1,175 inputs |
| the browser's messages | **1 of 2** | by search after 289,000 inputs; missed in 25 s: a rule broken for hosts of just seven letters |
| the QR reader | **3 of 3** | by search, each in under 3,100 inputs; one was missed until the harness asked that a damaged code be mended |
| the picture decoders | **6 of 6** | one among the seeds, five by search, each in under 3,200 inputs; three were missed until the harness was made sharper |
| a JPEG that breaks off | **7 of 7** | among the seeds; one was missed until a seed broke off inside a later scan's mark, and one planted change that alters nothing was replaced |
| iroh | **11 of 11** | two among the seeds, the others by search in up to 37,000 inputs; five were missed at first |
| the app's new readers | **7 of 7** | five among the seeds, two by search; one was missed at first |
| the network packages | **7 of 8** | 3 among the seeds (one is a parser that never ends), 4 by search, each in under 2,500 inputs |

- **The one missed:** a length no longer checked in a DNS record (NSEC). Blood then takes a packet it should refuse and nothing traps, so only an original beside it would show it, and DNS has none here.
- It was not so at once. Three of the core's faults were missed first, by a target that asked too much at a time, one without a seed of its kind, and one that sealed a single message a session; one was called caught
  when the program had only failed to start. In the network two were missed: TCP packets never had a right checksum, and the proxy had no original. All are mended and were run again.

## Runs

"Edges": of the coverage in both sides together. "Corpus": inputs kept. "Stops": times it stopped on something.

2026-12-27T17:56:00 to 2026-12-30T09:48:30 UTC

| Program | Target | Core hours | Inputs | A second | Edges | Features | Corpus | Stops |
|---|---|--:|--:|--:|--:|--:|--:|--:|
| app | backupid | 0.03 | 1,196,983 | 13,153 | 1,094 | 13,521 | 4,109 | 0 |
| app | browser | 0.33 | 29,094,785 | 24,205 | 3,203 | 35,471 | 30,795 | 0 |
| app | message | 0.03 | 1,604,986 | 17,637 | 1,710 | 9,667 | 6,334 | 0 |
| app | notetext | 0.03 | 175,974 | 1,933 | 2,014 | 7,823 | 4,600 | 0 |
| app | places | 0.03 | 1,315,150 | 14,452 | 935 | 2,655 | 2,100 | 0 |
| app | scanned | 0.03 | 581,470 | 6,389 | 900 | 13,972 | 3,233 | 0 |
| app | slottext | 0.03 | 3,861,607 | 42,435 | 1,160 | 4,228 | 5,137 | 0 |
| core | activitybox | 0.12 | 12,159,622 | 28,147 | 73 | 429 | 174 | 0 |
| core | backup | 1.55 | 1,498,077 | 269 | 1,720 | 18,083 | 9,118 | 0 |
| core | backuphead | 0.15 | 15,774,942 | 28,526 | 82 | 784 | 1,783 | 0 |
| core | barcode | 0.53 | 13,101,820 | 6,932 | 1,060 | 16,470 | 30,126 | 0 |
| core | codefile | 0.51 | 12,788,191 | 7,026 | 2,616 | 38,101 | 48,210 | 0 |
| core | csv | 0.51 | 3,427,141 | 1,884 | 3,730 | 40,045 | 25,288 | 0 |
| core | dealing | 1.52 | 9,257,066 | 1,690 | 1,183 | 15,609 | 20,001 | 0 |
| core | handshake | 1.55 | 2,315,221 | 415 | 2,048 | 18,895 | 9,065 | 0 |
| core | hidden | 0.12 | 10,637,129 | 24,566 | 174 | 1,132 | 1,212 | 0 |
| core | log | 0.51 | 27,041,667 | 14,841 | 1,981 | 23,670 | 38,252 | 0 |
| core | note | 0.42 | 1,737,598 | 1,145 | 1,166 | 13,209 | 8,710 | 0 |
| core | otp | 0.53 | 11,869,536 | 6,280 | 1,505 | 23,345 | 39,917 | 0 |
| core | package | 0.45 | 1,754,744 | 1,089 | 1,789 | 15,416 | 9,033 | 0 |
| core | pairtext | 0.47 | 30,276,168 | 17,819 | 968 | 16,818 | 19,513 | 0 |
| core | printed | 0.50 | 5,258,818 | 2,939 | 1,714 | 23,283 | 31,203 | 0 |
| core | quick | 0.51 | 5,198,566 | 2,854 | 2,105 | 20,969 | 19,193 | 0 |
| core | record | 1.55 | 575,731 | 103 | 5,089 | 31,132 | 6,766 | 0 |
| core | share | 0.51 | 27,757,686 | 15,259 | 1,691 | 19,861 | 34,467 | 0 |
| core | shared | 0.40 | 1,621,830 | 1,138 | 1,812 | 16,057 | 8,456 | 0 |
| core | site | 0.51 | 8,334,359 | 4,581 | 2,521 | 32,627 | 22,361 | 0 |
| core | slot | 0.27 | 5,168,741 | 5,279 | 503 | 4,637 | 1,844 | 1 |
| core | ssh | 0.47 | 13,256,233 | 7,806 | 867 | 15,683 | 22,923 | 0 |
| core | sync | 1.55 | 9,108,837 | 1,634 | 3,520 | 32,096 | 31,467 | 0 |
| core | text | 0.51 | 13,999,239 | 7,696 | 4,279 | 36,572 | 31,399 | 0 |
| core | transfer | 0.53 | 11,461,090 | 6,060 | 1,333 | 19,486 | 20,769 | 0 |
| core | unlock | 1.17 | 39,688,168 | 9,422 | 1,954 | 21,345 | 30,931 | 0 |
| core | vault | 0.51 | 31,329,018 | 17,223 | 1,300 | 19,348 | 39,810 | 0 |
| core | wifi | 0.53 | 29,928,325 | 15,826 | 467 | 8,227 | 16,988 | 0 |
| core | zone | 0.47 | 3,012,306 | 1,767 | 1,948 | 21,708 | 18,345 | 1 |
| help | mcp | 1.28 | 6,359,389 | 1,380 | 3,069 | 37,951 | 49,550 | 1 |
| help | member | 0.33 | 110,534,481 | 91,958 | 242 | 2,913 | 7,915 | 0 |
| img | board | 0.03 | 11,399,428 | 125,268 | 433 | 1,289 | 592 | 0 |
| img | gif | 0.03 | 660,584 | 7,259 | 2,823 | 24,630 | 2,712 | 0 |
| img | image | 0.03 | 227,667 | 2,501 | 6,878 | 22,525 | 4,142 | 0 |
| img | jpeg | 0.03 | 268,351 | 2,948 | 4,111 | 14,668 | 3,231 | 0 |
| img | photo | 0.03 | 170,269 | 1,871 | 5,151 | 16,169 | 3,200 | 0 |
| img | png | 0.03 | 3,522,237 | 38,705 | 2,936 | 7,595 | 1,566 | 0 |
| img | webp | 0.03 | 117,849 | 1,295 | 4,887 | 37,747 | 3,317 | 0 |
| net | bonjour | 0.43 | 9,669,160 | 6,242 | 1,368 | 16,692 | 12,610 | 0 |
| net | cert | 0.38 | 22,342,899 | 16,132 | 1,488 | 18,641 | 14,463 | 0 |
| net | dbus | 0.31 | 117,982,569 | 104,224 | 947 | 7,147 | 2,383 | 1 |
| net | derp | 0.43 | 5,023,987 | 3,247 | 1,689 | 18,508 | 17,109 | 0 |
| net | disco | 0.43 | 4,725,559 | 3,052 | 367 | 4,228 | 4,970 | 0 |
| net | dns | 0.43 | 18,956,271 | 12,253 | 538 | 8,109 | 9,938 | 0 |
| net | fetch | 0.39 | 3,511,936 | 2,521 | 884 | 16,541 | 32,103 | 1 |
| net | frames | 0.35 | 30,481,184 | 24,133 | 1,043 | 14,384 | 13,279 | 0 |
| net | hello | 0.35 | 35,748,314 | 28,304 | 977 | 16,547 | 23,743 | 0 |
| net | irohrelay | 0.01 | 325,904 | 10,184 | 1,091 | 2,642 | 1,033 | 1 |
| net | node | 1.44 | 1,901,008 | 366 | 2,288 | 22,023 | 8,820 | 1 |
| net | proxy | 0.33 | 10,199,036 | 8,478 | 1,556 | 22,495 | 48,180 | 0 |
| net | quic | 0.10 | 205,881 | 570 | 5,083 | 33,898 | 5,378 | 0 |
| net | quicframes | 0.03 | 2,837,101 | 31,176 | 435 | 8,852 | 3,041 | 0 |
| net | quicpackets | 0.03 | 1,350,218 | 14,837 | 217 | 2,334 | 434 | 0 |
| net | relaymap | 0.41 | 28,583,718 | 19,235 | 2,036 | 23,537 | 49,791 | 0 |
| net | relayurl | 0.03 | 1,021,405 | 11,224 | 2,321 | 25,132 | 7,001 | 0 |
| net | tcaddr | 0.40 | 99,500,174 | 68,858 | 938 | 11,568 | 12,703 | 1 |
| net | tcp | 0.41 | 13,295,064 | 8,946 | 978 | 13,774 | 17,639 | 0 |
| net | tls | 1.29 | 13,075,042 | 2,825 | 2,190 | 20,859 | 14,840 | 1 |
| net | wireguard | 0.41 | 1,583,013 | 1,065 | 702 | 7,793 | 4,217 | 0 |
| pkg | boxes | 0.28 | 14,851,590 | 14,851 | 263 | 2,665 | 3,321 | 0 |
| pkg | group | 0.28 | 36,286,011 | 36,286 | 675 | 9,036 | 20,591 | 0 |
| pkg | letters | 0.28 | 48,943,880 | 48,943 | 279 | 2,144 | 2,002 | 0 |
| pkg | mend | 0.28 | 1,197,425 | 1,197 | 311 | 3,730 | 826 | 0 |
| pkg | modules | 0.27 | 210,275 | 220 | 2,126 | 20,897 | 3,439 | 2 |
| pkg | pdftext | 0.28 | 11,060,116 | 11,049 | 740 | 9,289 | 11,099 | 0 |
| pkg | pixels | 0.28 | 2,491,840 | 2,489 | 1,114 | 11,058 | 5,200 | 0 |
| pkg | qrtext | 0.28 | 13,958,112 | 13,944 | 484 | 7,127 | 4,971 | 0 |
| pkg | round | 0.28 | 541,648 | 541 | 1,822 | 18,515 | 2,655 | 0 |
| twin | cert | 0.25 | 57,045,904 | 63,454 | 884 | 10,144 | 14,475 | 0 |
| twin | disco | 0.31 | 3,778,763 | 3,432 | 372 | 4,501 | 5,262 | 0 |
| twin | fetch | 0.31 | 24,726,022 | 22,457 | 665 | 12,286 | 32,796 | 0 |
| twin | proxy | 0.31 | 10,221,093 | 9,283 | 1,576 | 21,454 | 48,717 | 0 |
| twin | relaymap | 0.31 | 23,278,598 | 21,143 | 2,191 | 26,465 | 50,748 | 0 |
| twin | stun | 0.33 | 132,452,109 | 110,193 | 287 | 1,989 | 767 | 0 |
| twin | tcaddr | 0.33 | 79,118,656 | 65,767 | 937 | 12,606 | 13,008 | 0 |
| **all** | 82 | 34.16 | 1,412,910,564 | | | | | 11 |

Of the eleven stops two are the QR reader's one fault and one is the relay client's; eight were the harness's own (above).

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
