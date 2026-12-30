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

Apart from these: no crash, trap or memory fault in the port, and no difference from the Rust, in 2,267 million inputs and 67 core hours. That is little for the crypto targets, which take some 100 to 1,700 a second.
This page is about the port. What concerns the released app goes to the coordinating session, not into a file.

**30 December, 22:00, Blood 0.0.27 as the project is to take it (`565f42c7`), main at `09c819502`:** all six programs that hold Blood (`core`, `net`, `help`, `app`, `pkg`, `img`) build with it, `help` for the first time, and 144,854 kept inputs of their 97 targets went through them: no trap, no difference from the Rust.
(`irohpage` with the package of `a24e84142`; with main's it stops on the fourth fault, as on 0.0.23. The core was main's own; no port was changed for it.) The compiler was built here by the recipe in `../fork/move-0.0.27/compiler.md` and is the file named there, `f77f9ca7...712b`: a second build of the same bytes.
Its seed: `blood-0.0.27-linux-x86_64.tar.gz` from github.com/anomalyco/blood, release v0.0.27, SHA-256 `cf8ed8424b7a6bf28425c3464ba9f4d4c005bd0a3c424a14df612ece0e28878a`. Kept inputs only so far, no search; not run: the address sanitizer with this compiler.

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

2026-12-27T17:56:00 to 2026-12-30T21:31:53 UTC

| Program | Target | Core hours | Inputs | A second | Edges | Features | Corpus | Stops |
|---|---|--:|--:|--:|--:|--:|--:|--:|
| app | addresses | 0.10 | 3,128,778 | 8,548 | 1,666 | 23,798 | 16,928 | 0 |
| app | backupid | 0.22 | 18,889,284 | 23,850 | 1,151 | 17,473 | 19,071 | 0 |
| app | browser | 0.53 | 42,042,419 | 22,081 | 3,317 | 36,738 | 41,442 | 0 |
| app | fileparts | 0.10 | 2,095,595 | 5,725 | 1,220 | 15,118 | 9,141 | 0 |
| app | helper | 0.14 | 1,324,710 | 2,709 | 2,168 | 27,581 | 9,307 | 0 |
| app | kept | 0.10 | 6,551,709 | 17,852 | 1,944 | 23,298 | 16,646 | 0 |
| app | message | 0.22 | 9,601,112 | 12,122 | 1,774 | 28,405 | 19,434 | 0 |
| app | notetext | 0.22 | 1,662,640 | 2,096 | 2,219 | 25,806 | 13,004 | 0 |
| app | pieces | 0.14 | 23,538 | 48 | 2,464 | 15,933 | 918 | 0 |
| app | places | 0.22 | 5,855,872 | 7,393 | 956 | 16,358 | 10,459 | 0 |
| app | scanned | 0.22 | 7,390,574 | 9,319 | 986 | 17,514 | 14,183 | 0 |
| app | slottext | 0.22 | 28,786,655 | 36,346 | 1,290 | 18,254 | 25,406 | 0 |
| app | wrist | 0.14 | 102,695 | 210 | 5,197 | 40,163 | 4,004 | 0 |
| core | activitybox | 0.17 | 18,272,202 | 29,235 | 73 | 429 | 252 | 0 |
| core | backup | 2.72 | 2,375,513 | 242 | 1,728 | 18,188 | 11,789 | 0 |
| core | backuphead | 0.21 | 21,249,880 | 28,446 | 82 | 784 | 1,834 | 0 |
| core | barcode | 0.80 | 17,946,087 | 6,261 | 1,060 | 16,470 | 35,667 | 0 |
| core | codefile | 0.78 | 16,609,864 | 5,938 | 2,622 | 38,859 | 55,327 | 0 |
| core | codeplan | 0.22 | 2,286,779 | 2,883 | 1,945 | 20,302 | 9,164 | 0 |
| core | csv | 0.78 | 4,652,226 | 1,663 | 3,740 | 40,424 | 29,466 | 0 |
| core | dealing | 2.63 | 16,285,995 | 1,722 | 1,226 | 16,168 | 26,589 | 0 |
| core | entries | 0.22 | 522,136 | 657 | 3,039 | 29,765 | 7,149 | 0 |
| core | folders | 0.22 | 318,572 | 401 | 931 | 16,383 | 5,373 | 0 |
| core | getstore | 0.22 | 40,131 | 50 | 4,940 | 37,045 | 2,261 | 0 |
| core | handshake | 2.72 | 3,686,998 | 376 | 2,053 | 19,047 | 11,318 | 0 |
| core | health | 0.22 | 220,423 | 277 | 1,749 | 19,879 | 2,961 | 0 |
| core | hidden | 0.17 | 15,945,428 | 25,512 | 174 | 1,139 | 1,620 | 0 |
| core | listing | 0.22 | 373,255 | 470 | 5,407 | 51,360 | 7,795 | 0 |
| core | log | 0.78 | 39,204,768 | 14,006 | 1,986 | 23,670 | 45,515 | 0 |
| core | merging | 1.07 | 14,235 | 3 | 11,260 | 66,224 | 1,014 | 0 |
| core | mirroring | 2.13 | 2,211 | 0 | 9,387 | 57,788 | 200 | 0 |
| core | note | 0.69 | 2,573,990 | 1,032 | 1,169 | 13,562 | 10,835 | 0 |
| core | otp | 0.80 | 16,554,806 | 5,772 | 1,507 | 23,408 | 45,614 | 0 |
| core | package | 0.72 | 2,568,528 | 993 | 1,789 | 15,792 | 11,130 | 0 |
| core | pairtext | 0.74 | 45,178,950 | 16,883 | 996 | 17,747 | 24,509 | 0 |
| core | passkey | 0.20 | 1,146,276 | 1,565 | 1,677 | 17,760 | 6,331 | 0 |
| core | printed | 0.77 | 6,935,825 | 2,508 | 1,718 | 23,812 | 36,422 | 0 |
| core | quick | 0.78 | 6,591,925 | 2,355 | 2,113 | 20,969 | 21,655 | 0 |
| core | record | 2.72 | 884,008 | 90 | 5,141 | 31,799 | 8,140 | 0 |
| core | share | 0.78 | 40,513,691 | 14,495 | 1,691 | 19,861 | 40,670 | 0 |
| core | shared | 0.69 | 2,484,365 | 996 | 1,820 | 16,114 | 10,654 | 0 |
| core | sharing | 0.22 | 45,071 | 56 | 4,708 | 40,392 | 2,305 | 0 |
| core | site | 0.78 | 11,753,888 | 4,203 | 2,521 | 32,903 | 26,124 | 0 |
| core | slot | 0.57 | 10,526,804 | 5,142 | 503 | 4,637 | 2,380 | 1 |
| core | ssh | 0.74 | 20,730,349 | 7,749 | 875 | 15,683 | 25,658 | 0 |
| core | sync | 2.72 | 14,241,517 | 1,453 | 3,650 | 33,010 | 38,805 | 0 |
| core | text | 0.78 | 19,744,606 | 7,064 | 4,279 | 36,572 | 35,409 | 0 |
| core | things | 0.20 | 1,208,149 | 1,718 | 3,755 | 29,890 | 11,660 | 1 |
| core | transfer | 0.80 | 16,783,878 | 5,852 | 1,360 | 19,997 | 24,690 | 0 |
| core | unlock | 2.34 | 78,507,226 | 9,311 | 1,956 | 21,541 | 43,152 | 0 |
| core | vault | 0.78 | 43,556,815 | 15,578 | 1,304 | 19,348 | 46,125 | 0 |
| core | wifi | 0.80 | 42,899,820 | 14,958 | 467 | 8,227 | 19,120 | 0 |
| core | zone | 0.74 | 4,227,872 | 1,577 | 1,951 | 21,742 | 22,343 | 1 |
| help | mcp | 2.05 | 8,921,813 | 1,209 | 3,072 | 38,516 | 59,512 | 1 |
| help | member | 0.53 | 176,194,083 | 92,587 | 242 | 2,927 | 9,114 | 0 |
| img | board | 0.22 | 53,358,516 | 67,286 | 441 | 7,309 | 7,576 | 0 |
| img | cut | 0.41 | 901,694 | 604 | 1,969 | 25,154 | 7,265 | 0 |
| img | gif | 0.33 | 5,128,321 | 4,295 | 3,326 | 32,879 | 14,677 | 0 |
| img | image | 0.22 | 1,324,326 | 1,665 | 7,141 | 52,507 | 13,387 | 0 |
| img | jpeg | 0.30 | 7,394,862 | 6,759 | 4,537 | 38,368 | 11,336 | 0 |
| img | photo | 0.22 | 1,153,992 | 1,457 | 5,687 | 44,905 | 12,531 | 0 |
| img | png | 0.33 | 16,570,442 | 13,878 | 3,453 | 26,798 | 16,223 | 0 |
| img | rows | 0.33 | 17,701,416 | 14,875 | 1,464 | 19,111 | 21,970 | 0 |
| img | webp | 0.33 | 7,652,148 | 6,408 | 5,417 | 45,617 | 10,927 | 0 |
| net | bonjour | 0.64 | 12,122,185 | 5,238 | 1,378 | 16,939 | 16,372 | 0 |
| net | cert | 0.60 | 34,618,137 | 16,123 | 1,652 | 21,896 | 18,258 | 0 |
| net | dbus | 0.51 | 166,859,873 | 91,031 | 1,001 | 7,436 | 2,683 | 1 |
| net | derp | 0.64 | 7,039,257 | 3,047 | 1,716 | 18,933 | 20,847 | 0 |
| net | disco | 0.64 | 6,849,418 | 2,965 | 370 | 4,234 | 7,328 | 0 |
| net | dns | 0.66 | 27,529,124 | 11,615 | 550 | 8,109 | 12,811 | 0 |
| net | fetch | 0.61 | 4,072,650 | 1,851 | 884 | 16,559 | 39,509 | 1 |
| net | frames | 0.56 | 45,403,361 | 22,399 | 1,046 | 14,776 | 17,373 | 0 |
| net | hello | 0.56 | 51,948,952 | 25,641 | 978 | 16,793 | 29,565 | 0 |
| net | irohaddress | 0.14 | 2,348,522 | 4,802 | 2,852 | 32,666 | 11,956 | 0 |
| net | irohnode | 0.28 | 95,807 | 93 | 6,381 | 46,145 | 4,431 | 0 |
| net | irohpage | 0.07 | 13,616 | 53 | 6,713 | 56,476 | 3,086 | 1 |
| net | irohrelay | 0.17 | 2,622,931 | 4,210 | 1,117 | 13,646 | 7,331 | 3 |
| net | node | 2.47 | 2,554,904 | 287 | 2,342 | 22,694 | 10,291 | 1 |
| net | proxy | 0.53 | 13,291,486 | 6,977 | 1,560 | 22,919 | 56,312 | 0 |
| net | quic | 0.87 | 1,352,700 | 431 | 5,219 | 38,403 | 12,301 | 0 |
| net | quicframes | 0.22 | 14,882,578 | 18,791 | 435 | 9,239 | 8,760 | 0 |
| net | quicpackets | 0.22 | 8,137,282 | 10,274 | 218 | 2,413 | 931 | 0 |
| net | relaymap | 0.62 | 35,784,082 | 15,918 | 2,049 | 23,886 | 59,154 | 0 |
| net | relayurl | 0.22 | 5,096,580 | 6,435 | 2,738 | 32,702 | 18,572 | 0 |
| net | tcaddr | 0.61 | 145,946,605 | 66,099 | 1,032 | 11,857 | 14,763 | 1 |
| net | tcp | 0.62 | 17,998,233 | 8,006 | 995 | 13,774 | 21,492 | 0 |
| net | tls | 2.06 | 19,344,954 | 2,614 | 2,249 | 21,256 | 18,338 | 1 |
| net | wireguard | 0.63 | 2,133,171 | 942 | 707 | 8,115 | 5,182 | 0 |
| pkg | boxes | 0.47 | 23,625,902 | 13,881 | 263 | 2,665 | 5,475 | 0 |
| pkg | group | 0.47 | 56,542,615 | 33,221 | 675 | 9,051 | 25,948 | 0 |
| pkg | letters | 0.47 | 70,624,188 | 41,519 | 279 | 2,151 | 3,163 | 0 |
| pkg | mend | 0.47 | 1,899,190 | 1,116 | 311 | 3,748 | 1,183 | 0 |
| pkg | modules | 0.46 | 275,160 | 165 | 2,128 | 21,476 | 3,616 | 2 |
| pkg | pdftext | 0.47 | 16,735,377 | 9,832 | 740 | 9,354 | 14,021 | 0 |
| pkg | pixels | 0.47 | 3,886,816 | 2,282 | 1,517 | 13,836 | 7,063 | 0 |
| pkg | qrtext | 0.47 | 21,238,219 | 12,478 | 484 | 7,190 | 6,323 | 0 |
| pkg | round | 0.47 | 671,001 | 394 | 1,822 | 18,911 | 3,064 | 0 |
| twin | cert | 0.42 | 87,309,247 | 57,859 | 1,013 | 12,858 | 18,267 | 0 |
| twin | disco | 0.50 | 7,651,799 | 4,246 | 375 | 4,524 | 7,347 | 0 |
| twin | fetch | 0.50 | 34,908,752 | 19,361 | 665 | 12,551 | 40,213 | 0 |
| twin | proxy | 0.48 | 12,988,895 | 7,586 | 1,579 | 22,059 | 56,744 | 0 |
| twin | relaymap | 0.50 | 32,468,485 | 18,018 | 2,208 | 27,135 | 59,748 | 0 |
| twin | stun | 0.53 | 178,897,184 | 94,007 | 290 | 2,033 | 985 | 0 |
| twin | tcaddr | 0.53 | 116,198,815 | 61,028 | 950 | 12,623 | 14,959 | 0 |
| **all** | 104 | 67.33 | 2,267,390,309 | | | | | 15 |

Of the 15 stops two are the QR reader's one fault, 3 are the relay client's and one is the fifth fault's known input, met before its mend was in the run; nine were the harness's own (above).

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
