# A device that answers fast is heard before the roster

2026-12-27. For the app at `3f6bfc16`; the patch is `roster-before-relay.patch` beside this and is applied nowhere. A fault that fails a step: nothing is saved, and the person tries again.

**What happens.** Hosting Add device, or a setup of three, the Kotlin host lets the two guests' messages through to each other before both have been sent the roster. If the first answers quickly, its message reaches the second one first, which ends with "relay before roster". The phone's host has it in both (`Engine.kt` 2203-2209, 2638-2641), the desktop's in setup (`SetupHost.kt` 122-131). The Mac's and iPhone's do not (READ: they send both rosters, then begin to forward, and what came early waits in a mailbox).

**The mend.** What is for a guest that has no roster yet waits, and goes out right after its roster, in its order. Nothing on the wire changes.

The engine suite's `root` part, 106 checks a run, Linux x86-64, runs that failed:

| | Rust core, before | after | Blood core, before | after |
|---|---:|---:|---:|---:|
| ten runs at once | 2 of 22 | 0 of 22 | 3 of 23 | 0 of 23 |
| 300 ms between the two rosters, in Add device | 3 of 3 | 0 of 3 | 3 of 3 | 0 of 3 |

In an earlier batch without the mend, ten at once: Rust 0 of 16, Blood 2 of 16. That it comes a little more often with Blood would fit its faster cryptography; the counts are too small to say so.

**Not run:** the rest of the engine suite with the mend; setup of three devices with the pause; the desktop's two files, which are not even compiled here.

    git apply reports/android/roster-before-relay.patch          # in a checkout of the app at 3f6bfc16
    android/engine-test/run.sh root
