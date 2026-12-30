# The iPhone app's threads while there is nothing to do

2026-12-30, branch `vulti-wip/ios-idle` on main. Found by the Android session on its app; the iPhone's entry had it too.

**The fault:** a job thread had its disk served by a task beside it, so it waited for the next job inside a `scope`. In a library that a host calls, std wakes such a wait every 20 ms to see whether it was cancelled. **The cure**, as Android's (`d8dd38b9`): the disk has a thread of its own, and no wait of `hand` lies in a scope (`ios/ui_shell/entry.blood`). Should std be mended, this may stay: it costs nothing.

| `ios/ui_shell/check/idle.sh`, Linux, the entry's own threads in a static library under a C program, 10 s with no job | Wakings |
|---|---|
| main's entry | 496 in each of four threads, 3 in a fifth |
| here | 0 in each of four |

A job is answered before and after the rest, and at the end every thread leaves. Also run: `android/ui_shell/tests/worker.sh` for both phones (a disk that does not answer), 1 of 1 each; the whole app to a static library for `ios-sim-arm64` and `ios-arm64`, not linked.

**What this does not say.** Jobs, disk and keys are stand-ins in that check, and Linux's waits are not iOS's. The whole app cannot be counted here: its entry does not link on Linux. The network's threads and the picture queue were not counted. iOS suspends an app soon after it leaves the screen, so the cost was mostly with the app in front, and in the seconds before it is suspended.

## For the iOS queue

On a real iPhone, once one may be used; else in a simulator, where the numbers say less. Release build of main, then of this branch, test vault, network as the app has it:

1. The app in front, **locked**, nobody touching it, 60 s. Then unlocked on the list, 60 s. Then ten seconds after Home.
2. `xcrun xctrace record --template 'Time Profiler' --device <UDID> --attach <pid> --time-limit 60s --output idle.trace`; also the template `System Trace`, for the wakings of each thread.
3. In a simulator: `top -l 7 -s 10 -pid <pid> -stats pid,cpu,idlew,power,threads`; the last six lines.

Report CPU % and wakings a second, for the app and for each thread by its name. The app's own are `vulti-job` and `vulti-disk`: near 0 a second here, about 50 each on main. **Any other thread above 5 a second is a find: its name and its stack** (`sample <pid> 10` in a simulator).

`vulti-wip/release` has `hand` in both of its entry files: the same change goes into each.
