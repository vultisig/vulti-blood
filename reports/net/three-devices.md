# Three devices, and two that write at once

31 December. Three whole apps with one open, linked vault of 1,000 logins, each in a network of its own, over a line of 100 ms there and back. The app is main's at 64e754b5b, driven by a script that waits as the window waits. Not a real device, not a real network, not the released app.

`checks/net/two/three.py` runs it and holds the three vaults beside each other at the end: every field of every entry, and what waits for the person.

## Faults

None of the app's in the last runs.

One was the script's. In 1 of 4 runs of "away" a changed password was on none of the three. A form stays open until its save is on the disk, and where another device's change is being saved it waits its turn; the script went on after 0.1 s and opened the next login over it. The app of the test now refuses that and says so: at the old pace it found an open form three times in 4 runs, all in the one run that also had changes missing. With a script that waits for each save: 12 runs, 1,200 changes, none missing.

## Times

ms. "Shown" is on the screen of the other device, counted from the press of Save.

| What | Way | How many | Median | Worst |
|---|---|---|---|---|
| A save, shown on each of the two others | relay | 42 of 42 | 621 | 1,091 |
| A save, shown on each of the two others | direct | 42 of 42 | 563 | 593 |
| Two new logins at the same moment, each shown on the other two | relay | 60 of 60 | 733 | 854 |
| Back after 100 changes on the two others: from open to all of it there | relay | 12 of 12 | 1,698 | 3,125 |

The 100 changes: 40 new, 40 changed, 20 deleted, half of each on either device.

## Two write at once

20 rounds each, by the relay. All three devices were the same after each series.

| What | Result |
|---|---|
| Two different logins | both there, once each, 20 of 20 |
| One login: its password here, its notes there | both kept, 20 of 20 |
| One login: its password on both | one is the password, the other is in its history, 20 of 20 |
| Deleted here, its password changed there | the change stands 12 times, the deletion 8 |

In the last, either may win when both are pressed at the same moment; the three devices agree on which.

## One leaves

Two devices save at the same moment and one of them is killed 0 to 900 ms after its press; it is started again and let in. 12 of 12: its save was there, 11 that it had shown and 1 that it had not yet. The save of the one that stayed was there 12 of 12, and all three were the same.

## Seen on the way

When a device shows a code to let another back in, a third that rests on its open list locks itself and opens its camera. That is the rule of "Opening the camera on the other devices"; with three devices it means that letting one in locks another. A device on any other page stays open. It is the released rule and it stays: decided by the coordinating session on 31 December.

## Not run

Three with files; three at 10,000 logins; "both", "away" and "leave" by direct ways; a line that loses packets; real devices.

## Tools

On this machine only: iproute2 from Ubuntu's archive, `wire4.c` built with the system's cc, and tailcat v0.8.0's relay built from the source that the repository pins.
