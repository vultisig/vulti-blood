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

**A fourth, three times over, in the port alone, mended by the iroh session, on main since `8652c3e9a`: iroh for a program without sockets (`blood/net/iroh/page`, the web demo's; an experiment, off until it is turned on) asks to be called again at once, over and over, with nothing to do.** `next_at` names a time that has passed:
| Input in `found/irohpage/` | When | Where |
|---|---|---|
| `awake-while-it-seeks` (5 bytes) | no relay answers: all of each search for one, 10 s, then a pause of 1 to 60 s, then again | `Node.next_at` counts `seek_at`, which is when the search under way began |
| `awake-with-a-code` (5 bytes) | a code is on the screen, automatic sync is on both ways and knows another device: as long as the code is there | `Lane.next_at` counts `next_round`, which `Lane.reach` lets pass while a code waits |
| `awake-after-an-address-in-vain` (46 bytes) | the address was asked for without a relay, and then no more: from 4 s on until it is asked for again | `Lane.next_at` counts `asked + HOST_WAIT`, which only `Lane.address` takes away |

The page then sets a timer of 1 ms each time (`vd_link_turn`). It costs power, and nothing is lost, sent or shown by it. The third shows alone only once the first is mended. 
**A fifth, in the same package, found by the iroh session with this target and mended with it: a dial lost sight of.** A session that ended while its device was being dialled anew freed that device; the next round dialled again over the first dial's number, and that connection was never let go: a place of 64, held for good.
Input `a-dial-lost-sight-of` (103 bytes). The four inputs are green on main at `a07bbd5d6`, and so are the 3,976 kept ones; with my three trial lines alone the fifth is red. My own first 30,000 inputs had not found it. Read, not run: the app's own road (`blood/net/road/auto.blood`) keeps each dial in a list of its own, and cannot lose one this way.

Apart from these: no crash, trap or memory fault in the port, and no difference from the Rust, in 2,697 million inputs and 86 core hours. That is little for the crypto targets, which take some 100 to 1,700 a second.
This page is about the port. What concerns the released app goes to the coordinating session, not into a file.

**30 December, 22:00, Blood 0.0.27 as the project is to take it (`565f42c7`), main at `09c819502`:** all six programs that hold Blood (`core`, `net`, `help`, `app`, `pkg`, `img`) build with it, `help` for the first time, and 144,854 kept inputs of their 97 targets went through them: no trap, no difference from the Rust.
(`irohpage` with the package that mends the fourth and the fifth fault, by now on main. The core was main's own; no port was changed for it.) The compiler was built here by the recipe in `../fork/move-0.0.27/compiler.md` and is the file named there, `f77f9ca7...712b`: a second build of the same bytes.
Its seed: `blood-0.0.27-linux-x86_64.tar.gz` from github.com/anomalyco/blood, release v0.0.27, SHA-256 `cf8ed8424b7a6bf28425c3464ba9f4d4c005bd0a3c424a14df612ece0e28878a`. Since then the long run searches with this compiler.

**1 January 2027, build 4443, main `2375bfc61`, Linux x86-64** (compiler `565f42c7`, toolkit `7877893d`): nine inputs in `found/` green; 148,257 kept inputs of 97 targets, no trap and no difference from the Rust. Kept inputs only: the long search (2,697 million) was over on 31 December and is of older code.
Since `071fb4fd0` only `blood/pkg_zxing`, `blood/pkg_ocr` and the picture decoders are as they were; `blood/net` (`tcp6`, `road`), the app's own core, two helpers and `mac/blood-ffi/reconcile.blood` changed, and no long search has been over them as they are now. `net` did not build on that commit: the harness did not know the raw frames of `road/way.blood`; it was built with the harness of `a3939a9fa`.
Not fuzzed here: `blood/net/ways` (one link over several ways; it has a random test of its own, `fuzz.blood`), and what becomes of a raw frame after it is read. Not run: `twin`, the address sanitizer.

**31 December, the move to 0.0.27 with the night's mends, `071fb4fd0`** (compiler `565f42c7`, `f77f9ca7...712b`; toolkit `7877893d`): the six programs build, the nine inputs in `found/` are green, and 148,257 kept inputs of 97 targets give no trap and no difference from the Rust.
`checks/walks/gate.sh` did not build there, for a sheet had no name in the walker; on `238107777`, which names it and changes nothing the fuzzers are built from, it is green with its five kept walks. Linux x86-64 alone; the `twin` program (the network code beside its original) was not built from it.

**31 December, 05:23 UTC: the long run is stopped**, by the coordinating session's order; no new target or search from here. The counts below are the last. The inputs in `checks/fuzz/corpus` are those packed until 30 December; what the run added on the 31st is not packed.

**31 December, the app's storage, read and walked, not fuzzed:** a file that cannot be read for a moment was taken for one that is not there. The core session mends it (`vulti-wip/slot-unreadable`, `vulti-wip/listed-folders`; not on main yet). `checks/walks` has a disk whose reads fail since `fecbe440b`, on a branch with that mend.

**31 December, main at `a07bbd5d6`, the same compiler:** all six built anew, and the address sanitizer has nothing to say of 500,908 kept inputs of 95 targets, at most 6,000 a target by lot. Memory that is never given back was asked for too: eleven targets report some at their end, at most three objects from any one place, all of it the vault or session that the harness makes once and keeps.
Main's new reading of a slot (a damaged decoy is made anew, one of a later version is never written over) is in `slottext` as far as the text goes; what follows from it on disk is not fuzzed.

**30 December, late, main at `1bea08b0a`:** `core`, `net` and `app` built anew; the inputs in `found/` of before are green. One new target, `irohpage`: the web demo's iroh, two honest devices and a third that has the node alone, with a relay in memory. The third dials, says frames and bytes that are none, forges with the session's keys;
the relay says what it likes, breaks, loses packets, is away; codes are shown and scanned, automatic sync goes on and off, time goes by. It stops on a trap; a frame lost, changed, out of order or in another session; a code answered by a `hello` that is not its own; a code shown and scanned that does not connect;
a stranger without the first byte let in, or kept at the door over 15 s; a frame over 1 MiB given out; a WebSocket used after it closed, or two to one relay; something left when all are gone; and a clock that never sleeps, which is what it found. The ten faults planted for it are caught.
The address sanitizer has nothing to say of its 1,699 kept inputs. All but the first look ran with the three lines mended in the copy; the long run has the mended package. It is slow, some 50 inputs a second.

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

2026-12-27T17:56:00 to 2026-12-31T05:23:16 UTC

| Program | Target | Core hours | Inputs | A second | Edges | Features | Corpus | Stops |
|---|---|--:|--:|--:|--:|--:|--:|--:|
| app | addresses | 0.20 | 4,582,005 | 6,259 | 1,666 | 24,201 | 21,351 | 0 |
| app | backupid | 0.32 | 30,111,169 | 26,002 | 1,151 | 17,473 | 23,444 | 0 |
| app | browser | 0.63 | 46,842,259 | 20,635 | 3,317 | 36,738 | 44,565 | 0 |
| app | fileparts | 0.20 | 3,753,823 | 5,128 | 1,220 | 15,502 | 12,255 | 0 |
| app | helper | 0.24 | 2,214,266 | 2,586 | 2,168 | 27,971 | 12,120 | 0 |
| app | kept | 0.20 | 9,621,782 | 13,126 | 1,944 | 23,476 | 21,271 | 0 |
| app | message | 0.32 | 11,602,092 | 10,019 | 1,774 | 28,405 | 22,156 | 0 |
| app | notetext | 0.32 | 2,166,529 | 1,869 | 2,219 | 26,269 | 15,981 | 0 |
| app | pieces | 0.24 | 39,287 | 45 | 2,464 | 15,933 | 1,103 | 0 |
| app | places | 0.32 | 7,347,498 | 6,344 | 965 | 16,709 | 12,410 | 0 |
| app | scanned | 0.32 | 11,658,402 | 10,059 | 986 | 17,923 | 16,263 | 0 |
| app | slottext | 0.32 | 38,198,729 | 32,986 | 1,290 | 18,483 | 32,186 | 0 |
| app | wrist | 0.24 | 156,269 | 182 | 5,197 | 40,163 | 4,721 | 0 |
| core | activitybox | 0.21 | 22,281,610 | 29,908 | 77 | 432 | 286 | 0 |
| core | backup | 3.39 | 2,835,660 | 232 | 1,728 | 18,188 | 13,027 | 0 |
| core | backuphead | 0.24 | 24,652,024 | 28,433 | 83 | 784 | 1,878 | 0 |
| core | barcode | 0.97 | 21,454,573 | 6,172 | 1,076 | 16,857 | 38,907 | 0 |
| core | codefile | 0.95 | 18,980,331 | 5,569 | 2,622 | 39,152 | 60,294 | 0 |
| core | codeplan | 0.34 | 3,612,414 | 2,960 | 1,945 | 20,832 | 11,764 | 0 |
| core | csv | 0.95 | 5,481,532 | 1,606 | 3,740 | 40,424 | 31,995 | 0 |
| core | dealing | 3.16 | 19,690,080 | 1,729 | 1,226 | 16,409 | 29,834 | 0 |
| core | entries | 0.34 | 813,347 | 666 | 3,039 | 30,161 | 8,656 | 0 |
| core | folders | 0.34 | 508,570 | 416 | 940 | 16,917 | 6,680 | 0 |
| core | getstore | 0.34 | 61,451 | 49 | 4,941 | 37,045 | 2,499 | 0 |
| core | handshake | 3.32 | 4,308,757 | 360 | 2,054 | 19,047 | 12,789 | 0 |
| core | health | 0.36 | 369,842 | 288 | 1,749 | 20,095 | 3,681 | 0 |
| core | hidden | 0.21 | 19,823,140 | 26,608 | 174 | 1,139 | 1,825 | 0 |
| core | listing | 0.36 | 573,351 | 447 | 5,407 | 52,967 | 9,659 | 0 |
| core | log | 0.95 | 44,785,857 | 13,137 | 1,986 | 23,670 | 49,993 | 0 |
| core | merging | 1.73 | 22,355 | 3 | 11,262 | 66,250 | 1,014 | 0 |
| core | mirroring | 3.38 | 3,618 | 0 | 9,387 | 57,788 | 200 | 0 |
| core | note | 0.86 | 3,028,163 | 975 | 1,169 | 13,647 | 11,842 | 0 |
| core | otp | 0.97 | 19,411,487 | 5,581 | 1,507 | 23,408 | 49,686 | 0 |
| core | package | 0.89 | 3,007,892 | 941 | 1,789 | 16,250 | 12,587 | 0 |
| core | pairtext | 0.91 | 54,204,415 | 16,495 | 996 | 18,003 | 27,291 | 0 |
| core | passkey | 0.32 | 1,783,683 | 1,538 | 1,677 | 18,292 | 8,465 | 0 |
| core | printed | 0.94 | 8,059,279 | 2,387 | 1,735 | 24,949 | 39,579 | 0 |
| core | quick | 0.95 | 7,247,275 | 2,114 | 2,113 | 20,969 | 22,965 | 0 |
| core | record | 3.39 | 1,060,963 | 86 | 5,145 | 32,097 | 9,051 | 0 |
| core | share | 0.95 | 48,355,807 | 14,201 | 1,691 | 19,861 | 44,457 | 0 |
| core | shared | 0.86 | 2,937,655 | 946 | 1,820 | 16,136 | 11,594 | 0 |
| core | sharing | 0.36 | 68,830 | 52 | 4,708 | 40,392 | 2,503 | 0 |
| core | site | 0.95 | 13,611,127 | 3,996 | 2,521 | 33,152 | 28,352 | 0 |
| core | slot | 0.74 | 13,427,848 | 5,053 | 503 | 4,637 | 2,686 | 1 |
| core | ssh | 0.91 | 25,108,089 | 7,638 | 883 | 16,051 | 27,763 | 0 |
| core | sync | 3.39 | 17,045,218 | 1,395 | 3,652 | 33,075 | 43,617 | 0 |
| core | text | 0.95 | 23,725,331 | 6,965 | 4,279 | 36,572 | 37,855 | 0 |
| core | things | 0.31 | 1,990,493 | 1,759 | 3,770 | 31,029 | 14,767 | 1 |
| core | transfer | 0.97 | 19,695,707 | 5,662 | 1,368 | 20,709 | 27,820 | 0 |
| core | unlock | 3.01 | 96,353,975 | 8,885 | 1,956 | 21,541 | 48,337 | 0 |
| core | vault | 0.95 | 52,427,910 | 15,388 | 1,304 | 19,505 | 50,160 | 0 |
| core | wifi | 0.97 | 54,806,464 | 15,758 | 474 | 8,482 | 20,156 | 0 |
| core | zone | 0.91 | 5,093,073 | 1,548 | 1,951 | 21,751 | 24,609 | 1 |
| help | mcp | 2.45 | 10,216,422 | 1,158 | 3,072 | 38,516 | 62,913 | 1 |
| help | member | 0.63 | 208,935,346 | 92,042 | 247 | 2,927 | 9,639 | 0 |
| img | board | 0.32 | 70,590,270 | 60,906 | 443 | 7,309 | 10,206 | 0 |
| img | cut | 0.52 | 1,142,909 | 615 | 1,993 | 25,189 | 8,145 | 0 |
| img | gif | 0.43 | 5,865,617 | 3,760 | 3,341 | 33,227 | 15,917 | 0 |
| img | image | 0.32 | 1,832,536 | 1,578 | 7,216 | 54,482 | 16,759 | 0 |
| img | jpeg | 0.41 | 8,321,570 | 5,699 | 4,566 | 39,964 | 13,319 | 0 |
| img | photo | 0.32 | 1,555,851 | 1,340 | 5,962 | 47,120 | 14,304 | 0 |
| img | png | 0.43 | 20,900,581 | 13,389 | 3,539 | 28,631 | 19,728 | 0 |
| img | rows | 0.43 | 22,283,641 | 14,321 | 1,496 | 19,510 | 25,403 | 0 |
| img | webp | 0.43 | 8,136,634 | 5,212 | 5,470 | 46,566 | 12,595 | 0 |
| net | bonjour | 0.76 | 13,465,044 | 4,912 | 1,378 | 17,242 | 18,715 | 0 |
| net | cert | 0.71 | 40,192,664 | 15,614 | 1,830 | 21,984 | 20,390 | 0 |
| net | dbus | 0.61 | 187,095,190 | 85,043 | 1,003 | 7,436 | 2,914 | 1 |
| net | derp | 0.76 | 8,778,412 | 3,195 | 1,716 | 19,246 | 23,179 | 0 |
| net | disco | 0.76 | 8,591,247 | 3,138 | 370 | 4,267 | 8,937 | 0 |
| net | dns | 0.78 | 32,090,940 | 11,473 | 550 | 8,109 | 14,278 | 0 |
| net | fetch | 0.73 | 4,507,084 | 1,713 | 884 | 16,701 | 43,294 | 1 |
| net | frames | 0.68 | 53,028,713 | 21,609 | 1,046 | 14,809 | 19,784 | 0 |
| net | hello | 0.66 | 60,493,540 | 25,289 | 981 | 16,793 | 32,214 | 0 |
| net | irohaddress | 0.24 | 3,868,716 | 4,524 | 3,127 | 33,974 | 16,306 | 0 |
| net | irohnode | 0.69 | 356,152 | 144 | 6,388 | 46,801 | 7,515 | 0 |
| net | irohpage | 0.47 | 104,918 | 61 | 6,724 | 56,958 | 5,154 | 1 |
| net | irohrelay | 0.28 | 4,068,222 | 4,109 | 1,117 | 14,499 | 11,242 | 3 |
| net | node | 2.97 | 3,033,521 | 283 | 2,342 | 22,694 | 11,364 | 1 |
| net | proxy | 0.63 | 14,915,755 | 6,567 | 1,560 | 22,919 | 59,801 | 0 |
| net | quic | 1.27 | 2,029,001 | 443 | 5,219 | 38,840 | 15,671 | 0 |
| net | quicframes | 0.32 | 19,758,644 | 17,062 | 435 | 9,239 | 11,132 | 0 |
| net | quicpackets | 0.32 | 11,485,450 | 9,918 | 218 | 2,413 | 1,530 | 0 |
| net | relaymap | 0.74 | 39,193,633 | 14,651 | 2,049 | 24,114 | 63,256 | 0 |
| net | relayurl | 0.32 | 6,156,693 | 5,312 | 3,040 | 33,918 | 21,617 | 0 |
| net | tcaddr | 0.73 | 173,985,825 | 66,028 | 1,037 | 11,857 | 16,575 | 1 |
| net | tcp | 0.74 | 20,658,359 | 7,722 | 995 | 13,774 | 23,125 | 0 |
| net | tls | 2.46 | 23,719,848 | 2,681 | 2,322 | 21,996 | 21,059 | 1 |
| net | wireguard | 0.75 | 2,521,015 | 937 | 707 | 8,115 | 5,839 | 0 |
| pkg | boxes | 0.57 | 28,202,558 | 13,637 | 264 | 2,665 | 6,744 | 0 |
| pkg | group | 0.57 | 63,535,042 | 30,708 | 675 | 9,051 | 29,145 | 0 |
| pkg | letters | 0.57 | 80,451,748 | 38,903 | 279 | 2,164 | 3,850 | 0 |
| pkg | mend | 0.57 | 2,234,791 | 1,081 | 311 | 3,794 | 1,375 | 0 |
| pkg | modules | 0.57 | 308,048 | 151 | 2,128 | 21,476 | 3,653 | 2 |
| pkg | pdftext | 0.57 | 19,090,764 | 9,231 | 742 | 9,382 | 15,599 | 0 |
| pkg | pixels | 0.57 | 4,586,179 | 2,215 | 1,517 | 15,296 | 7,889 | 0 |
| pkg | qrtext | 0.57 | 24,404,072 | 11,800 | 484 | 7,190 | 7,207 | 0 |
| pkg | round | 0.57 | 727,623 | 351 | 1,822 | 18,911 | 3,227 | 0 |
| twin | cert | 0.52 | 102,132,385 | 54,441 | 1,015 | 13,478 | 20,392 | 0 |
| twin | disco | 0.60 | 9,656,207 | 4,453 | 375 | 4,553 | 9,170 | 0 |
| twin | fetch | 0.60 | 41,339,035 | 19,059 | 666 | 12,551 | 43,881 | 0 |
| twin | proxy | 0.58 | 14,722,007 | 7,084 | 1,579 | 22,138 | 60,266 | 0 |
| twin | relaymap | 0.60 | 37,056,575 | 17,092 | 2,211 | 27,505 | 63,710 | 0 |
| twin | stun | 0.63 | 207,923,303 | 91,596 | 290 | 2,035 | 1,044 | 0 |
| twin | tcaddr | 0.63 | 136,070,866 | 59,916 | 950 | 12,623 | 16,606 | 0 |
| **all** | 104 | 86.28 | 2,697,324,472 | | | | | 15 |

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
