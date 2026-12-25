# Agent tools: what the review found, fixed

2026-12-25, Linux x86-64 cloud session. INTERIM: the fixes are written and committed one by one; each is pushed to
`vulti-wip/align-agent` (fast-forward) once its tests have been seen to fail before it and pass after it, switch on and off.
Base `6505d9a`. Findings are numbered as in `agent-review.md`. **Nothing in Swift was compiled or run.**

| Finding | Commit | State |
|---|---|---|
| 1 | `d8f5ec8` | pushed |
| 2 a, b, c | `ef21978` | fails before, passes after; being pushed |
| 3 | `c4b9ef0` | running |
| the rest | | written, running |
