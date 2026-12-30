# Fuzzing: what ran and what it found

An experiment: nothing ships, no cryptographer has reviewed it. Linux x86-64, 4 cores, clang 18. How: `checks/fuzz/README.md`. Entry points: `surfaces.md`.

**One fault, in the port alone, now mended: the QR reader stopped on a picture** (`zxing.find.points`, desktop, "every code in a picture"). Where three corners make a grid whose points run off to infinity, the row's middle points reach
`Matrix.at` as 2^63-1 and `y * row` overflows: `trap: integer_overflow` at `bits.blood:69`. ZXing answers "no code": Java's ints stop at 2^31-1 and wrap. Smallest input so far: `checks/fuzz/found/modules/far-point` (177 bytes), run by
`checks/fuzz/found.sh`. **Mended by the packages session in `a9b6e79f3`** with Java's 32-bit steps: the input was red before and is green now, and 5,528 of the fuzzer's pictures by six calls (33,168 answers) are ZXing's.

**A second, in the port alone, mended too: iroh's relay client stopped at a status line that ends in half a character** (`read_upgrade`, `trap: utf8_boundary`). Found by the iroh session with `irohrelay`, and by the run here on its own; on main since `4ee6c1cde`,
and its input (`found/irohrelay/half-a-character`) is green.

**A third, in the port alone, mended by the iroh session, on main since `e40af32ae`: iroh's node kept a connection whose stream the other side had reset** (`blood/net/iroh/app/engine.blood`). `Routes.input` takes the failed stream out of the table; `Engine.sweep` ends a connection only when it finds a
stream to take out, so it never ends this one, `clear_away` waits for `over`, and the app has no handle to it any more. QUIC's own heartbeat then keeps it for as long as the other side answers: one of 128 places for those who dial us, or the relay's connection for one that
we dialled. No secret and no data is touched. Inputs `found/irohnode/reset-keeps-our-dial` (5 bytes) and `reset-keeps-their-dial` (12) were red and are green on main at `1bea08b0a`; 1,977 kept inputs and 52,000 by search find nothing more. There a device that wants to hear no more may still speak, and the target now asks for that too.

**A fourth, three times over, in the port alone, mended by the iroh session on `vulti-wip/iroh-page-awake` `a24e84142`, not on main yet: iroh for a program without sockets (`blood/net/iroh/page`, the web demo's; an experiment, off until it is turned on) asks to be called again at once, over and over, with nothing to do.** `next_at` names a time that has passed:
| Input in `found/irohpage/` | When | Where |
|---|---|---|
| `awake-while-it-seeks` (5 bytes) | no relay answers: all of each search for one, 10 s, then a pause of 1 to 60 s, then again | `Node.next_at` counts `seek_at`, which is when the search under way began |
| `awake-with-a-code` (5 bytes) | a code is on the screen, automatic sync is on both ways and knows another device: as long as the code is there | `Lane.next_at` counts `next_round`, which `Lane.reach` lets pass while a code waits |
| `awake-after-an-address-in-vain` (46 bytes) | the address was asked for without a relay, and then no more: from 4 s on until it is asked for again | `Lane.next_at` counts `asked + HOST_WAIT`, which only `Lane.address` takes away |

The page then sets a timer of 1 ms each time (`vd_link_turn`). It costs power, and nothing is lost, sent or shown by it. The third shows alone only once the first is mended. 
**A fifth, in the same package, found by the iroh session with this target and mended on that branch: a dial lost sight of.** A session that ended while its device was being dialled anew freed that device; the next round dialled again over the first dial's number, and that connection was never let go: a place of 64, held for good.
Input `a-dial-lost-sight-of` (103 bytes, on that branch): I built it, and the four inputs are green, as are the 2,596 kept ones; with my three trial lines alone the fifth is red. My own first 30,000 inputs had not found it. Read, not run: the app's own road (`blood/net/road/auto.blood`) keeps each dial in a list of its own, and cannot lose one this way.

Apart from these: no crash, trap or memory fault in the port, and no difference from the Rust, in 2,103 million inputs and 62 core hours. That is little for the crypto targets, which take some 100 to 1,700 a second.
This page is about the port. What concerns the released app goes to the coordinating session, not into a file.

**30 December, late, main at `1bea08b0a`:** `core`, `net` and `app` built anew; the inputs in `found/` of before are green. One new target, `irohpage`: the web demo's iroh, two honest devices and a third that has the node alone, with a relay in memory. The third dials, says frames and bytes that are none, forges with the session's keys;
the relay says what it likes, breaks, loses packets, is away; codes are shown and scanned, automatic sync goes on and off, time goes by. It stops on a trap; a frame lost, changed, out of order or in another session; a code answered by a `hello` that is not its own; a code shown and scanned that does not connect;
a stranger without the first byte let in, or kept at the door over 15 s; a frame over 1 MiB given out; a WebSocket used after it closed, or two to one relay; something left when all are gone; and a clock that never sleeps, which is what it found. The ten faults planted for it are caught.
The address sanitizer has nothing to say of its 1,699 kept inputs. All but the first look ran with the three lines mended in the copy; the long run has that branch's package. It is slow, some 50 inputs a second.

**30 December, night, main at `3dfe4033d`:** `core`, `net`, `help` and `app` built anew. Four new targets, and `browser` now also asks the extension's new `mark`, `front` and `homes`:

| New | What | What stops it |
|---|---|---|
| `irohnode` | iroh's node as the app runs it, without its sockets: three other devices with real QUIC and keys of their own dial it and are dialled, send, end, reset, stop, throw garbage, forge with the session's keys, lose packets, let time go by; the app accepts, reads, writes, hangs up | a trap; a stream given to the app without its first byte or as the wrong kind; bytes lost, changed or out of order either way; an end that comes early; a silent caller kept over 15 s; a connection that is left when all are gone |
| `fileparts` | a file in pieces from a released device | a file taken that is not the one asked for; a whole one not taken; one still waited for that is not |
| `addresses` | the other devices' relay addresses, in three kinds of message, and as they lie in the vault | this device's own changed by another; a device not of the vault; not the same when read again |
| `kept` | the SSH agent's list, a parked passkey list, the saves taken in | not the same when written and read again |

`irohnode` is some 110 inputs a second. Buffers are made small in the copy, so that a few KB fill them. The 18 faults planted for these are caught.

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

**`net`, `app` and `pkg` on Blood 0.0.27** (the same compiler, of `f26e8fb6`; the pins have a later one, `0dda65b3`, that I have not run): they build with nothing changed in `blood/`, and the kept inputs of their 45 targets, 602,331, give no trap and break no promise. The packages are main's at `1a70d7dc8`, iroh's of `b6a51172`.
`net` takes `cbor` from beside the toolkit there (`FZ_CBOR`), as the app does. `help` was not tried on it.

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
| iroh's node | **8 of 8** | six among the seeds, two by search in up to 4,300 inputs, all on the mended branch; two were missed until the buffers were small, and one planted change that alters nothing was taken out |
| a released device's files and addresses, the lists, the extension's mark | **10 of 10** | seven among the seeds, three by search in up to 2.1 million inputs; one that alters nothing was replaced |
| the app's new readers | **7 of 7** | five among the seeds, two by search; one was missed at first |
| the network packages | **7 of 8** | 3 among the seeds (one is a parser that never ends), 4 by search, each in under 2,500 inputs |

- **The one missed:** a length no longer checked in a DNS record (NSEC). Blood then takes a packet it should refuse and nothing traps, so only an original beside it would show it, and DNS has none here.
- It was not so at once. Three of the core's faults were missed first, by a target that asked too much at a time, one without a seed of its kind, and one that sealed a single message a session; one was called caught
  when the program had only failed to start. In the network two were missed: TCP packets never had a right checksum, and the proxy had no original. All are mended and were run again.

## Runs

"Edges": of the coverage in both sides together. "Corpus": inputs kept. "Stops": times it stopped on something.

2026-12-27T17:56:00 to 2026-12-30T19:37:53 UTC

| Program | Target | Core hours | Inputs | A second | Edges | Features | Corpus | Stops |
|---|---|--:|--:|--:|--:|--:|--:|--:|
| app | addresses | 0.07 | 2,363,335 | 9,685 | 1,654 | 21,730 | 13,957 | 0 |
| app | backupid | 0.19 | 13,887,377 | 20,727 | 1,147 | 17,337 | 16,509 | 0 |
| app | browser | 0.49 | 39,722,230 | 22,290 | 3,314 | 35,544 | 39,822 | 0 |
| app | fileparts | 0.07 | 1,308,219 | 5,361 | 1,190 | 14,113 | 7,037 | 0 |
| app | helper | 0.10 | 932,034 | 2,546 | 2,145 | 26,809 | 7,972 | 0 |
| app | kept | 0.07 | 4,927,020 | 20,192 | 1,907 | 17,093 | 13,731 | 0 |
| app | message | 0.19 | 8,383,610 | 12,512 | 1,761 | 27,766 | 17,774 | 0 |
| app | notetext | 0.19 | 1,473,237 | 2,195 | 2,218 | 24,466 | 11,761 | 0 |
| app | pieces | 0.10 | 16,754 | 45 | 2,464 | 15,933 | 753 | 0 |
| app | places | 0.19 | 4,880,753 | 7,284 | 955 | 16,358 | 9,856 | 0 |
| app | scanned | 0.19 | 5,466,522 | 8,146 | 970 | 17,514 | 13,001 | 0 |
| app | slottext | 0.19 | 24,151,495 | 36,047 | 1,252 | 17,818 | 22,167 | 0 |
| app | wrist | 0.10 | 76,916 | 210 | 5,169 | 39,091 | 3,399 | 0 |
| core | activitybox | 0.16 | 16,646,199 | 28,261 | 73 | 429 | 251 | 0 |
| core | backup | 2.52 | 2,199,507 | 242 | 1,726 | 18,119 | 11,396 | 0 |
| core | backuphead | 0.20 | 20,208,782 | 27,951 | 82 | 784 | 1,833 | 0 |
| core | barcode | 0.76 | 17,279,508 | 6,297 | 1,060 | 16,470 | 34,893 | 0 |
| core | codefile | 0.74 | 15,962,677 | 5,967 | 2,622 | 38,668 | 54,159 | 0 |
| core | codeplan | 0.19 | 1,869,568 | 2,786 | 1,945 | 20,127 | 8,303 | 0 |
| core | csv | 0.74 | 4,429,264 | 1,656 | 3,736 | 40,191 | 28,631 | 0 |
| core | dealing | 2.43 | 14,416,327 | 1,650 | 1,217 | 16,168 | 25,565 | 0 |
| core | entries | 0.19 | 415,467 | 618 | 3,037 | 29,765 | 6,698 | 0 |
| core | folders | 0.19 | 256,146 | 381 | 924 | 16,383 | 5,121 | 0 |
| core | getstore | 0.19 | 32,641 | 48 | 4,935 | 36,787 | 2,109 | 0 |
| core | handshake | 2.52 | 3,404,537 | 375 | 2,050 | 19,047 | 10,984 | 0 |
| core | health | 0.19 | 179,240 | 267 | 1,749 | 19,879 | 2,792 | 0 |
| core | hidden | 0.16 | 14,848,453 | 25,209 | 174 | 1,137 | 1,509 | 0 |
| core | listing | 0.19 | 304,333 | 453 | 5,382 | 50,638 | 7,166 | 0 |
| core | log | 0.73 | 35,987,610 | 13,756 | 1,984 | 23,670 | 44,056 | 0 |
| core | merging | 0.87 | 11,152 | 3 | 11,260 | 66,224 | 962 | 0 |
| core | mirroring | 1.80 | 1,809 | 0 | 9,387 | 57,788 | 200 | 0 |
| core | note | 0.64 | 2,378,379 | 1,029 | 1,168 | 13,521 | 10,430 | 0 |
| core | otp | 0.76 | 15,841,474 | 5,768 | 1,507 | 23,356 | 44,852 | 0 |
| core | package | 0.67 | 2,382,609 | 991 | 1,789 | 15,792 | 10,858 | 0 |
| core | pairtext | 0.71 | 41,885,072 | 16,399 | 995 | 17,747 | 24,288 | 0 |
| core | passkey | 0.17 | 923,884 | 1,514 | 1,672 | 17,466 | 5,799 | 0 |
| core | printed | 0.73 | 6,692,455 | 2,532 | 1,718 | 23,606 | 35,581 | 0 |
| core | quick | 0.73 | 6,251,181 | 2,390 | 2,112 | 20,969 | 21,147 | 0 |
| core | record | 2.52 | 824,102 | 90 | 5,139 | 31,540 | 7,891 | 0 |
| core | share | 0.73 | 37,883,457 | 14,503 | 1,691 | 19,861 | 39,252 | 0 |
| core | shared | 0.64 | 2,333,560 | 1,010 | 1,819 | 16,092 | 10,239 | 0 |
| core | sharing | 0.19 | 38,039 | 56 | 4,706 | 40,138 | 2,181 | 0 |
| core | site | 0.74 | 11,208,640 | 4,191 | 2,521 | 32,841 | 25,544 | 0 |
| core | slot | 0.52 | 9,640,958 | 5,172 | 503 | 4,637 | 2,262 | 1 |
| core | ssh | 0.69 | 18,717,621 | 7,511 | 873 | 15,683 | 25,162 | 0 |
| core | sync | 2.52 | 13,170,936 | 1,451 | 3,613 | 32,741 | 37,483 | 0 |
| core | text | 0.74 | 19,007,193 | 7,110 | 4,279 | 36,572 | 34,645 | 0 |
| core | things | 0.16 | 978,456 | 1,684 | 3,750 | 29,514 | 10,584 | 1 |
| core | transfer | 0.76 | 15,837,943 | 5,767 | 1,353 | 19,997 | 24,277 | 0 |
| core | unlock | 2.14 | 70,709,987 | 9,173 | 1,955 | 21,541 | 41,263 | 0 |
| core | vault | 0.74 | 41,244,898 | 15,424 | 1,302 | 19,348 | 45,177 | 0 |
| core | wifi | 0.76 | 40,819,428 | 14,865 | 467 | 8,227 | 18,827 | 0 |
| core | zone | 0.71 | 4,035,539 | 1,577 | 1,951 | 21,729 | 21,746 | 1 |
| help | mcp | 1.92 | 8,370,299 | 1,214 | 3,072 | 38,482 | 57,691 | 1 |
| help | member | 0.49 | 163,957,215 | 92,059 | 242 | 2,924 | 8,972 | 0 |
| img | board | 0.19 | 44,586,919 | 66,448 | 441 | 7,229 | 6,792 | 0 |
| img | cut | 0.38 | 801,202 | 585 | 1,967 | 25,031 | 6,884 | 0 |
| img | gif | 0.30 | 4,771,041 | 4,450 | 3,319 | 32,651 | 13,981 | 0 |
| img | image | 0.19 | 1,077,526 | 1,601 | 7,092 | 52,507 | 12,460 | 0 |
| img | jpeg | 0.27 | 6,932,277 | 7,131 | 4,528 | 38,368 | 10,631 | 0 |
| img | photo | 0.19 | 935,154 | 1,395 | 5,671 | 43,840 | 10,893 | 0 |
| img | png | 0.30 | 14,656,263 | 13,671 | 3,384 | 26,533 | 14,679 | 0 |
| img | rows | 0.30 | 15,952,327 | 14,936 | 1,453 | 18,536 | 20,434 | 0 |
| img | webp | 0.30 | 7,440,157 | 6,940 | 5,400 | 45,617 | 10,520 | 0 |
| net | bonjour | 0.61 | 11,740,158 | 5,358 | 1,378 | 16,939 | 15,689 | 0 |
| net | cert | 0.56 | 32,830,404 | 16,212 | 1,652 | 21,485 | 17,594 | 0 |
| net | dbus | 0.48 | 160,021,015 | 93,524 | 948 | 7,188 | 2,566 | 1 |
| net | derp | 0.61 | 6,958,619 | 3,180 | 1,716 | 18,882 | 20,716 | 0 |
| net | disco | 0.61 | 6,763,215 | 3,091 | 370 | 4,234 | 7,295 | 0 |
| net | dns | 0.62 | 26,126,917 | 11,622 | 550 | 8,109 | 12,141 | 0 |
| net | fetch | 0.58 | 3,966,154 | 1,908 | 884 | 16,541 | 38,618 | 1 |
| net | frames | 0.53 | 41,840,501 | 21,975 | 1,046 | 14,776 | 17,069 | 0 |
| net | hello | 0.53 | 49,065,253 | 25,769 | 978 | 16,793 | 28,578 | 0 |
| net | irohaddress | 0.10 | 1,694,779 | 4,617 | 2,809 | 32,325 | 10,029 | 0 |
| net | irohnode | 0.15 | 44,936 | 82 | 6,227 | 44,954 | 3,651 | 0 |
| net | irohrelay | 0.14 | 2,390,177 | 4,770 | 1,115 | 13,532 | 6,807 | 3 |
| net | node | 2.27 | 2,534,320 | 309 | 2,342 | 22,694 | 10,291 | 1 |
| net | proxy | 0.50 | 12,587,312 | 7,059 | 1,558 | 22,919 | 54,890 | 0 |
| net | quic | 0.74 | 1,229,930 | 464 | 5,219 | 38,153 | 11,548 | 0 |
| net | quicframes | 0.19 | 12,873,256 | 19,213 | 435 | 9,239 | 8,139 | 0 |
| net | quicpackets | 0.19 | 7,253,252 | 10,825 | 218 | 2,334 | 736 | 0 |
| net | relaymap | 0.59 | 34,377,752 | 16,170 | 2,049 | 23,772 | 57,964 | 0 |
| net | relayurl | 0.19 | 4,527,064 | 6,756 | 2,711 | 32,041 | 17,233 | 0 |
| net | tcaddr | 0.58 | 136,922,819 | 65,638 | 953 | 11,857 | 14,584 | 1 |
| net | tcp | 0.59 | 17,000,972 | 7,996 | 995 | 13,774 | 20,767 | 0 |
| net | tls | 1.92 | 19,038,461 | 2,752 | 2,249 | 21,247 | 18,005 | 1 |
| net | wireguard | 0.59 | 2,117,710 | 989 | 707 | 8,115 | 5,172 | 0 |
| pkg | boxes | 0.44 | 21,416,844 | 13,554 | 263 | 2,665 | 5,012 | 0 |
| pkg | group | 0.44 | 52,177,931 | 33,024 | 675 | 9,051 | 24,781 | 0 |
| pkg | letters | 0.44 | 65,169,149 | 41,272 | 279 | 2,151 | 2,990 | 0 |
| pkg | mend | 0.44 | 1,660,596 | 1,051 | 311 | 3,748 | 1,151 | 0 |
| pkg | modules | 0.43 | 259,846 | 168 | 2,128 | 21,363 | 3,552 | 2 |
| pkg | pdftext | 0.44 | 15,363,298 | 9,723 | 740 | 9,354 | 13,453 | 0 |
| pkg | pixels | 0.44 | 3,592,283 | 2,273 | 1,509 | 13,836 | 6,821 | 0 |
| pkg | qrtext | 0.44 | 19,632,131 | 12,425 | 484 | 7,171 | 6,018 | 0 |
| pkg | round | 0.44 | 641,969 | 406 | 1,822 | 18,911 | 2,958 | 0 |
| twin | cert | 0.39 | 81,073,525 | 58,452 | 1,012 | 12,181 | 17,463 | 0 |
| twin | disco | 0.47 | 6,754,519 | 4,020 | 375 | 4,524 | 7,291 | 0 |
| twin | fetch | 0.47 | 33,116,265 | 19,712 | 665 | 12,515 | 38,550 | 0 |
| twin | proxy | 0.44 | 12,317,811 | 7,751 | 1,579 | 22,010 | 55,185 | 0 |
| twin | relaymap | 0.47 | 30,439,325 | 18,118 | 2,207 | 27,096 | 57,717 | 0 |
| twin | stun | 0.49 | 168,292,601 | 94,493 | 290 | 2,033 | 945 | 0 |
| twin | tcaddr | 0.49 | 108,935,045 | 61,130 | 950 | 12,623 | 14,440 | 0 |
| **all** | 103 | 61.67 | 2,103,077,027 | | | | | 14 |

Of the 14 stops two are the QR reader's one fault and 3 are the relay client's; nine were the harness's own (above).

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
