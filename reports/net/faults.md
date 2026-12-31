# When the way between two devices goes wrong

The "before" of decision 96 (several ways at once): what the app does today, so that the new link can be held against it. 2026-12-31, build 4437 (2bd091883), Linux,
two real apps on one machine with a test vault, no address outside the machine. Every way is 50 ms to the relay and 50 ms on, so 100 across. The way goes wrong half
a second before the press and is good again after 3, 20 or 30 s. Milliseconds, two rounds each. **Nothing was lost: 96 of 96 arrived.**

- *cut*: every connection to the relay ends at once and none is let in, as when a network is left.
- *silent*: nothing passes and nobody is told, as in a lift or a tunnel; what was sent goes on when it is back.
- *lost*: that piece and what follows it come 200 to 400 ms later, as TCP has it.
- \*: over before the way was good again; the number is from the press.

### A login saved, to seen on the other device

| | counted from | tailcat's relay | iroh's relay | both allowed |
|---|---|---|---|---|
| nothing wrong | the press | 589 / 587 | 668 / 637 | 681 / 635 |
| cut for 3 s | the way back | 2,346 / 1,663 | 2,071 / 3,737 | 2,343 / 1,116 |
| cut for 30 s | the way back | 8,209 / 9,318 | 38,233 / 6,639 | 4,633 / 36,172 |
| silent for 3 s | the way back | 1,353 / 1,339 | 533 / 940 | 541 / 519 |
| silent for 30 s | the way back | 1,766 / 1,801 | 1,457 / 1,419 | 1,420 / 1,452 |
| 400 ms slower each way | the press | 19,074 / 17,249 | 4,643 / 6,378 | 4,656 / 4,683 |
| every fifth piece lost | the press | 6,884 / 6,729 | 805 / 1,666 | 922 / 1,436 |
| 64 kbit a second | the press | 13,014 / 13,009 | 6,968 / 6,944 | 7,182 / 6,955 |

### A code asked for, to shown on the other device

| | counted from | tailcat's relay | iroh's relay | both allowed |
|---|---|---|---|---|
| nothing wrong | the press | 160 / 150 | 157 / 160 | 156 / 151 |
| cut for 3 s | the way back | 704 / 648 | 2,042 / 1,753 | 1,845 / 1,489 |
| cut for 30 s | the way back | 4,467 / 2,691 | 2,088 / 2,299 | 59 \* / 2,831 |
| silent for 3 s | the way back | 87 / 132 | 100 / 95 | 59 \* / 58 \* |
| silent for 30 s | the way back | 112 / 139 | 283 / 318 | 48 \* / 50 \* |
| 400 ms slower each way | the press | 937 / 924 | 964 / 972 | 49 / 55 |
| every fifth piece lost | the press | 156 / 155 | 421 / 494 | 53 / 61 |
| 64 kbit a second | the press | 314 / 311 | 260 / 266 | 49 / 54 |

## What stands out

- **After a cut of 30 s a save may take 36 to 38 s more, once the way is back**: one of two rounds by iroh's relay (the other 7) and one of two with both allowed (the
  other 5), so having two ways did not help there. By tailcat's relay 8 and 9. Likely the wait before the next try, which grows while tries fail, with nothing that
  tells the app the network is back; not looked at in the log. A code asked for came 2 to 5 s after the way was back.
- **A slow or narrow way is two to four times worse by tailcat's relay than by iroh's**: a save took 17 and 19 s where iroh took 5, 13 where iroh took 7, 7 where it took
  1 to 2 with loss. Why is not looked at. It is a relay's way alone; a direct way was not made worse here.
- Both allowed: asked with the relay gone it still answered in 50 ms. On one machine tailcat finds the direct way, which nothing here spoils; that says that the app
  moves over to it, and nothing about two networks.
- "Nothing wrong" takes some 600 for a save here where a quiet machine takes 430: three pairs ran beside each other.

## Again

`checks/net/two/faults.py` and `both.sh` on `vulti-wip/two-machines`:

    WAY=/tmp/way.json DELAY=50 VULTI_NET=tr checks/net/iroh/app/pair.sh IROH_RELAY checks/net/two/both.sh TAILCAT_PEER VULTI_UI NEW_FOLDER tr faults all

Not run: a direct way that goes wrong, a file share meanwhile, the released app on the other side, two machines, a Mac or a phone.
