# The iPhone app's threads while there is nothing to do

2026-12-30, branch `vulti-wip/ios-idle` on main. Found by the Android session on its app; the iPhone's entry had it too.

**The fault:** a job thread had its disk served by a task beside it, so it waited for the next job inside a `scope`. In a library that a host calls, std wakes such a wait every 20 ms to see whether it was cancelled. **The cure**, as Android's (`d8dd38b9`): the disk has a thread of its own, and no wait of `hand` lies in a scope (`ios/ui_shell/entry.blood`). Should std be mended, this may stay: it costs nothing.

| `ios/ui_shell/check/idle.sh`, Linux, the entry's own threads in a static library under a C program, 10 s with no job | Wakings |
|---|---|
| main's entry | 496 in each of four threads, 3 in a fifth |
| here | 0 in each of four |

A job is answered before and after the rest, and at the end every thread leaves. Also run: `android/ui_shell/tests/worker.sh` for both phones (a disk that does not answer), 1 of 1 each; the whole app to a static library for `ios-sim-arm64` and `ios-arm64`, not linked.

**What this does not say.** Jobs, disk and keys are stand-ins in that check, and Linux's waits are not iOS's. The whole app cannot be counted here: its entry does not link on Linux. iOS suspends an app soon after it leaves the screen, so the cost was mostly with the app in front, and in the seconds before it is suspended.

## The network's threads and the picture queue

Read on main, and counted by `check/idle-net.sh` (Linux, `road` and `libtailcat` in a static library under a C program, ten seconds each, relay a dead port of the same computer):

| Thread | At rest | Automatic sync on | A code on the screen |
|---|---|---|---|
| `road` | **10.0** a second | **10.0** | **49.6** |
| `road-tailcat`, `road-sync` | 2.3, 2.1 | 1.4, 1.5 | 1.3, 1.4 |
| `tailcat` | 1.4 | 1.2 | 1.4 |

- **The fault of the job threads is not there.** Neither `blood/net/{road,libtailcat,nearby_apple}` nor `media_queue.blood` has a `scope` or a `fork`; every thread is a `std.sys.Thread`. `vulti-images` waits in a plain `recv` of a channel, as `vulti-job` does now, which woke 0 times; it was not counted itself.
- **`road` wakes by its own design:** it sleeps a fixed time and looks (`pause_of`, `blood/net/road/road.blood`): 100 ms at rest, 20 ms while it hosts a code and 5 s after, 10 ms while it looks for a host, 5 ms for 2 s after anything moved and while a connection is being made. It does so whenever the app is open, locked too. It has the descriptors and a pipe of its own could wake it for calls, so it could wait in one poll until something comes or its next time is due. That is the network session's file; not begun.
- The others wait for a flag or a socket with the time of what is due next; with no relay they try again, which is what was counted. With a relay that answers they were not counted.

## For the iOS queue

On a real iPhone, once one may be used; else in a simulator, where the numbers say less. Release build of main, then of this branch, test vault, network as the app has it:

1. The app in front, **locked**, nobody touching it, 60 s. Then unlocked on the list, 60 s. Then ten seconds after Home.
2. `xcrun xctrace record --template 'Time Profiler' --device <UDID> --attach <pid> --time-limit 60s --output idle.trace`; also the template `System Trace`, for the wakings of each thread.
3. In a simulator: `top -l 7 -s 10 -pid <pid> -stats pid,cpu,idlew,power,threads`; the last six lines.

Report CPU % and wakings a second, for the app and for each thread by its name. The app's own are `vulti-job` and `vulti-disk`: near 0 a second here, about 50 each on main. `road` is known: about 10 at rest, 50 with a code on the screen. **Any other thread above 5 a second is a find: its name and its stack** (`sample <pid> 10` in a simulator).

`vulti-wip/release` has `hand` in both of its entry files: the same change goes into each.
