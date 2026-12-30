# Moving to Blood 0.0.27: brief for every session

The owner, 30 December: "get us up to 0.0.27 pinned everywhere, using our patched fork where needed".
The owner's standing rule: move with upstream; where upstream mends what we worked round, take upstream's and drop ours.

## Outcome

One compiler commit, one toolkit commit, one pin, used by every app, harness, check and document:

| What | Branch in vultisig/blood (NEW; no branch is ever replaced or force-pushed) | Who |
|---|---|---|
| Compiler and std: upstream v0.0.27 + what we still need | `vulti/all-0.0.27` | fork session |
| The other targets (iOS, watchOS, Android armv7 and x86-64, Windows, wasm) on it | `vulti/targets-0.0.27` | targets session |
| Toolkit: upstream v0.0.27's `pkg/ui` + ours, ONE branch for all platforms | `vulti/ui-0.0.27` | toolkit session, on the joined 0.0.25 branch |
| AES block | in `vulti/all-0.0.27` | fork session |

## Rules

1. Merge upstream's tag into ours (a merge commit); never rebase a pushed branch.
2. For each thing the fork carries, decide and write down: **dropped** (upstream has it: name its commit), **kept** (upstream lacks it), **changed** (why). The list is `reports/fork/carried-0.0.27.md`. Upstream's futex number by platform (501772e4) takes the place of ours.
3. No wipe is lost: `@scrub`, the wipe at a trap, the std wiping functions (`reserve_wiping`, `wipe_spare`, `trap_wipe_begin`, `trap_wipe_end`), the toolkit's wipes, the first clearing of the colour glyph texture. Count them before and after, kind by kind.
4. Change no cryptographic primitive, format, derivation, nonce, parameter or random generation.
5. Nothing is "moved" until it is re-proved on the new compiler, with counts:
   compiler suite; core, 24 parts, both back ends, against the Rust; memory and freed-block searches; speed table against Rust (no module slower than Rust is accepted: say which got slower than on 0.0.22/0.0.25); constant-time reading of the optimized code again (a new compiler makes new machine code); app gate (`push.sh`, `slow.sh`); each platform's own scripts; sizes before and after.
6. A regression in upstream is reported with a small reproduction (to the coordinating session; issues upstream go through the owner's Mac agent), and worked round only in our fork, with a note in the carried list.
7. Pins change in ONE commit on main per area, through the app gate's turn, after rule 5 is green for that area: `BLOOD_VERSION`, `next.sh`, `app-check.sh`, each platform's README and build script, `verification/` scripts. Until then main stays on what it has.
8. Commits as vulti-admin (author and committer); no session lines; no issue links in commit messages. Downloads: official source, pinned, SHA-256 in the report.
9. Reports: `reports/fork/move-0.0.27/<area>.md`. One line to the coordinating session at each milestone; a failure with its output.

## Order

1. fork: `vulti/all-0.0.27` builds itself (seeded by upstream's 0.0.27 release), suite run. Announce the commit and the compiler's SHA-256.
2. In parallel from the tag: toolkit merge; targets merge. Both finish on the commit of step 1.
3. Core re-proof (library session); app gate (A); platforms (Android, Linux, Windows, web demo, watch, extensions, network); Mac and iOS through their queues.
4. Pins on main.
