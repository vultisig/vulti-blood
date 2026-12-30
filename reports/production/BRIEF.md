# Towards production: brief for every session (2026-12-30)

The owner, 30 December: "finished codex, continue, keep going, you are in charge, spool up more agents to get
this production ready". The other agent has stopped; its last commit on main is `e1ff0590`. From here main moves
only through the app gate's push turn (session A), one session at a time.

"Production ready" is the goal now. It is not a claim: nobody writes "ready", "secure", "verified" or
"equivalent" into a file until the row for it below is green with evidence. No cryptographer has reviewed this yet.

## Order

1. **Main green** on `e1ff0590` or later: the review's mends (`reports/review-2026-12-30/`), through the gate.
2. **What the other agent pushed on 30 December after `c513f7a1`** (488 commits, 854 files) is reviewed as the
   first part was. The reviews of the morning do not cover it.
3. **Blood 0.0.27** everywhere (`reports/fork/move-0.0.27-BRIEF.md`).
4. **The bar**, per platform (Mac, iPhone, watch, Android, Wear, Windows, Linux, extensions, web demo), one row each
   in `reports/production/ledger.md`, kept by the ledger session; a row is green only with a report that says what
   ran, where, with counts:
   - features: all that the released apps up to 26.9 have (decision 67); nothing new the released app lacks is
     switched on without the coordinator's word
   - separate apps (decision 73): a vault moves from each released version (26.6 to 26.9) to the Blood app and
     back by pairing, backup and emergency kit; a Blood device and a released device pair and sync; both apps
     installed side by side do not fight (hard rule: whatever a released version wrote, the Blood app reads)
   - secrets: no leftover in memory, on disk, in logs, in the clipboard beyond what the released app leaves; Lock
     means locked; the decoy cannot be told from the vault; no crash report or dump (decision 63)
   - no stand-in key, test door, lab identity or scripted mode reachable in a build meant for people
   - core against the Rust, on the compiler that builds the app; speed at or under the Rust; faster than the
     released app; size
   - look: as the Mac app (decisions 39, 61); differences only in `reports/ui/visual-differences.md`
   - massive testing: gate, walks, fuzzing, two and three devices, bad networks, full disk, killed mid-save
   - run on real hardware, not only emulators
   - store rules: privacy manifest, permissions texts, accessibility enough to pass (decision 57), licences and
     third-party notices
   - docs: build from a clean machine; what each claim rests on
5. **For the owner only** (prepared, never done by an agent): app identifiers, groups and profiles; signing,
   notarization, any upload or publication; a cryptographer's review (we prepare the package:
   `reports/production/for-the-cryptographer.md`); real devices we lack; words to upstream.

## Rules (unchanged)

Change no cryptographic primitive, format, derivation, nonce, parameter or random generation: write it up.
A mend has a test red before. No force-push; no branch replaced. Commits as vulti-admin, author and committer,
only the `Co-Authored-By` trailer; no session lines; no issue links. Test vaults only. Findings about the
released app go to the coordinator by message, never into this public repository. A refused action is not worked
round. Reports short: what ran, what did not, counts.
