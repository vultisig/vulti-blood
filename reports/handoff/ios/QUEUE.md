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
