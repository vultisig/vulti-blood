# The road asleep

The road's thread looked at everything every 20 to 100 ms, with nothing to do. It now waits in `std.sys.Poll`: for its sockets, for a call from another thread, or for the next thing that is due by the clock.

Wakings a second, counted by `checks/net/road/road.py`, part `idle` (Linux, loopback, tailcat's own relay on the machine):

| | before | now |
|---|---|---|
| At rest | 10.0 | 0.2 |
| Automatic sync, with nobody there | 10.0 | 0.2 |
| A code on the screen | 49.3 | 1.2 |
| A quiet link on the local network | 24.8 | 0.2 |
| Iroh, and no relay answers (`../iroh/road/run.sh`, the real iroh) | not counted | 1.0; 19.8 in this branch before its own mend |

The first four fail on the road before and pass now. The threads of tailcat and iroh are in the same count: 0.3 each at most, in these cases. A frame that comes to a sleeping road is there within 1 ms.

What still looks by the clock: 50 ms while a connection is being made or let go; 1 s while a code is shown; 250 ms, then 1 s, while a session goes by a relay or directly; 5 s while a sync in a hurry has devices to dial; 50 ms for the first 10 s of iroh or while a code wants its address, then 1 s until it has one; 10 s otherwise.

**A layer of `nearby.Nearby` that does not answer `rests` is looked at every 100 ms while it announces or seeks.** `Here` and Apple's `System` answer it with their sockets. A layer of a phone shell of its own has to answer it, or it keeps the phone awake.

## What ran

| Check | Result |
|---|---|
| `road.py`, all 22 parts | 172 of 172 |
| `../iroh/road/run.sh`, the real iroh beside tailcat: `second hasty ways sync_far`; `idle` | 70 of 70; 7 of 7 |
| `../direct/direct.py` | 33 of 33; the example had not compiled since iroh joined the road |
| Tests of `road`; of `nearby_apple` | 6; 12 |
| On b6a51172, which has this change committed: tests of the app without the slow ones | 814 of 814 |
| The same: our app with the engine of the released one (v26.9), ten runs: iroh alone 16, 14, 16; both ways 16, 14; tailcat alone 16; iroh switched off meanwhile 13; the local network 15, 13; with its port taken 17 | 150 of 150 |

The last two rows stood here before with other numbers. Those runs were of no worth: `blood/ui_app/workspace.sh` takes `blood/net` from the last commit, and the change was not committed yet.

Two faults of the new wait were found by `sync_far` and mended: a sync that came in by tailcat did not wake the thread, and a device that did not answer was dialled again before "no answer" was told.

**Not done**: a run on a Mac, an iPhone, Android or Windows; for `nearby_apple` only its tests, a stand-in for Apple's library, and that it compiles for arm64 macOS. Not counted: a quiet session that goes by a relay, or automatic sync by iroh with a relay in reach.
