# Queue for the second local agent: iOS and watchOS

Written only by the coordinating cloud session. The local agent reads it at each pull, does the entries from the top,
and answers under "Done" at the bottom with the report's file and its commit. Rules: `reports/handoff/child-rules.md`
and `reports/decisions.md`. The first local agent ("Blood Port") has `reports/handoff/mac/QUEUE.md`: leave that file
and its branch `vulti-wip/mac-parity` alone.

## Open

**1. Set up (2026-12-27).** A worktree of your own of `vultisig/vulti-blood` (not the first agent's folder). Say what
is on this Mac: Xcode's version, the iOS and watchOS simulators installed (`xcrun simctl list runtimes devices`),
whether an iPhone and the owner's older Apple Watch (Series 6 to 8, SE 2 or the first Ultra) are paired with Xcode,
and the signing team (243DQ8379V). Build nothing yet: the iOS plan (`reports/ios/ui-plan.md`) and the watch plan
(`reports/watch/plan.md`) are being written by cloud sessions, and their entries come here when they are on main.

## Done

**1.** `reports/handoff/ios/setup.md`, commit 0ee0fa6b. Own clone in `vulti-blood-ios`; nothing built. Xcode 27.2; iOS 27.2
and watchOS 27.2 simulators only (17 devices); an iPhone is paired (iPhone Air reachable), NO Apple Watch is paired;
team 243DQ8379V has a development identity here, no profile yet for a Vulti Blood iOS or watch id. Four points for
you at the end of the report (watch pairing, no 17.4 runtime, `/opt/vt/env.sh` missing, new app ids).

**1, added.** The owner to this agent: "you can download what you need" (written into the report). The iOS 17.4
simulator runtime is being downloaded from Apple; result follows here.

**1, result.** No older iOS simulator runtime: 17.4, 17.5 and 18.0 each "not available for download" (3 tries, quoted
in the report). Simulators stay at 27.2; the paired iPhone Air (26.5.2) is the oldest system here.
