# Where the app is slow

Asked for by the owner on 2026-12-31. First table, Linux, main at build 4434 (the extension: 4430). Test vaults with made-up logins. Milliseconds, median and worst;
5 to 8 runs at 1,000 logins, 3 to 5 at 10,000, 10 for the extension.

- **here**: 4 fast cores, a fast disk.
- **slow**: one core at a quarter of its speed, and every forced write to the disk 5 ms slower. That is harder than a phone where the work goes over several cores
  (unlock, the picture): a phone has more than one. It shows where the work is, not what a phone will take.
- **1st**: what a press has to show at once, 100 ms at most; 16 ms for a picture while something moves.

## What a person waits for, the longest first

| | here | slow | should be | what takes the time |
|---|---|---|---|---|
| Unlock with another device, 10,000 logins: code answered to list | 1,197 / 1,223 | 24,219 / 24,315 | 1,000 | **processor**: each login is opened by a key exchange of its own (P-384 and ML-KEM), some 0.5 ms each |
| the same, 1,000 logins | 166 / 172 | 2,967 / 3,041 | 500 | the same |
| The picture key read from its picture (2048 x 1536) | 874 / 924 | 8,335 / 8,437 | 500 | **processor**: finding the key; about a third of it is memory being asked for and given back |
| Both apps started together to linked, by relay | 2,700 to 6,000, **1 in 10 over 60,000** | not measured | link + 500 | **a wait**: the next try came with the minute. Mended, 92 of 92 under 7 s, in build 4435 |
| A code from the other device, asked for in the browser, to filled in | 539 / 863 | 640 / 1,013 | 150 | **a timer**: the browser's worker asks the app once a second; the rest takes 50 |
| A code asked for by the other device, by relay, to shown (crossing 100) | 160, **every 2nd or 3rd 680 to 1,020** | not measured | 250 | **a fault**: a good session was let go after each answer. Mended, 122 to 174; waits to land |
| Saved here to seen on the other device, by relay (crossing 100) | 428 / 571 | 929 / 1,059 (disk alone) | 250 | **the link**: asked for and sent twice, and **the disk**: some 100 forced writes in a row. The first is mended, 216 to 230; waits to land |
| Unlock pressed to the code shown, 10,000 logins | 162 / 167 | 808 / 867 | 100 | **processor**, on the window's own thread: nothing moves meanwhile |
| the same, 1,000 logins | 19 / 22 | 101 / 105 | 100 | |
| The extension's popup opened, usable | 43 / 48 | 96 / 113 | 100 | the browser itself; the app's part is 3 |
| Get in the popup to filled in | 25 / 28 | 48 / 70 | 100 | the browser starting its helper |
| Start to the home page, without a window | 11 | not measured | 100 | |
| Search, each key, 1,000 and 10,000 | 1 / 2 | 1 / 16 | 16 | |
| A letter of the list, All, a login, Add, Settings, copy: first picture | 1 to 3 / 6 | 1 to 18 / 19 | 16 | at 10,000 a login takes 17 on the slow one |

## What goes on behind, which nobody sees but the battery, the disk and the next press

| | here | slow | what it is |
|---|---|---|---|
| A login only OPENED, 1,000 / 10,000 logins | 94 / 723 | 902 / 6,664 | a whole save, for "Recent": the vault's file and its log are made and written anew |
| A login saved, 1,000 / 10,000 | 106 / 835 | 1,013 / 7,666 | the same. At 10,000 logins: 40 MB and 30 MB written each time |
| Lock, until all is put away, 1,000 / 10,000 | 8 / 30 | 360 / 2,532 | what of the above is still under way |
| The longest piece on the window's own thread, at a save or a login opened | 5 (1,000), 12 (10,000) | 52, 148 | **disk on the window's thread**: 49 with the slow disk alone. Over 16 a picture is missed |

## Not in it yet

Scrolling, a note, a file, Settings in the real window, the import of 1,000 (the walks session, about 16:00 UTC); both started to linked by its parts, and a share;
unlock by a passkey; a real window and graphics card; any Mac, iPhone, Pixel or Windows machine.

## How to run it

`blood/ui_app/compare.sh VULTI_UI NEW_FOLDER 5 "1000 10000"`, then `python3 reports/handoff/mac/baseline-time/summary.py NEW_FOLDER/results.tsv`. On Linux and on a
Mac, with a release build and nothing else running. Settings, Add and the slow disk and processor were added by hand for this table and are not in the script yet.
The link: `checks/net/two/` on `vulti-wip/two-machines`.
