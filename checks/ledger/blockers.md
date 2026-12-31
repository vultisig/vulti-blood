## The ten cells that block most, ranked

By what a person could lose or leak first, then by what keeps a platform from shipping at all.

| # | Cell | Why it blocks | What turns it green |
|---|---|---|---|
| 1 | Moves across and back (🔴 Linux, ❔ the rest) | Backup and Add device work both ways on Linux, but main fails on large vaults and files over the link; no other platform run; side by side never run | `vulti-wip/review-upgrade` on main; the same runs per platform; side by side on one device |
| 2 | Secrets: every app (🔴/❔, heap only) | Delete vault leaves a copy, pictures and exports unwiped or in the clear; the decoy mend is on main but not re-reviewed; no stack search | Each platform's finding mended; `onlooker.py` rerun on current main; stacks searched |
| 3 | Massive testing: the five shared-screen apps (❔/🔴) | 150 files landed after the last green gate (eb9bd2f7) | `push.sh` and `slow.sh` green on current main, and reported |
| 4 | Core = Rust, all platforms (❔) | No run of the differential on the compiler that builds the apps | The 25 parts, `residue.sh`, `threads.sh` on 0.0.27, 0 wrong (column V too) |
| 5 | No stand-in: iPhone (🔴), with its Features | The device build is text edits over a software-key app | The device app as source on main, with tests of its key path |
| 6 | Secrets: Delete vault, Mac and iPhone (🔴) | A deleted vault stays on disk | The originals removed; a test that looks in both places |
| 7 | No stand-in: Android, Linux, Windows (🔴) | The network identity is a plain file | Each platform's key store |
| 8 | Real hardware: iPhone (🔴), Mac (❔) | Nothing of the newest toolkit or compiler has run on either | The review's Mac list, counts written down |
| 9 | Features: Android, Linux, Windows, extensions (🔴) | Most rows are only part, or owed | `reports/ledger.md` rows to yes |
| 10 | Store rules: every app (🔴) | No privacy manifest (Mac, iPhone), no licence notices, Android unreadable by screen reader, iPhone names a private function | `vulti-wip/review-store` in; manifests tracked; packages carry and show the notices |

## Rows outside the platform table



| Row | State | What it rests on |

|---|---|---|

| Proofs are of the present sources | ❔ | The verification session: 96 of 96 at main `9be290b0` with `vulti-wip/review-verification` `1e3bd96e` (95 by one full regeneration, 110 minutes, the decoy-guards one apart). Green only once `1e3bd96e` is on main. |
| Pasted password leaves nothing | 🟢 wasm page, Linux; ❔ elsewhere | The secure session, `daa60c3b9`: page 6 of 15 before, 0 of 150 after a paste (published page of 31 December, 08:04 UTC); Linux freed blocks over 140 pastes 1 place before, 0 after; 600 of 600 after Lock clean; test red before, both broken copies caught. Not run: iPhone, Mac, Windows, arm64, a real phone. Android: emulator only, on an earlier build. |
| The core compared with the real Rust on the pinned compiler (565f42c7b, Blood 0.0.27) | ❔ part, 42 of 45 harnesses | `reports/fork/move-0.0.27/core.md` section 2 (`65bf5923`). Library whole, x86-64: 7,121,768 cases, 0 wrong, main `0cd6dad7`; arm64 of that commit not finished. Per the session on 31 December, 42 of 45 on main (the page still says 23); the three picture ones pass on `vulti-wip/picture-speed` only, and picture_gallery fails on main until its mend lands. |



What the decoy-guards proof does **not** show (`verification/cic/isolation/README.md`): isolation of the decoy from the real vault. It is a model; from the shipped source only the first statement of seven functions is read. Nothing about indistinguishability, other writes or reads, or information flow.
