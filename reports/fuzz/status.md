# Fuzzing: what ran and what it found

An experiment: nothing ships, no cryptographer has reviewed it. Linux x86-64, 4 cores, clang 18. How: `checks/fuzz/README.md`. Entry points: `surfaces.md`.

**One fault, in the port alone, now mended: the QR reader stopped on a picture** (`zxing.find.points`, desktop, "every code in a picture"). Where three corners make a grid whose points run off to infinity, the row's middle points reach
`Matrix.at` as 2^63-1 and `y * row` overflows: `trap: integer_overflow` at `bits.blood:69`. ZXing answers "no code": Java's ints stop at 2^31-1 and wrap. Smallest input so far: `checks/fuzz/found/modules/far-point` (177 bytes), run by
`checks/fuzz/found.sh`. **Mended by the packages session in `a9b6e79f3`** with Java's 32-bit steps: the input was red before and is green now, and 5,528 of the fuzzer's pictures by six calls (33,168 answers) are ZXing's.

**A second, in the port alone, mended too: iroh's relay client stopped at a status line that ends in half a character** (`read_upgrade`, `trap: utf8_boundary`). Found by the iroh session with `irohrelay`, and by the run here on its own; on main since `4ee6c1cde`,
and its input (`found/irohrelay/half-a-character`) is green.

Apart from these two: no crash, trap or memory fault in the port, and no difference from the Rust, in 1,644 million inputs and 43 core hours. That is little for the crypto targets, which take some 100 to 1,700 a second.
This page is about the port. What concerns the released app goes to the coordinating session, not into a file.

**30 December, evening, main at `1cbf1eb41`:** `core`, `net`, `help`, `app` and `pkg` built anew and the 105,154 kept inputs of their 80 targets given to them: no trap, no difference from the Rust; and the three inputs in `found/` are green. A note's selections are now asked to end inside the text in every case.
Three new targets, for what came to main that day. In all three the other side holds true keys, so that what it says is opened:

| New | What | What stops it |
|---|---|---|
| `wrist` | the phone's side of its watch (`blood/watch_phone/wrist.blood`): offers, two connections at once, sealed messages plain and raw, unlock, codes, a new watch, in any order and at any time | a trap; a vault opened without the true answer; a watch added that nobody gave a part; a stranger's keys that count as the watch's; a timer that never moves on; a message over the link's size |
| `helper` | the vault's other device when a watch is added (`helper.blood`), over a link and after a scan, its messages changed on the way | a trap; a part given without the proof over just these words; another co-signer kept than was asked for |
| `pieces` | a message that comes in pieces (`Channel.next`) | a trap; a piece taken that is not the next one; the whole not the same |

No fault in a first look (some 45,000, 540,000 and 11,000 inputs). `wrist` runs at about 200 inputs a second and `pieces` at 40.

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
| the watch, its helper, pieces | **11 of 11** | among the seeds; four were missed until the inputs could change one byte of a proof, a key or a length; a twelfth did no harm that can be seen and was taken out |
| the app's new readers | **7 of 7** | five among the seeds, two by search; one was missed at first |
| the network packages | **7 of 8** | 3 among the seeds (one is a parser that never ends), 4 by search, each in under 2,500 inputs |

- **The one missed:** a length no longer checked in a DNS record (NSEC). Blood then takes a packet it should refuse and nothing traps, so only an original beside it would show it, and DNS has none here.
- It was not so at once. Three of the core's faults were missed first, by a target that asked too much at a time, one without a seed of its kind, and one that sealed a single message a session; one was called caught
  when the program had only failed to start. In the network two were missed: TCP packets never had a right checksum, and the proxy had no original. All are mended and were run again.

## Runs

"Edges": of the coverage in both sides together. "Corpus": inputs kept. "Stops": times it stopped on something.

2026-12-27T17:56:00 to 2026-12-30T12:20:38 UTC

| Program | Target | Core hours | Inputs | A second | Edges | Features | Corpus | Stops |
|---|---|--:|--:|--:|--:|--:|--:|--:|
| app | backupid | 0.08 | 5,425,788 | 17,847 | 1,119 | 16,177 | 9,472 | 0 |
| app | browser | 0.39 | 32,936,620 | 23,260 | 3,203 | 35,471 | 33,289 | 0 |
| app | message | 0.08 | 4,511,968 | 14,842 | 1,744 | 25,932 | 12,423 | 0 |
| app | notetext | 0.08 | 580,169 | 1,902 | 2,102 | 22,041 | 7,577 | 0 |
| app | places | 0.08 | 2,927,419 | 9,629 | 953 | 15,409 | 5,641 | 0 |
| app | scanned | 0.08 | 2,391,910 | 7,868 | 932 | 16,222 | 7,151 | 0 |
| app | slottext | 0.08 | 12,100,667 | 39,804 | 1,234 | 16,760 | 11,459 | 0 |
| core | activitybox | 0.13 | 12,961,311 | 27,695 | 73 | 429 | 187 | 0 |
| core | backup | 1.85 | 1,717,860 | 258 | 1,724 | 18,119 | 9,888 | 0 |
| core | backuphead | 0.16 | 16,565,497 | 28,124 | 82 | 784 | 1,799 | 0 |
| core | barcode | 0.58 | 13,752,311 | 6,634 | 1,060 | 16,470 | 30,993 | 0 |
| core | codefile | 0.56 | 13,276,132 | 6,628 | 2,616 | 38,189 | 49,232 | 0 |
| core | codeplan | 0.03 | 298,906 | 2,450 | 1,940 | 19,197 | 3,397 | 0 |
| core | csv | 0.56 | 3,595,262 | 1,794 | 3,730 | 40,045 | 25,788 | 0 |
| core | dealing | 1.82 | 10,800,984 | 1,645 | 1,185 | 15,866 | 21,878 | 0 |
| core | entries | 0.03 | 73,009 | 593 | 3,013 | 9,990 | 1,910 | 0 |
| core | folders | 0.03 | 50,996 | 418 | 906 | 2,520 | 1,511 | 0 |
| core | getstore | 0.03 | 5,296 | 43 | 4,896 | 35,615 | 1,334 | 0 |
| core | handshake | 1.85 | 2,655,898 | 399 | 2,048 | 18,895 | 9,655 | 0 |
| core | health | 0.03 | 39,154 | 320 | 1,746 | 7,975 | 1,074 | 0 |
| core | hidden | 0.13 | 11,380,305 | 24,265 | 174 | 1,132 | 1,263 | 0 |
| core | listing | 0.03 | 46,363 | 380 | 5,253 | 46,628 | 3,717 | 0 |
| core | log | 0.56 | 28,255,269 | 14,092 | 1,981 | 23,670 | 39,360 | 0 |
| core | merging | 0.20 | 2,184 | 3 | 11,027 | 63,986 | 710 | 0 |
| core | mirroring | 0.45 | 402 | 0 | 9,387 | 57,711 | 200 | 0 |
| core | note | 0.47 | 1,869,267 | 1,099 | 1,167 | 13,226 | 9,065 | 0 |
| core | otp | 0.58 | 12,702,362 | 6,127 | 1,507 | 23,345 | 41,058 | 0 |
| core | package | 0.50 | 1,866,844 | 1,041 | 1,789 | 15,606 | 9,322 | 0 |
| core | pairtext | 0.52 | 31,379,920 | 16,664 | 974 | 17,147 | 20,464 | 0 |
| core | passkey | 0.03 | 190,797 | 1,563 | 1,583 | 5,056 | 1,605 | 0 |
| core | printed | 0.55 | 5,501,651 | 2,789 | 1,714 | 23,489 | 32,105 | 0 |
| core | quick | 0.56 | 5,340,924 | 2,663 | 2,108 | 20,969 | 19,469 | 0 |
| core | record | 1.85 | 647,231 | 97 | 5,098 | 31,348 | 7,139 | 0 |
| core | share | 0.56 | 29,419,439 | 14,695 | 1,691 | 19,861 | 35,353 | 0 |
| core | shared | 0.47 | 1,821,779 | 1,071 | 1,817 | 16,077 | 9,017 | 0 |
| core | sharing | 0.03 | 8,404 | 68 | 4,638 | 21,859 | 1,172 | 0 |
| core | site | 0.56 | 8,687,462 | 4,339 | 2,521 | 32,627 | 23,006 | 0 |
| core | slot | 0.35 | 6,780,225 | 5,406 | 503 | 4,637 | 1,896 | 1 |
| core | ssh | 0.52 | 14,171,079 | 7,529 | 869 | 15,683 | 23,456 | 0 |
| core | sync | 1.85 | 10,264,132 | 1,540 | 3,595 | 32,352 | 33,192 | 0 |
| core | text | 0.56 | 14,874,879 | 7,430 | 4,279 | 36,572 | 31,923 | 0 |
| core | things | 0.03 | 235,400 | 1,929 | 3,684 | 13,235 | 4,812 | 0 |
| core | transfer | 0.58 | 12,553,100 | 6,052 | 1,336 | 19,486 | 21,455 | 0 |
| core | unlock | 1.47 | 49,050,954 | 9,261 | 1,954 | 21,541 | 34,565 | 0 |
| core | vault | 0.56 | 33,583,565 | 16,775 | 1,302 | 19,348 | 40,813 | 0 |
| core | wifi | 0.58 | 32,044,653 | 15,450 | 467 | 8,227 | 17,381 | 0 |
| core | zone | 0.52 | 3,188,372 | 1,689 | 1,948 | 21,708 | 19,000 | 1 |
| help | mcp | 1.51 | 7,079,239 | 1,299 | 3,071 | 38,083 | 52,562 | 1 |
| help | member | 0.39 | 137,402,444 | 97,104 | 242 | 2,913 | 8,557 | 0 |
| img | board | 0.08 | 19,579,422 | 64,405 | 441 | 7,229 | 3,994 | 0 |
| img | cut | 0.28 | 572,985 | 571 | 1,964 | 24,812 | 5,965 | 0 |
| img | gif | 0.20 | 3,899,489 | 5,523 | 2,938 | 26,900 | 4,741 | 0 |
| img | image | 0.08 | 445,118 | 1,459 | 7,039 | 47,859 | 6,858 | 0 |
| img | jpeg | 0.17 | 5,879,511 | 9,718 | 4,184 | 35,404 | 5,818 | 0 |
| img | photo | 0.08 | 365,236 | 1,201 | 5,322 | 37,579 | 5,374 | 0 |
| img | png | 0.20 | 9,941,948 | 14,102 | 3,196 | 22,311 | 4,678 | 0 |
| img | rows | 0.20 | 10,842,411 | 15,445 | 1,326 | 17,990 | 15,622 | 0 |
| img | webp | 0.20 | 6,911,512 | 9,803 | 5,003 | 37,747 | 4,823 | 0 |
| net | bonjour | 0.49 | 10,490,537 | 5,950 | 1,369 | 16,751 | 13,269 | 0 |
| net | cert | 0.44 | 25,695,697 | 16,079 | 1,499 | 19,583 | 15,546 | 0 |
| net | dbus | 0.37 | 135,188,283 | 100,511 | 947 | 7,147 | 2,405 | 1 |
| net | derp | 0.49 | 6,068,291 | 3,447 | 1,699 | 18,789 | 19,148 | 0 |
| net | disco | 0.49 | 5,765,570 | 3,274 | 367 | 4,234 | 6,188 | 0 |
| net | dns | 0.49 | 20,897,980 | 11,873 | 538 | 8,109 | 10,695 | 0 |
| net | fetch | 0.45 | 3,666,647 | 2,274 | 884 | 16,541 | 34,130 | 1 |
| net | frames | 0.41 | 34,431,438 | 23,311 | 1,043 | 14,441 | 14,228 | 0 |
| net | hello | 0.41 | 40,753,603 | 27,610 | 977 | 16,547 | 25,334 | 0 |
| net | irohrelay | 0.04 | 770,990 | 5,711 | 1,101 | 12,150 | 3,473 | 3 |
| net | node | 1.67 | 2,248,529 | 373 | 2,309 | 22,454 | 9,729 | 1 |
| net | proxy | 0.39 | 11,247,556 | 7,943 | 1,557 | 22,532 | 50,773 | 0 |
| net | quic | 0.33 | 661,829 | 549 | 5,164 | 37,229 | 8,655 | 0 |
| net | quicframes | 0.08 | 6,812,512 | 22,409 | 435 | 9,239 | 5,932 | 0 |
| net | quicpackets | 0.08 | 3,705,249 | 12,188 | 217 | 2,334 | 667 | 0 |
| net | relaymap | 0.47 | 30,706,182 | 18,073 | 2,042 | 23,537 | 52,682 | 0 |
| net | relayurl | 0.08 | 2,770,556 | 9,113 | 2,657 | 27,865 | 12,544 | 0 |
| net | tcaddr | 0.46 | 115,180,911 | 69,469 | 944 | 11,652 | 13,431 | 1 |
| net | tcp | 0.47 | 14,626,023 | 8,608 | 978 | 13,774 | 18,854 | 0 |
| net | tls | 1.52 | 16,125,261 | 2,947 | 2,218 | 21,196 | 16,280 | 1 |
| net | wireguard | 0.47 | 1,875,144 | 1,103 | 703 | 7,925 | 4,740 | 0 |
| pkg | boxes | 0.34 | 15,988,383 | 13,170 | 263 | 2,665 | 4,020 | 0 |
| pkg | group | 0.34 | 39,968,698 | 32,923 | 675 | 9,036 | 21,769 | 0 |
| pkg | letters | 0.34 | 54,501,980 | 44,931 | 279 | 2,144 | 2,236 | 0 |
| pkg | mend | 0.34 | 1,306,444 | 1,077 | 311 | 3,748 | 936 | 0 |
| pkg | modules | 0.33 | 225,645 | 191 | 2,126 | 21,362 | 3,470 | 2 |
| pkg | pdftext | 0.34 | 12,115,745 | 9,980 | 740 | 9,348 | 11,857 | 0 |
| pkg | pixels | 0.34 | 2,818,492 | 2,321 | 1,447 | 11,321 | 5,605 | 0 |
| pkg | qrtext | 0.34 | 15,732,141 | 12,958 | 484 | 7,130 | 5,280 | 0 |
| pkg | round | 0.34 | 573,953 | 472 | 1,822 | 18,556 | 2,734 | 0 |
| twin | cert | 0.28 | 61,256,067 | 59,996 | 886 | 10,200 | 15,549 | 0 |
| twin | disco | 0.36 | 4,469,924 | 3,401 | 372 | 4,501 | 6,386 | 0 |
| twin | fetch | 0.36 | 27,193,648 | 20,695 | 665 | 12,515 | 34,439 | 0 |
| twin | proxy | 0.34 | 10,683,333 | 8,735 | 1,578 | 21,592 | 51,015 | 0 |
| twin | relaymap | 0.36 | 25,288,421 | 19,245 | 2,193 | 26,465 | 53,077 | 0 |
| twin | stun | 0.39 | 141,348,521 | 99,892 | 287 | 2,013 | 856 | 0 |
| twin | tcaddr | 0.39 | 86,215,291 | 60,886 | 946 | 12,623 | 13,464 | 0 |
| **all** | 95 | 42.68 | 1,644,828,908 | | | | | 13 |

Of the 13 stops two are the QR reader's one fault and 3 are the relay client's; eight were the harness's own (above).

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
