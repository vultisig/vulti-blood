# Walks over the automatic switching

1 January 2027. Two and three whole apps with one vault, tailcat and iroh both on, each steered by lot while the ways between them are cut by lot. Main's build 4451 (32d0432ed). All on one machine: each app in a network of its own, both relays there too, 100 ms there and back. Test vaults alone.

`checks/walks/ways/ways.py` runs it. A device saves, edits, deletes, adds and deletes files (20 KB to 8 MB), asks for a code while locked, locks, unlocks, quits, is killed and starts again. Meanwhile up to three things at once are cut, for 0.2 to 67 s, for one device or all: tailcat's relay, iroh's relay, both, UDP, everything, one pair; or 5 % of the packets are lost, they take 150 ms more, or a device gets another address. What is cut is dropped in silence.

## Result

| | Walks | Minutes | Cuts | Logins saved, edited, deleted | Files | Faults at the end |
|---|---|---|---|---|---|---|
| Two devices | 10 | 26 | 202 | 456, 354, 130 | 187 | 0 |
| Three devices | 10 | 29 | 210 | 414, 374, 94 | 200 | 0 |
| A device removed while ways are cut | 15 | 7, without the removals | 32 before them | 101, 63, 21 | 32 | 0 |

At the end of each walk every device was the same and as it was saved: each login once, with its last password and those before in its history; each file by its bytes; what was deleted gone. That was so at most 8 s after all ways were back, the unlocks in it counted.

**A removed device** (open 3 times, locked 7, off 5; a fourth took its place): none of the 27 or 28 records made after each removal came to it, not even sealed, and no file.

**How soon a change is on the other devices**, in seconds, counted from the moment from which one relay was whole for both until it came:

| | Changes | Median | 9 of 10 | 99 of 100 | Worst |
|---|---|---|---|---|---|
| Two devices | 289 | 0.09 | 1.8 | 3.1 | under 8 (1) |
| Three devices | 745 | 0.09 | 0.7 | 8.3 | 17.3 |

(1) One more was counted as 12.4 s: that login had been deleted before it could come. The check leaves such ones out since.

## Files while a device is locked

Two devices, 100 ms there and back, both libraries on, the same build; `checks/walks/ways/locked.py`. One device saves a file. The time is from then until the sealed file lies on the other device's disk; then that one is unlocked and the file is held against what was saved, byte for byte. Eight times each, 160 in all: 160 came, 160 whole. Seconds, median and worst:

| | 20 KB | 1 MB | 8 MB | 16.8 MB, the largest allowed |
|---|---|---|---|---|
| The other one locked | 0.2, 0.2 | 0.7, 0.8 | 1.2, 1.2 | 1.4, 1.9 |
| The other one not opened since its start | 0.2, 0.2 | 0.8, 0.9 | 1.2, 1.3 | 1.7, 2.2 |
| The sender locks as soon as it is saved | 0.7, 2.3 | 1.2, 1.2 | 1.7, 2.1 | 2.0, 2.2 |
| Both locked | 0.8, 0.9 | 1.4, 1.4 | 1.8, 1.9 | 2.1, 2.4 |
| The other one locked, and iroh's relay and UDP cut 0.3 to 0.8 s after the save | 0.6, 0.7 | 2.6, 2.8 | 3.4, 6.4 | 4.2, 4.5 |

After the unlock the file opened within 1.9 s at most. With both copies spoiled on the disk (`PLANT=1`) each row fails, 2 of 2.

## Found

**After an unlock by a code the two devices do not switch.** Their session stays on the library that it began with, and no link over several ways is begun beside it while it stands. It finds another way inside that library, in 0.1 s. If the library has none left, a change waits until the session is given up.

Three devices, two unlocked by the first one's code. UDP and iroh's relay cut for all, tailcat's relay whole, a login saved 2 s later: 29.7 s to each of the two that were unlocked by a code, 0.1 s between those two, whose link has several ways. One run. UDP alone, both relays alone, UDP with tailcat's relay, UDP with both relays gone for half a second: 0.1 to 0.2 s, seven runs in all.

The two late spells with three devices are this: 17.3 and 8.2 s. Nothing was lost.

## Whether the walks find a fault

- A copy of the app in which a new way is believed to have everything: 8 faults in 3 walks, changes 9 to 24 s late. At the end even that copy's devices were the same, for the app mends what was lost; so the end alone shows nothing of it.
- A copy that never forgets a removed device, in three places of the code: still nothing came to that device. Something else holds it back, and I did not look for what. Records put on its disk by hand are found.

## Not covered

The local network, phones, real relays and real distances, a member of another person, a released app on the other side, a vault of more than some hundred logins, files over 8 MB in these twenty walks.

## Tools

On this machine only: iroh-relay 1.7.0 from static.crates.io (SHA-256 36c6094088fb626a7019c419a4fff6ee53d99aeab06146d3df173ec2c5e962aa), built with its own lock file; tailcat's relay as the repository pins it; `wire6.c`.
