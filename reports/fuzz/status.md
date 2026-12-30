# Fuzzing: what ran and what it found

An experiment: nothing ships, no cryptographer has reviewed it. Linux x86-64, 4 cores, clang 18. How: `checks/fuzz/README.md`. Entry points: `surfaces.md`.

**One fault, in the port alone, now mended: the QR reader stopped on a picture** (`zxing.find.points`, desktop, "every code in a picture"). Where three corners make a grid whose points run off to infinity, the row's middle points reach
`Matrix.at` as 2^63-1 and `y * row` overflows: `trap: integer_overflow` at `bits.blood:69`. ZXing answers "no code": Java's ints stop at 2^31-1 and wrap. Smallest input so far: `checks/fuzz/found/modules/far-point` (177 bytes), run by
`checks/fuzz/found.sh`. **Mended by the packages session in `a9b6e79f3`** with Java's 32-bit steps: the input was red before and is green now, and 5,528 of the fuzzer's pictures by six calls (33,168 answers) are ZXing's.

**A second, in the port alone, mended too: iroh's relay client stopped at a status line that ends in half a character** (`read_upgrade`, `trap: utf8_boundary`). Found by the iroh session with `irohrelay`, and by the run here on its own; on main since `4ee6c1cde`,
and its input (`found/irohrelay/half-a-character`) is green.

**A third, in the port alone, mended by the iroh session on `vulti-wip/iroh-reset` `b6a51172`, not on main yet: iroh's node keeps a connection whose stream the other side has reset** (`blood/net/iroh/app/engine.blood`). `Routes.input` takes the failed stream out of the table; `Engine.sweep` ends a connection only when it finds a
stream to take out, so it never ends this one, `clear_away` waits for `over`, and the app has no handle to it any more. QUIC's own heartbeat then keeps it for as long as the other side answers: one of 128 places for those who dial us, or the relay's connection for one that
we dialled. No secret and no data is touched. Inputs `found/irohnode/reset-keeps-our-dial` (5 bytes) and `reset-keeps-their-dial` (12), red on main and green on that branch, where 1,977 kept inputs and 52,000 by search find nothing more. There a device that wants to hear no more may still speak, and the target now asks for that too.

Apart from these: no crash, trap or memory fault in the port, and no difference from the Rust, in 1,644 million inputs and 43 core hours. That is little for the crypto targets, which take some 100 to 1,700 a second.
This page is about the port. What concerns the released app goes to the coordinating session, not into a file.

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

2026-12-27T17:56:00 to 2026-12-30T17:07:46 UTC

| Program | Target | Core hours | Inputs | A second | Edges | Features | Corpus | Stops |
|---|---|--:|--:|--:|--:|--:|--:|--:|
| app | addresses | 0.03 | 1,351,538 | 11,078 | 1,589 | 21,730 | 10,589 | 0 |
| app | backupid | 0.15 | 11,823,777 | 21,576 | 1,144 | 17,084 | 14,939 | 0 |
| app | browser | 0.46 | 37,728,565 | 22,728 | 3,311 | 35,544 | 38,844 | 0 |
| app | fileparts | 0.03 | 562,703 | 4,612 | 1,166 | 12,475 | 4,728 | 0 |
| app | helper | 0.07 | 643,058 | 2,635 | 2,128 | 26,168 | 6,545 | 0 |
| app | kept | 0.03 | 2,296,641 | 18,824 | 1,796 | 17,093 | 10,150 | 0 |
| app | message | 0.15 | 7,369,855 | 13,448 | 1,759 | 26,889 | 16,243 | 0 |
| app | notetext | 0.15 | 1,215,476 | 2,213 | 2,202 | 24,466 | 10,800 | 0 |
| app | pieces | 0.07 | 10,835 | 44 | 2,463 | 15,782 | 599 | 0 |
| app | places | 0.15 | 4,397,289 | 8,024 | 955 | 16,253 | 8,714 | 0 |
| app | scanned | 0.15 | 4,763,180 | 8,676 | 968 | 17,259 | 11,664 | 0 |
| app | slottext | 0.15 | 20,503,627 | 37,415 | 1,247 | 17,698 | 19,588 | 0 |
| app | wrist | 0.07 | 54,676 | 224 | 5,115 | 37,871 | 2,980 | 0 |
| core | activitybox | 0.15 | 15,792,662 | 28,609 | 73 | 429 | 230 | 0 |
| core | backup | 2.25 | 2,019,841 | 249 | 1,725 | 18,119 | 11,035 | 0 |
| core | backuphead | 0.19 | 19,115,189 | 28,318 | 82 | 784 | 1,817 | 0 |
| core | barcode | 0.69 | 16,188,585 | 6,475 | 1,060 | 16,470 | 33,748 | 0 |
| core | codefile | 0.68 | 15,112,134 | 6,216 | 2,622 | 38,545 | 52,754 | 0 |
| core | codeplan | 0.14 | 1,293,195 | 2,649 | 1,944 | 19,966 | 7,107 | 0 |
| core | csv | 0.68 | 4,159,975 | 1,711 | 3,735 | 40,066 | 27,873 | 0 |
| core | dealing | 2.23 | 13,450,676 | 1,679 | 1,217 | 16,084 | 24,241 | 0 |
| core | entries | 0.14 | 296,430 | 606 | 3,034 | 29,549 | 5,900 | 0 |
| core | folders | 0.14 | 195,413 | 400 | 921 | 16,179 | 4,606 | 0 |
| core | getstore | 0.14 | 23,830 | 48 | 4,931 | 36,645 | 2,029 | 0 |
| core | handshake | 2.25 | 3,122,128 | 385 | 2,049 | 18,895 | 10,276 | 0 |
| core | health | 0.14 | 139,986 | 286 | 1,749 | 19,837 | 2,496 | 0 |
| core | hidden | 0.15 | 13,775,794 | 24,911 | 174 | 1,137 | 1,507 | 0 |
| core | listing | 0.14 | 239,279 | 490 | 5,371 | 49,983 | 6,463 | 0 |
| core | log | 0.68 | 33,643,691 | 13,828 | 1,983 | 23,670 | 42,932 | 0 |
| core | merging | 0.63 | 8,226 | 3 | 11,205 | 65,951 | 939 | 0 |
| core | mirroring | 1.21 | 1,206 | 0 | 9,387 | 57,788 | 200 | 0 |
| core | note | 0.59 | 2,246,207 | 1,056 | 1,168 | 13,407 | 10,030 | 0 |
| core | otp | 0.69 | 14,774,940 | 5,909 | 1,507 | 23,345 | 43,781 | 0 |
| core | package | 0.62 | 2,244,181 | 1,010 | 1,789 | 15,704 | 10,442 | 0 |
| core | pairtext | 0.64 | 37,928,149 | 16,419 | 993 | 17,712 | 23,598 | 0 |
| core | passkey | 0.12 | 629,953 | 1,475 | 1,633 | 17,219 | 4,659 | 0 |
| core | printed | 0.67 | 6,302,844 | 2,627 | 1,718 | 23,606 | 34,903 | 0 |
| core | quick | 0.68 | 6,017,166 | 2,474 | 2,112 | 20,969 | 20,698 | 0 |
| core | record | 2.25 | 760,159 | 93 | 5,119 | 31,540 | 7,696 | 0 |
| core | share | 0.67 | 35,962,632 | 14,805 | 1,691 | 19,861 | 38,184 | 0 |
| core | shared | 0.57 | 2,151,621 | 1,041 | 1,818 | 16,092 | 9,895 | 0 |
| core | sharing | 0.14 | 30,700 | 62 | 4,706 | 40,138 | 2,150 | 0 |
| core | site | 0.67 | 10,380,237 | 4,273 | 2,521 | 32,792 | 24,874 | 0 |
| core | slot | 0.45 | 8,630,373 | 5,327 | 503 | 4,637 | 2,113 | 1 |
| core | ssh | 0.64 | 17,465,038 | 7,563 | 873 | 15,683 | 24,734 | 0 |
| core | sync | 2.25 | 12,089,137 | 1,490 | 3,608 | 32,741 | 36,565 | 0 |
| core | text | 0.67 | 17,772,759 | 7,316 | 4,279 | 36,572 | 33,646 | 0 |
| core | things | 0.11 | 675,586 | 1,697 | 3,732 | 28,749 | 8,673 | 1 |
| core | transfer | 0.69 | 15,020,710 | 6,003 | 1,350 | 19,737 | 23,232 | 0 |
| core | unlock | 1.87 | 64,537,732 | 9,571 | 1,955 | 21,541 | 38,959 | 0 |
| core | vault | 0.67 | 38,789,803 | 15,969 | 1,302 | 19,348 | 43,654 | 0 |
| core | wifi | 0.69 | 37,781,158 | 15,106 | 467 | 8,227 | 18,436 | 0 |
| core | zone | 0.64 | 3,780,579 | 1,633 | 1,951 | 21,708 | 21,045 | 1 |
| help | mcp | 1.78 | 7,930,771 | 1,236 | 3,072 | 38,369 | 55,864 | 1 |
| help | member | 0.46 | 151,897,156 | 91,559 | 242 | 2,924 | 8,777 | 0 |
| img | board | 0.15 | 33,887,813 | 61,839 | 441 | 7,229 | 6,566 | 0 |
| img | cut | 0.35 | 717,880 | 575 | 1,964 | 25,031 | 6,632 | 0 |
| img | gif | 0.26 | 4,500,204 | 4,737 | 3,305 | 32,248 | 13,214 | 0 |
| img | image | 0.15 | 864,606 | 1,569 | 7,039 | 50,684 | 10,909 | 0 |
| img | jpeg | 0.24 | 6,562,052 | 7,720 | 4,504 | 38,368 | 9,956 | 0 |
| img | photo | 0.15 | 736,757 | 1,344 | 5,647 | 43,076 | 9,626 | 0 |
| img | png | 0.26 | 13,141,709 | 13,833 | 3,336 | 25,926 | 13,417 | 0 |
| img | rows | 0.26 | 14,122,637 | 14,928 | 1,372 | 18,536 | 19,055 | 0 |
| img | webp | 0.26 | 7,281,227 | 7,672 | 5,364 | 45,040 | 9,663 | 0 |
| net | bonjour | 0.56 | 11,135,688 | 5,545 | 1,378 | 16,939 | 14,547 | 0 |
| net | cert | 0.51 | 30,297,839 | 16,448 | 1,641 | 19,583 | 16,839 | 0 |
| net | dbus | 0.44 | 151,198,517 | 95,153 | 948 | 7,188 | 2,560 | 1 |
| net | derp | 0.56 | 6,873,198 | 3,429 | 1,716 | 18,882 | 20,655 | 0 |
| net | disco | 0.56 | 6,670,118 | 3,326 | 370 | 4,234 | 6,824 | 0 |
| net | dns | 0.57 | 23,800,186 | 11,525 | 550 | 8,109 | 11,835 | 0 |
| net | fetch | 0.52 | 3,831,747 | 2,057 | 884 | 16,541 | 36,917 | 1 |
| net | frames | 0.48 | 38,175,965 | 22,182 | 1,046 | 14,484 | 15,939 | 0 |
| net | hello | 0.48 | 45,116,836 | 26,230 | 978 | 16,547 | 27,204 | 0 |
| net | irohaddress | 0.07 | 1,193,261 | 4,870 | 2,808 | 31,468 | 7,909 | 0 |
| net | irohnode | 0.02 | 6,356 | 104 | 6,088 | 41,091 | 1,977 | 0 |
| net | irohrelay | 0.11 | 2,146,334 | 5,663 | 1,115 | 13,249 | 5,839 | 3 |
| net | node | 1.98 | 2,503,444 | 351 | 2,342 | 22,694 | 10,291 | 1 |
| net | proxy | 0.46 | 12,144,358 | 7,311 | 1,558 | 22,919 | 53,548 | 0 |
| net | quic | 0.60 | 1,137,947 | 524 | 5,219 | 38,153 | 10,984 | 0 |
| net | quicframes | 0.15 | 10,753,258 | 19,622 | 435 | 9,239 | 7,488 | 0 |
| net | quicpackets | 0.15 | 6,160,282 | 11,241 | 218 | 2,334 | 725 | 0 |
| net | relaymap | 0.54 | 32,607,774 | 16,782 | 2,049 | 23,610 | 55,691 | 0 |
| net | relayurl | 0.15 | 3,955,941 | 7,218 | 2,707 | 31,613 | 15,701 | 0 |
| net | tcaddr | 0.53 | 128,863,210 | 67,751 | 953 | 11,652 | 14,168 | 1 |
| net | tcp | 0.54 | 15,893,298 | 8,179 | 995 | 13,774 | 19,980 | 0 |
| net | tls | 1.79 | 18,796,126 | 2,920 | 2,245 | 21,247 | 17,816 | 1 |
| net | wireguard | 0.54 | 2,100,151 | 1,080 | 707 | 8,115 | 5,164 | 0 |
| pkg | boxes | 0.41 | 19,835,295 | 13,604 | 263 | 2,665 | 4,549 | 0 |
| pkg | group | 0.41 | 50,214,593 | 34,440 | 675 | 9,036 | 23,397 | 0 |
| pkg | letters | 0.40 | 63,110,473 | 43,315 | 279 | 2,144 | 2,629 | 0 |
| pkg | mend | 0.40 | 1,509,722 | 1,036 | 311 | 3,748 | 1,095 | 0 |
| pkg | modules | 0.40 | 248,934 | 174 | 2,126 | 21,363 | 3,540 | 2 |
| pkg | pdftext | 0.41 | 14,628,697 | 10,033 | 740 | 9,348 | 12,880 | 0 |
| pkg | pixels | 0.41 | 3,327,081 | 2,281 | 1,487 | 13,556 | 6,476 | 0 |
| pkg | qrtext | 0.41 | 18,770,479 | 12,874 | 484 | 7,137 | 5,701 | 0 |
| pkg | round | 0.41 | 623,130 | 427 | 1,822 | 18,911 | 2,894 | 0 |
| twin | cert | 0.35 | 73,820,294 | 58,355 | 1,002 | 12,181 | 16,850 | 0 |
| twin | disco | 0.43 | 6,054,761 | 3,886 | 375 | 4,501 | 6,842 | 0 |
| twin | fetch | 0.43 | 31,696,578 | 20,344 | 665 | 12,515 | 37,292 | 0 |
| twin | proxy | 0.41 | 11,766,950 | 8,021 | 1,579 | 22,010 | 53,895 | 0 |
| twin | relaymap | 0.43 | 28,740,465 | 18,447 | 2,205 | 26,905 | 56,150 | 0 |
| twin | stun | 0.46 | 159,480,705 | 96,130 | 290 | 2,027 | 894 | 0 |
| twin | tcaddr | 0.46 | 99,956,760 | 60,214 | 949 | 12,623 | 14,204 | 0 |
| **all** | 103 | 54.54 | 1,948,060,687 | | | | | 14 |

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
