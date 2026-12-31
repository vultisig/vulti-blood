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

Apart from these: no crash, trap or memory fault in the port, and no difference from the Rust, in 2,489 million inputs and 77 core hours. That is little for the crypto targets, which take some 100 to 1,700 a second.
This page is about the port. What concerns the released app goes to the coordinating session, not into a file.

**30 December, 22:00, Blood 0.0.27 as the project is to take it (`565f42c7`), main at `09c819502`:** all six programs that hold Blood (`core`, `net`, `help`, `app`, `pkg`, `img`) build with it, `help` for the first time, and 144,854 kept inputs of their 97 targets went through them: no trap, no difference from the Rust.
(`irohpage` with the package that mends the fourth and the fifth fault, by now on main. The core was main's own; no port was changed for it.) The compiler was built here by the recipe in `../fork/move-0.0.27/compiler.md` and is the file named there, `f77f9ca7...712b`: a second build of the same bytes.
Its seed: `blood-0.0.27-linux-x86_64.tar.gz` from github.com/anomalyco/blood, release v0.0.27, SHA-256 `cf8ed8424b7a6bf28425c3464ba9f4d4c005bd0a3c424a14df612ece0e28878a`. Since then the long run searches with this compiler.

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

2026-12-27T17:56:00 to 2026-12-31T01:38:57 UTC

| Program | Target | Core hours | Inputs | A second | Edges | Features | Corpus | Stops |
|---|---|--:|--:|--:|--:|--:|--:|--:|
| app | addresses | 0.15 | 3,986,593 | 7,261 | 1,666 | 23,798 | 19,034 | 0 |
| app | backupid | 0.27 | 25,692,881 | 26,351 | 1,151 | 17,473 | 21,719 | 0 |
| app | browser | 0.58 | 43,881,747 | 21,026 | 3,317 | 36,738 | 42,959 | 0 |
| app | fileparts | 0.15 | 2,938,537 | 5,352 | 1,220 | 15,191 | 10,900 | 0 |
| app | helper | 0.19 | 1,869,488 | 2,781 | 2,168 | 27,581 | 10,329 | 0 |
| app | kept | 0.15 | 7,888,130 | 14,342 | 1,944 | 23,298 | 19,283 | 0 |
| app | message | 0.27 | 10,674,414 | 10,948 | 1,774 | 28,405 | 21,068 | 0 |
| app | notetext | 0.27 | 1,929,781 | 1,977 | 2,219 | 25,969 | 14,791 | 0 |
| app | pieces | 0.19 | 31,611 | 46 | 2,464 | 15,933 | 1,076 | 0 |
| app | places | 0.27 | 6,648,347 | 6,818 | 964 | 16,358 | 10,994 | 0 |
| app | scanned | 0.27 | 9,659,471 | 9,896 | 986 | 17,514 | 15,115 | 0 |
| app | slottext | 0.27 | 32,570,435 | 33,405 | 1,290 | 18,351 | 29,153 | 0 |
| app | wrist | 0.19 | 133,460 | 198 | 5,197 | 40,163 | 4,549 | 0 |
| core | activitybox | 0.19 | 20,256,602 | 29,571 | 76 | 429 | 253 | 0 |
| core | backup | 3.05 | 2,595,730 | 236 | 1,728 | 18,188 | 12,464 | 0 |
| core | backuphead | 0.22 | 22,822,348 | 28,280 | 83 | 784 | 1,851 | 0 |
| core | barcode | 0.88 | 19,506,721 | 6,151 | 1,074 | 16,857 | 37,344 | 0 |
| core | codefile | 0.86 | 17,656,089 | 5,691 | 2,622 | 38,859 | 57,446 | 0 |
| core | codeplan | 0.29 | 3,083,208 | 2,973 | 1,945 | 20,656 | 10,603 | 0 |
| core | csv | 0.86 | 5,023,007 | 1,616 | 3,740 | 40,424 | 30,506 | 0 |
| core | dealing | 2.89 | 18,059,076 | 1,733 | 1,226 | 16,242 | 28,123 | 0 |
| core | entries | 0.29 | 686,567 | 661 | 3,039 | 30,161 | 8,277 | 0 |
| core | folders | 0.29 | 430,230 | 414 | 935 | 16,818 | 6,309 | 0 |
| core | getstore | 0.29 | 53,258 | 51 | 4,941 | 37,045 | 2,486 | 0 |
| core | handshake | 3.05 | 4,031,165 | 366 | 2,054 | 19,047 | 11,990 | 0 |
| core | health | 0.29 | 296,970 | 286 | 1,749 | 20,028 | 3,335 | 0 |
| core | hidden | 0.19 | 17,645,959 | 25,760 | 174 | 1,139 | 1,767 | 0 |
| core | listing | 0.29 | 474,103 | 457 | 5,407 | 51,887 | 8,796 | 0 |
| core | log | 0.86 | 41,498,335 | 13,369 | 1,986 | 23,670 | 47,819 | 0 |
| core | merging | 1.39 | 18,295 | 3 | 11,262 | 66,250 | 1,014 | 0 |
| core | mirroring | 2.81 | 3,015 | 0 | 9,387 | 57,788 | 200 | 0 |
| core | note | 0.78 | 2,803,741 | 1,002 | 1,169 | 13,647 | 11,392 | 0 |
| core | otp | 0.88 | 17,977,377 | 5,665 | 1,507 | 23,408 | 47,672 | 0 |
| core | package | 0.80 | 2,790,672 | 965 | 1,789 | 15,881 | 12,018 | 0 |
| core | pairtext | 0.83 | 49,563,995 | 16,626 | 996 | 17,747 | 25,810 | 0 |
| core | passkey | 0.27 | 1,526,652 | 1,564 | 1,677 | 18,047 | 7,780 | 0 |
| core | printed | 0.85 | 7,490,547 | 2,439 | 1,732 | 24,919 | 38,372 | 0 |
| core | quick | 0.86 | 6,935,391 | 2,227 | 2,113 | 20,969 | 22,392 | 0 |
| core | record | 3.05 | 971,470 | 88 | 5,145 | 32,097 | 8,670 | 0 |
| core | share | 0.86 | 43,781,182 | 14,122 | 1,691 | 19,861 | 42,633 | 0 |
| core | shared | 0.78 | 2,716,000 | 970 | 1,820 | 16,136 | 11,236 | 0 |
| core | sharing | 0.29 | 57,696 | 54 | 4,708 | 40,392 | 2,475 | 0 |
| core | site | 0.86 | 12,455,916 | 4,016 | 2,521 | 33,066 | 27,323 | 0 |
| core | slot | 0.65 | 12,004,054 | 5,103 | 503 | 4,637 | 2,522 | 1 |
| core | ssh | 0.83 | 22,918,705 | 7,688 | 882 | 15,985 | 26,706 | 0 |
| core | sync | 3.06 | 15,584,197 | 1,416 | 3,652 | 33,075 | 41,440 | 0 |
| core | text | 0.86 | 21,920,460 | 7,071 | 4,279 | 36,572 | 36,222 | 0 |
| core | things | 0.26 | 1,651,254 | 1,741 | 3,770 | 30,613 | 13,666 | 1 |
| core | transfer | 0.88 | 18,334,863 | 5,778 | 1,360 | 20,196 | 26,160 | 0 |
| core | unlock | 2.68 | 86,941,873 | 9,022 | 1,956 | 21,541 | 45,853 | 0 |
| core | vault | 0.86 | 47,302,654 | 15,249 | 1,304 | 19,389 | 48,133 | 0 |
| core | wifi | 0.88 | 47,911,939 | 15,099 | 474 | 8,482 | 19,786 | 0 |
| core | zone | 0.83 | 4,688,143 | 1,570 | 1,951 | 21,742 | 23,476 | 1 |
| help | mcp | 2.25 | 9,574,458 | 1,182 | 3,072 | 38,516 | 61,326 | 1 |
| help | member | 0.58 | 195,932,342 | 93,927 | 247 | 2,927 | 9,435 | 0 |
| img | board | 0.27 | 62,504,107 | 64,041 | 443 | 7,309 | 8,863 | 0 |
| img | cut | 0.47 | 1,021,567 | 610 | 1,974 | 25,154 | 7,716 | 0 |
| img | gif | 0.38 | 5,518,299 | 4,007 | 3,337 | 32,991 | 15,311 | 0 |
| img | image | 0.27 | 1,572,818 | 1,608 | 7,162 | 53,957 | 15,575 | 0 |
| img | jpeg | 0.35 | 7,867,194 | 6,160 | 4,548 | 39,964 | 12,779 | 0 |
| img | photo | 0.27 | 1,370,097 | 1,400 | 5,922 | 46,315 | 13,568 | 0 |
| img | png | 0.38 | 18,865,231 | 13,690 | 3,496 | 28,279 | 18,322 | 0 |
| img | rows | 0.38 | 20,062,403 | 14,612 | 1,491 | 19,233 | 23,873 | 0 |
| img | webp | 0.38 | 7,906,580 | 5,741 | 5,456 | 45,972 | 11,795 | 0 |
| net | bonjour | 0.71 | 12,976,955 | 5,073 | 1,378 | 17,144 | 17,917 | 0 |
| net | cert | 0.66 | 37,460,182 | 15,667 | 1,811 | 21,984 | 19,813 | 0 |
| net | dbus | 0.56 | 177,199,484 | 87,896 | 1,003 | 7,436 | 2,809 | 1 |
| net | derp | 0.71 | 8,049,686 | 3,140 | 1,716 | 18,933 | 22,054 | 0 |
| net | disco | 0.71 | 7,809,073 | 3,057 | 370 | 4,234 | 8,168 | 0 |
| net | dns | 0.73 | 30,278,857 | 11,583 | 550 | 8,109 | 13,658 | 0 |
| net | fetch | 0.68 | 4,347,418 | 1,776 | 884 | 16,701 | 42,282 | 1 |
| net | frames | 0.63 | 49,996,994 | 22,015 | 1,046 | 14,809 | 18,919 | 0 |
| net | hello | 0.61 | 57,088,249 | 25,843 | 981 | 16,793 | 30,709 | 0 |
| net | irohaddress | 0.19 | 3,009,727 | 4,478 | 3,103 | 33,974 | 14,603 | 0 |
| net | irohnode | 0.49 | 211,868 | 121 | 6,388 | 46,801 | 6,439 | 0 |
| net | irohpage | 0.27 | 59,432 | 60 | 6,724 | 56,958 | 4,429 | 1 |
| net | irohrelay | 0.22 | 3,250,339 | 4,032 | 1,117 | 14,271 | 9,337 | 3 |
| net | node | 2.77 | 2,840,984 | 285 | 2,342 | 22,694 | 10,960 | 1 |
| net | proxy | 0.58 | 14,189,686 | 6,795 | 1,560 | 22,919 | 58,243 | 0 |
| net | quic | 1.07 | 1,660,705 | 430 | 5,219 | 38,403 | 13,919 | 0 |
| net | quicframes | 0.27 | 17,305,347 | 17,749 | 435 | 9,239 | 9,990 | 0 |
| net | quicpackets | 0.27 | 9,659,733 | 9,907 | 218 | 2,413 | 1,273 | 0 |
| net | relaymap | 0.69 | 38,132,370 | 15,301 | 2,049 | 24,027 | 62,095 | 0 |
| net | relayurl | 0.27 | 5,627,034 | 5,765 | 3,021 | 33,520 | 20,149 | 0 |
| net | tcaddr | 0.68 | 164,664,422 | 67,155 | 1,037 | 11,857 | 15,492 | 1 |
| net | tcp | 0.69 | 19,574,216 | 7,854 | 995 | 13,774 | 22,418 | 0 |
| net | tls | 2.26 | 21,798,170 | 2,683 | 2,303 | 21,256 | 18,847 | 1 |
| net | wireguard | 0.70 | 2,352,828 | 938 | 707 | 8,115 | 5,623 | 0 |
| pkg | boxes | 0.52 | 25,517,912 | 13,537 | 264 | 2,665 | 6,230 | 0 |
| pkg | group | 0.52 | 60,835,781 | 32,273 | 675 | 9,051 | 27,619 | 0 |
| pkg | letters | 0.52 | 73,517,142 | 39,001 | 279 | 2,164 | 3,662 | 0 |
| pkg | mend | 0.52 | 2,086,108 | 1,107 | 311 | 3,794 | 1,264 | 0 |
| pkg | modules | 0.51 | 292,301 | 157 | 2,128 | 21,476 | 3,640 | 2 |
| pkg | pdftext | 0.52 | 18,138,056 | 9,622 | 742 | 9,354 | 14,870 | 0 |
| pkg | pixels | 0.52 | 4,269,993 | 2,264 | 1,517 | 13,836 | 7,321 | 0 |
| pkg | qrtext | 0.52 | 22,755,817 | 12,072 | 484 | 7,190 | 6,773 | 0 |
| pkg | round | 0.52 | 703,448 | 372 | 1,822 | 18,911 | 3,178 | 0 |
| twin | cert | 0.47 | 93,633,227 | 55,306 | 1,014 | 13,344 | 19,517 | 0 |
| twin | disco | 0.55 | 8,742,667 | 4,404 | 375 | 4,553 | 7,970 | 0 |
| twin | fetch | 0.55 | 38,255,370 | 19,262 | 666 | 12,551 | 42,117 | 0 |
| twin | proxy | 0.53 | 14,064,279 | 7,421 | 1,579 | 22,138 | 58,650 | 0 |
| twin | relaymap | 0.55 | 34,913,600 | 17,588 | 2,210 | 27,368 | 61,689 | 0 |
| twin | stun | 0.58 | 193,198,831 | 92,616 | 290 | 2,035 | 1,042 | 0 |
| twin | tcaddr | 0.58 | 126,450,155 | 60,589 | 950 | 12,623 | 15,441 | 0 |
| **all** | 104 | 77.07 | 2,489,487,896 | | | | | 15 |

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
