# Where the app is slow

Asked for by the owner on 2026-12-31. First table, Linux, main at build 4434 (the extension: 4430). Test vaults with made-up logins. Milliseconds, median and worst;
5 to 8 runs at 1,000 logins, 3 to 5 at 10,000, 10 for the extension.

- **here**: 4 fast cores, a fast disk.
- **slow**: one core at a quarter of its speed, and every forced write to the disk 5 ms slower. That is harder than a phone where the work goes over several cores
  (unlock, the picture): a phone has more than one. It shows where the work is, not what a phone will take.
- **1st**: what a press has to show at once, 100 ms at most; 16 ms for a picture while something moves.
- **released**: the released app where it was timed (`reports/handoff/mac/baseline-times.md`), on an Apple M5 Max, a faster machine than "here", so it says which
  waits are the design's and which are ours alone, and is no race. Empty: not timed there.

## What a person waits for, the longest first

| | here | slow | released | should be | what takes the time |
|---|---|---|---|---|---|
| Unlock with another device, 10,000 logins: code answered to list | 1,197 / 1,223 | 24,219 / 24,315 | 5,265 | 1,000 | **processor**: each login is opened by a key exchange of its own (P-384 and ML-KEM), some 0.34 ms each. The core alone: 3,400 on one thread, 1,000 on four |
| the same, 1,000 logins | 166 / 172 | 2,967 / 3,041 | 707 | 500 | the same |
| The picture key read from its picture (2048 x 1536) | 874 / 924 | 8,335 / 8,437 | about the same, core against core | 500 | **processor**: finding the key; about a third of it is memory being asked for and given back |
| Both apps started together to linked, by relay | 2,700 to 6,000, **1 in 10 over 60,000** | not measured |  | link + 500 | **a wait**: the next try came with the minute. Mended, 92 of 92 under 7 s, in build 4435. The rest: see below |
| A code from the other device, asked for in the browser, to filled in | 539 / 863 | 640 / 1,013 |  | 150 | **a timer**: the browser's worker asked the app once a second. Mended on `vulti-wip/told-at-once`, from Share to the code 15 to 18 where it was 504, in one program without a network (the extensions session's figures); waits to land |
| A code asked for by the other device, by relay, to shown (crossing 100) | 160, **every 2nd or 3rd 680 to 1,020** | not measured |  | 250 | **a fault**: a good session was let go after each answer. Mended, 122 to 174; waits to land |
| Saved here to seen on the other device, by relay (crossing 100) | 428 / 571 | 929 / 1,059 (disk alone) | 310 on one machine | 250 | **the link**: asked for and sent twice, and **the disk**: some 100 forced writes in a row. The first is mended, 216 to 230; waits to land |
| Unlock pressed to the code shown, 10,000 logins | 162 / 167 | 808 / 867 | 249 | 100 | **processor**, on the window's own thread: nothing moves meanwhile |
| the same, 1,000 logins | 19 / 22 | 101 / 105 | 43 | 100 | |
| The extension's popup opened, usable | 43 / 48 | 96 / 113 |  | 100 | the browser itself; the app's part is 3 |
| Get in the popup to filled in | 25 / 28 | 48 / 70 |  | 100 | the browser starting its helper |
| Start to the home page, without a window | 11 | not measured | 197, with its window | 100 | |
| Search, each key, 1,000 and 10,000 | 1 / 2 | 1 / 16 | 57 to 140 | 16 | |
| A letter of the list, All, a login, Add, Settings, copy: first picture | 1 to 3 / 6 | 1 to 18 / 19 | a letter 72, 727; All 3,267 | 16 | at 10,000 a login takes 17 on the slow one |

**Unlock and the cores of a device.** The logins are opened on all threads since 27 December, so the slow column, ONE core at a quarter, overstates a phone with
several. The whole unlock here, against one thread: two threads 0.67, three 0.45, four 0.44 of the time at 10,000 logins (four runs each, 4 cores, with the other device
on the same machine); 0.71, 0.62 and 0.63 at 1,000. More than four cores: not measured. On the M5 Max the core takes 160 ms for 10,000 where the Rust took 3,850
(`reports/archive/mac/speed-mac-4/med-main.txt`). A phone is asked for in the Mac's queue, 177.

**The picture key.** Bit for bit the Rust's arithmetic, and as fast as the Rust (0.95 to 1.12 of it), so what is slow is the method, not the port. Taking the
memory for the transform once instead of twice was tried: 895 against 907, median of twelve each in turns, and nothing on the slow core, so it was dropped. Half the
time or less needs another arithmetic, which would have to be proved anew.

**Both started to linked** (the shell session's parts, both programs warm, ways cut to the relay): 3,650 to 3,750, worst 4,000, of which 650 are the test's own;
reading the picture of the other device some 1,140; open to linked 1,830 to 2,440, and in that a fixed wait of 1,000 before the first dial. Cold: 1,590 to 1,740
from open to linked, seven to eight round trips.

## In the real window (the walks session, `reports/walks/window-speed.md`)

X11, no graphics card, so a real computer is faster. From the press to the pixels, four fast cores; median / worst.

| | 1,000 logins | 10,000 logins | should be | what takes the time |
|---|---|---|---|---|
| A login, a note, a file's page, Settings opened | 20 to 30 / 36 | 26 to 30 / 41 | 100 | drawing |
| A file with its preview | 108 / 200 | 466 / 525 | 100 | **the save for "Recent"** running at the same time, probably; not proved |
| Scrolling, picture to picture | 9.9 / 20.1, 9 of 439 over 16.7 | 10.2 / 23.1, 17 of 432 | 16.7 | drawing |
| Import of 1,000, until it says so | 611 / 970 | 1,275 / 1,743 | 1,000 | processor |

## What goes on behind, which nobody sees but the battery, the disk and the next press

| | here | slow | what it is |
|---|---|---|---|
| A login only OPENED, 1,000 / 10,000 logins | 94 / 723 | 902 / 6,664 | a whole save, for "Recent": the vault's file and its log are made and written anew |
| A login saved, 1,000 / 10,000 | 106 / 835 | 1,013 / 7,666 | the same. At 10,000 logins: 40 MB and 30 MB written each time |
| Lock, until all is put away, 1,000 / 10,000 | 8 / 30 | 360 / 2,532 | what of the above is still under way |
| The longest piece on the window's own thread, at a save or a login opened | 5 (1,000), 12 (10,000) | 52, 148 | **disk on the window's thread**: 49 with the slow disk alone. Over 16 a picture is missed |

## What is worth mending next, by what a person feels

1. The save for "Recent" at each login opened (behind: 0.7 s and 70 to 95 MB written at 10,000 logins; likely what holds a file's preview up).
2. The fixed second before the first dial, the shell session's.
3. The save itself: some 100 forced writes one after another, and 49 ms of disk on the window's own thread.

## Not in it yet

A share; unlock by a passkey; a graphics card; any Mac, iPhone, Pixel or Windows machine. For a phone the walk that these rows come from would have to be a program
of its own that starts, makes the vault, takes each row's steps and prints the rows, as the core's own timings do (`BLOOD_THREADS` and the number of cores beside them).

## How to run it

`blood/ui_app/compare.sh VULTI_UI NEW_FOLDER 5 "1000 10000"`, then `python3 reports/handoff/mac/baseline-time/summary.py NEW_FOLDER/results.tsv`. On Linux and on a
Mac, with a release build and nothing else running. Settings, Add and the slow disk and processor were added by hand for this table and are not in the script yet.
The link: `checks/net/two/` on `vulti-wip/two-machines`.
