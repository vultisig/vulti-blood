# Two real apps: how fast they are in step

Linux, two whole apps on one machine of 4 cores, each in a network of its own, 100 ms there and back between them (50 each way), by the relay and direct alike; test vaults.
`checks/net/two/sync.py` does it and its head says how; the apps wait as the window waits (`blood/ui_app/paced.blood`). Milliseconds, median / worst, then how many.
Not in it: a real screen's beat, a phone, a real network, loss. "Before" is main on the morning of 2026-12-31. "Now" is landing-27 with code-beside-file, login-first and new-device-packed on it, one build for all rows but those with a number in brackets that says another; login-first is held and may not land.

## A login: from the press on one device to the login in the other's list

| | before, relay, tailcat | now | before, iroh | now | now, direct, tailcat |
|---|---|---|---|---|---|
| saved, 100 logins | 517 / 590 | 104 / 109 (10) | 321 / 468 | 101 / 110 (10) | - |
| saved, 1,000 | 874 / 1,028 | 165 / 180 (10) | 485 / 567 | 165 / 174 (10) | 185 / 195 (10) |
| changed, 1,000 | 723 | 158 / 181 (10) | 393 | 160 / 180 (10) | 167 / 184 (10) |
| deleted, 1,000 | 387 | 158 / 175 (10) | 377 | 156 / 180 (10) | 169 / 184 (10) |
| saved, 10,000 | - | 920 / 1,020 (6) | - | 883 / 923 (6) | - |
| both save at once, 1,000 | - | 178 / 186 (20) | - | 177 / 210 (20) | - |
| 20 saved in a row, the first press to the last there | - | 1,570 / 1,601 (2) | - | 1,707 / 1,736 (2) | - |

Without login-first a save at 1,000 logins is 515 by tailcat's relay and 295 by iroh; a change and a deletion hardly move.

Of the 165: 50 is the way over. Each device takes some 54: 13 to read the vault again, 37 to write its files, the rest the window. It grows with the vault: some 375 on each device at
10,000, 135 to read and 230 to write. Of the reading a seventh is the hash by which each record is looked up though the log has it as the record's name; left as it is, for it is 1 ms at 1,000.

### Since then, 2027-01-01

"Shown first" shows a change, here and there, before the disk has it. "Told first" (`vulti-wip/told-first` 3ac7d01a7, which has the sketch of a log in it too, not landed) tells the other open
device as soon as the change is in the log, before it is read here. By the relay, ten of each, one after another in one run for each build.

| | shown first, tailcat | told first | shown first, iroh | told first |
|---|---|---|---|---|
| saved, 1,000 logins | 100 / 106 | 79 / 88 | 104 / 113 | 76 / 79 |
| changed, 1,000 | 92 / 96 | 74 / 80 | 95 / 98 | 71 / 74 |
| saved, 10,000 | 416 / 481 | 288 / 371 | 516 / 647 (6) | 240 / 253 |
| changed, 10,000 | 395 / 459 | 227 / 305 | 462 / 576 (6) | 229 / 260 |
| changed, 10,000, in the own list | 159 / 204 | 162 / 217 | 207 / 248 (6) | 165 / 219 |

(6) A noisy run: one of eight earlier had 442 and 414. 50 of each is the way over. Of the rest at 10,000, on the second device, some 160 is one reading of the vault, 120 of that in the core.

What two logs of 10,000 that are alike cost when a session begins with one side locked: 34 to 35 KB each way, before 906.

Everything cut off for a while, a save 3 s before it is back, told first, 1,000 logins, tailcat, 12 pairs at once: from its being back to there. All 216 came.

| away for | direct (18 each) | by the relay (36 each) | by a relay of 50 KB/s (18 each) |
|---|---|---|---|
| 30 s | 2,992 / 3,710 | 2,869 / 3,760 | 4,283 / 7,973 |
| 36 s | 2,260 / 3,257 | 1,852 / 3,943 | 1,925 / 4,081 |
| 45 s | 2,891 / 3,581 | 2,926 / 30,034 | 2,586 / 35,368 |

The 30,034 and the 35,368 are one each; the next are 4,004 and 4,710. 121 more by the relay after 45 s: median 3,101, 118 at most 4,302, and 28,316, 29,651 and 32,788. In those three the device that did not dial kept its
connection of before to the relay: what came by it arrived, what it answered waited for TCP's next try, which after 45 s is up to 33 s off. By iroh, saves and asks: at most 1,581 (12).

With `vulti-wip/relay-back-26` 440d7d43f (a listener asks its relay as well, and dials at once when it is back), beside landing-26-67 8bb4eb7a0, on which it stands:

| away for | relay, without | with | direct, without | with |
|---|---|---|---|---|
| 30 s | 3,063 / 3,919 (36) | 871 / 1,331 (36) | 3,053 / 3,982 (24) | 708 / 1,186 (24) |
| 36 s | 2,140 / 3,558 (36) | 1,674 / 2,265 (36) | 2,788 / 3,820 (24) | 1,750 / 2,218 (24) |
| 45 s | above | 1,720 / 2,447 (108) | 3,247 / 4,005 (24) | 1,715 / 2,259 (24) |

`WHAT=save CUT=30,36,45 [NARROW=50] ... cut N`.

## Opened: from the list being there to in step with the other device, 1,000 logins

| changes behind | before, relay, tailcat | now | before, iroh | now | now, direct, tailcat |
|---|---|---|---|---|---|
| 1 | 1,360 | 315 / 328 (5) | 812 | 315 / 317 (5) | 257 / 309 (5) |
| 100 | - | 495 / 511 (5) | - | 769 / 777 (5) | - |
| 1,000 | 3,538 / 8,003 | 1,013 / 1,605 (5) | 2,266 / 11,978 | 1,259 / 1,289 (5) | 877 / 944 (5) |

Open pressed 8 s after the name was typed: 0 (6, iroh), for the change came while it was locked. The two worst before, 8,003 and 11,978, were never explained; they did not come again in 10 runs.

### On a narrow line, 2027-01-02

Tailcat by the relay, 200 ms there and back, 1,000 logins, the two builds one after the other on an idle machine. "Now" is slow-and-sharing 74127b3ff, "before" is 4c8d38dcc. Seconds, median / worst, then how many.

| line | changes behind | before | now |
|---|---|---|---|
| 64 kbit/s | 20 | 24.9 / 31.1 (20) | 13.3 / 13.7 (20) |
| 64 kbit/s | 500 | 243 / 249 (5), and 5 over 300 | 119 / 122 (10) |
| 256 kbit/s | 500 | 40.6 / 71.8 (20) | 30.3 / 37.7 (20) |
| 1 Mbit/s | 500 | 9.8 / 17.0 (20) | 8.7 / 14.4 (20) |

`NARROW=8|32|128 CROSSING=200 BEHIND=20|500 LONG=120 to 300 ... open N`. Changes made while both are open: `... edit N`, with `OTHER=` for another app on the side that makes them.

## A new device: from its code being read to all logins there

| logins | before, relay, tailcat | now | before, iroh | now |
|---|---|---|---|---|
| 10,000 | 10,727 / 18,420 (3) (2) | 7,360 / 7,398 (3) | 10,535 / 10,573 (3) (2) | 5,074 / 5,131 (3) |

(2) Main of that evening; the morning's took 35 s in the one run there is. "Now" here is new-device-packed on it, without the other two. Some 2,200 of what is left is both devices opening 10,000 records at one time on the same 4 cores.

## A file: from Save on one device to the whole of it on the other

| | before, relay, tailcat | now | before, iroh | now | now, direct, tailcat |
|---|---|---|---|---|---|
| 1 MB | 2,596 / 4,639 | 672 / 984 (10) | 3,997 / 5,814 | 410 / 926 (10) | 661 / 698 (10) |
| 10 MB | 8,837 (4) | 1,754 / 4,306 (20) (3) | - | 626 / 1,682 (10) | 1,130 / 1,230 (10) |
| 16 MB | - | - | - | 740 / 1,723 (8) | 1,387 / 1,664 (10) |

(3) With head-start 036349c84 under the same branches: 1 MB 701 / 790 (10), 10 MB 1,524 / 1,748 (30); a code beside 16 MB is then 372 / 1,649 (30),
so that head waits until both are good. With it a new device has 10,000 logins after 5,736 / 6,635 (3) by tailcat's relay.
The bare link carries 23 MB/s here by one plain TCP connection. 10 MB by iroh is 16 MB/s, direct by tailcat 9. The goal of 90 % is not reached.

## A code asked for by a locked device

| | before, relay, tailcat | now | now, iroh | now, direct, tailcat |
|---|---|---|---|---|
| asked to shown, nothing else on the line | - | 67 / 84 (9) (4) | - | - |
| Share to there, nothing else on the line | - | 53 / 55 (9) (4) | - | - |
| Share to there, a file of 16 MB on its way | 1,014 / 6,243 (9) | 107 / 1,045 (20) (5) | 55 / 176 (9) (4) | 127 / 136 (9) (4) |

(4) An earlier build of the same day. (5) code-beside-file f7f0879e7 alone on landing-27; without it, the same tree, 471 / 2,912 (20). The 16 MB files above are of this build too.

Files that come faster than they go stood in front of every code before: 11 of 40 came within 9 s. With code-beside-file all came, 117 of 117 by the relay. The 1,045 is the second round on a line that had just begun.
An app takes about 40 asks in seven minutes and then says "Too many tries. Wait a minute.": a run has to stay under that.

### A device that was at rest, and one that slept

From Get on a locked device to the card on the other, 100 logins, by the relay. At rest for 5 minutes: tailcat 719 / 871 (20), iroh 470 / 587 (20), with main 4448's ask-goes.

The other device sleeps: its app is stopped from 3 s before the ask and its connections are cut, and its phone's word that it runs again is given as it goes on. From that moment to the card.
"Before" is `vulti-wip/ways-app` 213d3c0e2 with main, "now" `vulti-wip/woken` 4ca88b5be on it, which is not landed; both built with one way at a time, as for people.

| asleep for, after the ask | before, tailcat | now | before, iroh | now |
|---|---|---|---|---|
| 5 s | 1,664 / 1,680 (6) | 841 / 856 (6) | 380 / 406 (6) | 345 / 366 (6) |
| 30 s | 223 / 264 (6) | 217 / 220 (6) | 664 / 782 (6) | 627 / 648 (6) |
| 90 s | 2,660 / 2,752 (5) | 774 / 791 (5) | 2,707 / 2,757 (5) | 634 / 653 (5) |

`AWAY=90 DEAD=1 REST=10 ... ask N`. A real phone's sleep is not measured.

## Three devices

[three-devices.md](three-devices.md).

## The released 26.9 on both sides, tailcat by the relay, the same 100 ms

| | 26.9 | now |
|---|---|---|
| saved, 1,000 logins | 319 / 350 (10) | 165 / 180 (10) |
| changed | 326 / 375 (10) | 158 / 181 (10) |
| deleted | 325 / 367 (10) | 158 / 175 (10) |
| opened, one change behind | 5,024 / 5,039 (10) | 315 / 328 (5) |
| the app up 8 s before it is opened | 1 / 3 (10) | 0 (6, iroh) |
| a file of 1 MB | 3,216 / 3,723 (10) | 672 / 984 (10) |
| a file of 10 MB | 16,512 / 20,232 (10) | 1,754 / 4,306 (20) |
| a new device, 10,000 logins | 58,489 / 61,817 (3) | 7,360 / 7,398 (3) |

Not quite alike: 26.9 is its engine alone, on a JVM, without a window, and its store is in memory, so no files are written, which favours it; some 155 of its 319 are its own saving. 69 of its logins
are entries of other kinds with 11 small files. Its clock starts as the engine is told and ends when the other's open vault has it; for an opening, when the vault is open. Same machine.

## Not measured

Phones; loss; more than one relay; a crossing other than 100 ms.
