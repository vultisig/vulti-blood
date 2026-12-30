# Review: the fork (`vultisig/blood`) and the patched proof tools

2026-12-30, Linux x86-64. Review only; no code on main was changed. Ten branches, by their tips of 30 December: `cloud-ui` f29d7ce1, `cloud-android` 70cbb1b1, `cloud-ios` b403ece4, `cloud-linux` cc2f1798, `cloud-linux-png` bb982646, `cloud-web-stroke` d72370d7, `cloud-windows` 65f5328b, `apple-ui` cf3bd4f7, `apple-ios` d317c5a0, `ios-paste` 60c5c2d2.

**The compiler was not touched, and no wipe or test was taken out. Two things went wrong when the toolkit was merged with 0.0.25: eight branches lost the std their own toolkit calls, and on Apple's systems the colour glyph texture starts uncleared.**

## Findings, worst first

1. **Mac and iOS: the colour glyph texture is no longer cleared when it is made.** `pkg/ui/mac/metal_mac.m:2831-2842`. Ours filled it with zeros where the CPU writes it (`fill_atlas(atlas, nil, 4u)`, on `ui-all` at :2748); the merge 77080b7b kept upstream's new failure handling and dropped that line, and `color_atlas_needs_clear` is false there, so nothing else clears it. The grey one still is (:2814). Metal does not promise what new shared memory holds: at best nothing shows, at worst rubbish at the edge of an emoji or a colour symbol. It is in both pinned toolkits, `cf3bd4f7` and `60c5c2d2`. Read, not seen: it needs a Mac. *Mend: the line back, and a test in `metal_mac`'s own that reads the new texture.*
2. **Eight of the ten branches do not compile by themselves,** all but `cloud-ui` and `apple-ui`. Their toolkit calls `std.crypto.reserve_wiping`, `wipe_spare`, `trap_wipe_begin` and `trap_wipe_end` (34 calls); the merge left these functions out of std, and only `cab85ffb` on the two others put them back. `blood check ui` on `cloud-android` with its own std: refused. `blood test` on `cloud-linux-png`: refused before the first test. So **no test of the toolkit can run on those branches as they stand**, whatever their commit messages say was run. It fails loudly, no wipe is lost in silence. `android/ui_shell/README.md:20` tells the reader to build with exactly that std. *Mend: merge `cab85ffb` into each, or better, see 4.*
3. **`push.sh`'s check with 0.0.25 stops on a machine that has no copy of the new toolkit.** `blood/ui_app/workspace.sh:17` picks `cf3bd4f7` when the compiler is 0.0.25; `next.sh` (`pin=` and the fetch under it) and `reports/fork/fork-0.0.25/app-check.sh` still read and fetch the old `PIN=` alone. With a clone that holds only what `next.sh` fetches: `fatal: Needed a single revision`, exit 128. Where the commit is there already the check is **green**: 0 functions refused, 8 min 48 s here with two other jobs running. What it checks has changed without a word: the app with the merged toolkit, no more the one that ships by default.
4. **Five toolkits where there was one.** The five pins are five commits on five branches, and the same mend is made by hand on each ("Reveal offscreen menu commands" three times, as different commits). `checks/desktop-toolkit/shared-ui.py` guards it: 152 of 157 shared files are the same, five differ in ways it lists by hash. That is a guard, not a cure. Nothing in the differences needs a branch of its own: each platform's files lie in their own folders. *One branch, `vulti/ui-all-0.0.25`, with all of it, and one pin.*
5. **The branches' tips are not what the app takes.** Behind the tip by: Android 4 commits, Linux 13, Windows 9, iOS 1, Mac 1. Among those not taken: the menu commands off the screen, Windows' repeated letters.
6. **Upstream is two releases on:** 0.0.26 (28 December) and 0.0.27 (30 December), 2,789 commits past 0.0.25. Our compiler branch meets it in 37 files in conflict, the toolkit branch in 68 (31 in `pkg/ui`). `@scrub`, the wipe at a trap, the constant-time marks, Android for x86-64: upstream has none of them. It now finds the futex number by the program's platform (501772e4), which should take the place of ours. Worth having: semaphore borrows (74ec0691), thread ids that are not used twice (9833b93b), files opened on macOS while another makes them (38232fd9).
7. **Linux: the 17th link or file given to the desktop is refused** while 16 openers still run (`pkg/ui/linux/system_linux.inc`, 7c4944ad). Before, it was opened and only not waited for. Where the opener stays for as long as the browser does, a user can come there.
8. **Licences.** `cloud-linux-png` adds the generated files of two Wayland protocols (`viewporter`, `fractional-scale-v1`); `THIRD-PARTY-NOTICES.md` does not name them. The files keep their own headers.

## The wipes and our mends

- The folder `compiler/` is the same tree, 80a60977, as `all-0.0.25` f81cf33e on all ten. So the results of 28 December stand for it: the compiler's own suite, 1,194 files, no test failing on our fork alone. **I did not run that suite again.**
- std: the same tree as f81cf33e on eight; on `cloud-ui` and `apple-ui` only 48 added lines, the four functions of finding 2, word for word those of `ui-all`.
- The library with `cloud-ui`'s std, both back ends, one seed: all 24 parts, 3,561,636 cases, 0 wrong, 0 traps. The Rust side is the released app's crates.
- In `pkg/ui` the lines that wipe are as many as on `ui-all`, kind by kind, on each branch. Of our own tests none is gone. Three of upstream's have other names and expect what ours always did; the fourth counts 63 host functions where upstream has 59.
- The other agent's own commits (61, merges aside): six change an assertion, each to follow what the commit does; none is weaker. New wipes are right as I read them: Android's copy of a frame's text, Windows' caption text, Linux' clipboard on a failed read. Android marks the reader's nodes as sensitive where the view is.
- None of the ten has `vulti/targets`: the processor known at compile time, the public call that lists folders on iOS, Android for x86-64. **An iOS app with these toolkits still names the private `__getdirentries64` if it lists a folder.**
- No handoff or work-in-progress file on any branch.

## The toolkit's tests

**Not finished: no counts.** The runs of `pkg/ui` and `pkg/motion` (`cloud-ui`, then the joined `vulti/ui-one-0.0.25`) were each stopped after 10 to 20 minutes with no result, to give the memory to the 0.0.27 compiler. Known is only that the joined toolkit checks clean with its own std. The tests are owed on the toolkit's 0.0.27 branch, which takes its place.

## The proof tools (`verification/cic/toolchain`)

They stand on upstream's branch `feat/formal-verify` at fe71aaef, a compiler of 0.0.22's time.

| Patch | Changes | Can it let something false through? |
|---|---|---|
| `contradiction.patch` | a search step that builds the proof of `a = a` against `not a = a` | no: it only offers a proof, which is checked |
| `mask-bound.patch` | gives the arithmetic step the known bound of `x & constant`; calls a "refutation" a "candidate" | no, the same. The new wording is the honest one |
| `path-budget.patch` | the most paths through a function from 512 to 4,096, and a bound of its own for visited blocks | **this one is in trusted code:** `lower.blood` says WHAT is to be proved, and the checker cannot see a path it left out. Read: no path is dropped, and past either bound it fails as before. Sound |

The separate checker is built before any patch, as the README says. What I ran, with a compiler of 0.0.22 of our fork in place of the official one:

- All stored bundles pass with a checker I built: 19 by name, and the 16 areas.
- Both of its own negative tests hold: the false variant of the decoy theorem is refused, so are the seven-bit offset and the bound that is one too low.
- My own false claims to the patched prover: 5 of 5 refused, without a certificate. One is false on one input of 65,536, one needs more than 512 paths and is false on one of 1,024. A true one is proved. A true one of 1,024 paths stays open (477 of 3,070 goals): the tool gives up, it does not claim.
- One bit turned over in a certificate, at 40 random places: 40 refused.

**What the proofs do not say, and the README does:** many are of extracted lines or of a simplified copy, and all go through the 0.0.22 of that branch, its std included, not through the 0.0.23 or 0.0.25 that build the app. I did not judge whether each contract says what matters.

## Not checked

Nothing on a Mac, a phone or Windows. Speed: not measured; for the compiler there is no reason, its tree is the same. The size of the apps. A full rebuild of all bundles. The compiler's suite. The C and Objective-C of the branches was read in part: clipboard, input, screen readers, wipes and the merge's conflicts, not the drawing.
