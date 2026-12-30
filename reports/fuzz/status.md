# Fuzzing: what ran and what it found

An experiment: nothing ships, no cryptographer has reviewed it. Linux x86-64, 4 cores, clang 18. How: `checks/fuzz/README.md`. Entry points: `surfaces.md`.

**One fault, in the port alone, now mended: the QR reader stopped on a picture** (`zxing.find.points`, desktop, "every code in a picture"). Where three corners make a grid whose points run off to infinity, the row's middle points reach
`Matrix.at` as 2^63-1 and `y * row` overflows: `trap: integer_overflow` at `bits.blood:69`. ZXing answers "no code": Java's ints stop at 2^31-1 and wrap. Smallest input so far: `checks/fuzz/found/modules/far-point` (177 bytes), run by
`checks/fuzz/found.sh`. **Mended by the packages session in `a9b6e79f3`** with Java's 32-bit steps: the input was red before and is green now, and 5,528 of the fuzzer's pictures by six calls (33,168 answers) are ZXing's.

**A second, in the port alone, mended too: iroh's relay client stopped at a status line that ends in half a character** (`read_upgrade`, `trap: utf8_boundary`). Found by the iroh session with `irohrelay`, and by the run here on its own; on main since `4ee6c1cde`,
and its input (`found/irohrelay/half-a-character`) is green.

**A third, in the port alone, OPEN: iroh's node keeps a connection whose stream the other side has reset** (`blood/net/iroh/app/engine.blood`). `Routes.input` takes the failed stream out of the table; `Engine.sweep` ends a connection only when it finds a
stream to take out, so it never ends this one, `clear_away` waits for `over`, and the app has no handle to it any more. QUIC's own heartbeat then keeps it for as long as the other side answers: one of 128 places for those who dial us, or the relay's connection for one that
we dialled. No secret and no data is touched. Inputs `found/irohnode/reset-keeps-our-dial` (5 bytes) and `reset-keeps-their-dial` (12), red today. With two lines in a copy (an open connection whose table is empty is ended, in `clear_away`) both are green, and the target finds nothing more.

Apart from these: no crash, trap or memory fault in the port, and no difference from the Rust, in 1,644 million inputs and 43 core hours. That is little for the crypto targets, which take some 100 to 1,700 a second.
This page is about the port. What concerns the released app goes to the coordinating session, not into a file.

**30 December, night, main at `3dfe4033d`:** `core`, `net`, `help` and `app` built anew. Four new targets, and `browser` now also asks the extension's new `mark`, `front` and `homes`:

| New | What | What stops it |
|---|---|---|
| `irohnode` | iroh's node as the app runs it, without its sockets: three other devices with real QUIC and keys of their own dial it and are dialled, send, end, reset, stop, throw garbage, forge with the session's keys, lose packets, let time go by; the app accepts, reads, writes, hangs up | a trap; a stream given to the app without its first byte or as the wrong kind; bytes lost, changed or out of order either way; an end that comes early; a silent caller kept over 15 s; a connection that is left when all are gone |
| `fileparts` | a file in pieces from a released device | a file taken that is not the one asked for; a whole one not taken; one still waited for that is not |
| `addresses` | the other devices' relay addresses, in three kinds of message, and as they lie in the vault | this device's own changed by another; a device not of the vault; not the same when read again |
| `kept` | the SSH agent's list, a parked passkey list, the saves taken in | not the same when written and read again |

`irohnode` is some 110 inputs a second. Buffers are made small in the copy, so that a few KB fill them. The 17 faults planted for these are caught.

The address sanitizer has nothing to say of the kept inputs of the app's 13 targets and iroh's 7: 92,401, at most 6,000 a target by lot (`irohnode` with the open fault mended in the copy).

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
a TCP answer to a sender I had not expected; an address that leaves out a relay's name, as tailcat's own do; a line past a limit, cut otherwise; a TLS record one byte longer than there may be, which my stand-in server had asked the port itself to seal; a sealed text that looked like my own mark for an object; an alarm that looked at the test's own clock (twice: `things` sets it too); a clean QR code that is not read, by the original neither.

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
| iroh's node | **7 of 7** | five among the seeds, two by search in up to 2,100 inputs, all with the open fault mended in the copy; two were missed until the buffers were small, and one planted change that alters nothing was taken out |
| a released device's files and addresses, the lists, the extension's mark | **10 of 10** | seven among the seeds, three by search in up to 2.1 million inputs; one that alters nothing was replaced |
| the app's new readers | **7 of 7** | five among the seeds, two by search; one was missed at first |
| the network packages | **7 of 8** | 3 among the seeds (one is a parser that never ends), 4 by search, each in under 2,500 inputs |

- **The one missed:** a length no longer checked in a DNS record (NSEC). Blood then takes a packet it should refuse and nothing traps, so only an original beside it would show it, and DNS has none here.
- It was not so at once. Three of the core's faults were missed first, by a target that asked too much at a time, one without a seed of its kind, and one that sealed a single message a session; one was called caught
  when the program had only failed to start. In the network two were missed: TCP packets never had a right checksum, and the proxy had no original. All are mended and were run again.

## Runs

"Edges": of the coverage in both sides together. "Corpus": inputs kept. "Stops": times it stopped on something.

2026-12-27T17:56:00 to 2026-12-30T15:23:06 UTC

| Program | Target | Core hours | Inputs | A second | Edges | Features | Corpus | Stops |
|---|---|--:|--:|--:|--:|--:|--:|--:|
| app | backupid | 0.12 | 7,894,402 | 18,531 | 1,144 | 16,663 | 11,980 | 0 |
| app | browser | 0.43 | 35,087,827 | 22,813 | 3,240 | 35,544 | 35,103 | 0 |
| app | helper | 0.03 | 364,532 | 2,987 | 2,112 | 24,697 | 4,740 | 0 |
| app | message | 0.12 | 6,094,018 | 14,305 | 1,757 | 26,889 | 14,971 | 0 |
| app | notetext | 0.12 | 978,988 | 2,292 | 2,186 | 22,041 | 9,412 | 0 |
| app | pieces | 0.03 | 5,793 | 47 | 2,443 | 15,782 | 371 | 0 |
| app | places | 0.12 | 3,696,884 | 8,678 | 953 | 15,978 | 7,622 | 0 |
| app | scanned | 0.12 | 3,343,973 | 7,849 | 959 | 16,766 | 9,379 | 0 |
| app | slottext | 0.12 | 16,785,120 | 39,401 | 1,239 | 17,419 | 16,102 | 0 |
| app | wrist | 0.03 | 31,368 | 257 | 5,047 | 36,603 | 2,364 | 0 |
| core | activitybox | 0.14 | 14,765,733 | 28,615 | 73 | 429 | 208 | 0 |
| core | backup | 2.12 | 1,938,999 | 254 | 1,725 | 18,119 | 10,808 | 0 |
| core | backuphead | 0.18 | 18,175,544 | 28,488 | 82 | 784 | 1,808 | 0 |
| core | barcode | 0.64 | 15,460,720 | 6,672 | 1,060 | 16,470 | 32,818 | 0 |
| core | codefile | 0.62 | 14,420,667 | 6,414 | 2,622 | 38,480 | 51,615 | 0 |
| core | codeplan | 0.10 | 963,430 | 2,632 | 1,943 | 19,803 | 6,227 | 0 |
| core | csv | 0.62 | 3,982,570 | 1,772 | 3,735 | 40,045 | 27,239 | 0 |
| core | dealing | 2.09 | 12,772,530 | 1,696 | 1,217 | 15,965 | 23,509 | 0 |
| core | entries | 0.10 | 231,803 | 631 | 3,029 | 28,825 | 4,954 | 0 |
| core | folders | 0.10 | 151,202 | 413 | 919 | 16,021 | 4,220 | 0 |
| core | getstore | 0.10 | 18,466 | 50 | 4,922 | 36,374 | 1,911 | 0 |
| core | handshake | 2.12 | 2,982,708 | 391 | 2,048 | 18,895 | 10,024 | 0 |
| core | health | 0.10 | 112,427 | 307 | 1,749 | 19,692 | 2,178 | 0 |
| core | hidden | 0.14 | 12,797,958 | 24,754 | 174 | 1,132 | 1,412 | 0 |
| core | listing | 0.10 | 193,483 | 528 | 5,356 | 46,628 | 5,488 | 0 |
| core | log | 0.62 | 31,533,277 | 14,014 | 1,983 | 23,670 | 41,546 | 0 |
| core | merging | 0.47 | 6,346 | 3 | 11,205 | 65,951 | 939 | 0 |
| core | mirroring | 0.81 | 804 | 0 | 9,387 | 57,788 | 200 | 0 |
| core | note | 0.54 | 2,101,288 | 1,080 | 1,168 | 13,272 | 9,629 | 0 |
| core | otp | 0.64 | 14,091,948 | 6,081 | 1,507 | 23,345 | 42,709 | 0 |
| core | package | 0.57 | 2,112,073 | 1,036 | 1,789 | 15,613 | 9,994 | 0 |
| core | pairtext | 0.59 | 36,426,270 | 17,125 | 993 | 17,523 | 22,255 | 0 |
| core | passkey | 0.10 | 568,236 | 1,552 | 1,631 | 17,125 | 4,319 | 0 |
| core | printed | 0.62 | 6,001,752 | 2,708 | 1,715 | 23,595 | 34,197 | 0 |
| core | quick | 0.62 | 5,788,803 | 2,573 | 2,110 | 20,969 | 20,315 | 0 |
| core | record | 2.12 | 726,536 | 95 | 5,119 | 31,537 | 7,536 | 0 |
| core | share | 0.62 | 33,164,865 | 14,766 | 1,691 | 19,861 | 37,151 | 0 |
| core | shared | 0.54 | 2,056,986 | 1,058 | 1,818 | 16,077 | 9,650 | 0 |
| core | sharing | 0.10 | 24,693 | 67 | 4,702 | 39,949 | 1,973 | 0 |
| core | site | 0.62 | 10,000,652 | 4,452 | 2,521 | 32,627 | 24,071 | 0 |
| core | slot | 0.42 | 8,068,559 | 5,386 | 503 | 4,637 | 2,055 | 1 |
| core | ssh | 0.59 | 16,114,143 | 7,579 | 872 | 15,683 | 24,297 | 0 |
| core | sync | 2.12 | 11,531,774 | 1,512 | 3,606 | 32,689 | 35,731 | 0 |
| core | text | 0.62 | 16,626,808 | 7,402 | 4,279 | 36,572 | 33,108 | 0 |
| core | things | 0.09 | 577,298 | 1,713 | 3,724 | 28,749 | 8,216 | 1 |
| core | transfer | 0.64 | 14,122,662 | 6,092 | 1,350 | 19,554 | 22,529 | 0 |
| core | unlock | 1.74 | 61,061,569 | 9,752 | 1,955 | 21,541 | 37,782 | 0 |
| core | vault | 0.62 | 36,497,639 | 16,250 | 1,302 | 19,348 | 42,680 | 0 |
| core | wifi | 0.64 | 36,748,118 | 15,853 | 467 | 8,227 | 17,959 | 0 |
| core | zone | 0.59 | 3,554,263 | 1,667 | 1,951 | 21,708 | 20,395 | 1 |
| help | mcp | 1.65 | 7,579,594 | 1,278 | 3,072 | 38,188 | 54,472 | 1 |
| help | member | 0.43 | 144,680,991 | 94,132 | 242 | 2,921 | 8,659 | 0 |
| img | board | 0.12 | 29,323,057 | 68,833 | 441 | 7,229 | 5,198 | 0 |
| img | cut | 0.31 | 649,707 | 577 | 1,964 | 24,860 | 6,326 | 0 |
| img | gif | 0.23 | 4,247,425 | 5,129 | 3,298 | 31,498 | 12,531 | 0 |
| img | image | 0.12 | 668,316 | 1,565 | 7,039 | 50,684 | 10,005 | 0 |
| img | jpeg | 0.20 | 6,275,145 | 8,619 | 4,496 | 38,368 | 9,374 | 0 |
| img | photo | 0.12 | 578,864 | 1,358 | 5,520 | 41,909 | 8,692 | 0 |
| img | png | 0.23 | 11,660,551 | 14,099 | 3,324 | 25,733 | 11,910 | 0 |
| img | rows | 0.23 | 12,903,252 | 15,659 | 1,361 | 18,218 | 17,744 | 0 |
| img | webp | 0.23 | 7,131,334 | 8,623 | 5,349 | 44,042 | 8,249 | 0 |
| net | bonjour | 0.54 | 11,000,798 | 5,653 | 1,372 | 16,840 | 14,290 | 0 |
| net | cert | 0.48 | 28,284,783 | 16,444 | 1,503 | 19,583 | 15,837 | 0 |
| net | dbus | 0.41 | 145,118,122 | 98,921 | 947 | 7,182 | 2,480 | 1 |
| net | derp | 0.54 | 6,852,542 | 3,526 | 1,702 | 18,882 | 20,655 | 0 |
| net | disco | 0.54 | 6,641,748 | 3,416 | 367 | 4,234 | 6,800 | 0 |
| net | dns | 0.56 | 23,435,384 | 11,694 | 538 | 8,109 | 11,424 | 0 |
| net | fetch | 0.48 | 3,750,582 | 2,160 | 884 | 16,541 | 35,580 | 1 |
| net | frames | 0.44 | 36,483,654 | 22,816 | 1,043 | 14,441 | 15,403 | 0 |
| net | hello | 0.44 | 43,124,245 | 26,986 | 977 | 16,547 | 26,636 | 0 |
| net | irohaddress | 0.03 | 811,682 | 6,599 | 2,791 | 30,452 | 5,637 | 0 |
| net | irohrelay | 0.07 | 1,732,431 | 6,740 | 1,115 | 13,249 | 5,471 | 3 |
| net | node | 1.81 | 2,435,322 | 374 | 2,314 | 22,694 | 10,207 | 1 |
| net | proxy | 0.43 | 11,759,480 | 7,640 | 1,558 | 22,869 | 52,338 | 0 |
| net | quic | 0.47 | 978,027 | 580 | 5,209 | 37,229 | 9,891 | 0 |
| net | quicframes | 0.12 | 9,092,394 | 21,343 | 435 | 9,239 | 6,864 | 0 |
| net | quicpackets | 0.12 | 5,115,410 | 12,008 | 217 | 2,334 | 702 | 0 |
| net | relaymap | 0.51 | 31,654,354 | 17,382 | 2,042 | 23,610 | 54,136 | 0 |
| net | relayurl | 0.12 | 3,586,384 | 8,418 | 2,671 | 31,613 | 15,057 | 0 |
| net | tcaddr | 0.49 | 123,146,092 | 69,183 | 950 | 11,652 | 13,713 | 1 |
| net | tcp | 0.51 | 15,329,528 | 8,418 | 979 | 13,774 | 19,591 | 0 |
| net | tls | 1.65 | 17,812,022 | 2,992 | 2,218 | 21,247 | 17,617 | 1 |
| net | wireguard | 0.51 | 2,029,015 | 1,114 | 703 | 8,014 | 5,002 | 0 |
| pkg | boxes | 0.37 | 17,775,326 | 13,304 | 263 | 2,665 | 4,421 | 0 |
| pkg | group | 0.37 | 45,170,234 | 33,810 | 675 | 9,036 | 22,628 | 0 |
| pkg | letters | 0.37 | 58,746,137 | 44,004 | 279 | 2,144 | 2,421 | 0 |
| pkg | mend | 0.37 | 1,409,516 | 1,055 | 311 | 3,748 | 1,020 | 0 |
| pkg | modules | 0.36 | 237,388 | 182 | 2,126 | 21,362 | 3,489 | 2 |
| pkg | pdftext | 0.37 | 13,270,686 | 9,933 | 740 | 9,348 | 12,431 | 0 |
| pkg | pixels | 0.37 | 3,077,340 | 2,303 | 1,477 | 13,211 | 6,155 | 0 |
| pkg | qrtext | 0.37 | 17,565,504 | 13,147 | 484 | 7,130 | 5,454 | 0 |
| pkg | round | 0.37 | 605,078 | 452 | 1,822 | 18,911 | 2,851 | 0 |
| twin | cert | 0.32 | 68,904,165 | 60,283 | 886 | 10,548 | 15,963 | 0 |
| twin | disco | 0.40 | 5,382,738 | 3,748 | 375 | 4,501 | 6,636 | 0 |
| twin | fetch | 0.40 | 29,971,176 | 20,871 | 665 | 12,515 | 36,191 | 0 |
| twin | proxy | 0.37 | 11,251,411 | 8,365 | 1,578 | 21,932 | 52,884 | 0 |
| twin | relaymap | 0.40 | 26,998,786 | 18,801 | 2,200 | 26,905 | 54,668 | 0 |
| twin | stun | 0.43 | 151,534,808 | 98,591 | 290 | 2,027 | 893 | 0 |
| twin | tcaddr | 0.43 | 93,619,257 | 60,870 | 949 | 12,623 | 13,906 | 0 |
| **all** | 99 | 49.41 | 1,824,150,292 | | | | | 14 |

Of the 13 stops two are the QR reader's one fault and 3 are the relay client's; nine were the harness's own (above).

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
