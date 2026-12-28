# Blood iOS: handover of the iPhone and watch work on the Mac

2026-12-28. Written by the local agent "Blood iOS" for the agent that takes this work over, by the owner's word.
The owner said the work resumes on Wednesday 30 December.

## Read first

- `reports/handoff/ios/QUEUE.md`: open entries at the top; what was done, and the owner's decisions, under "Done".
  The last note there is the wind-up.
- `reports/handoff/child-rules.md` and `reports/decisions.md`: binding.
- `reports/watch/mac-entries.md`: the watch entries, A6 among them.
- The reports of this work, each with a folder of the same name: `setup.md`, `link-1.md`, `first-screen-1.md`,
  `baseline-1.md`, `sim-1.md`, `host-1.md`, `duo-1.md`, `opt-1.md`, `opt-2.md`, `stage-2.md`, `crash-1.md`,
  `watch-1.md` to `watch-5.md`, and `red-look-1/`.

## The owner's rules for this Mac, as given to me

- Everything goes out as `vulti-admin` only (author and committer). No issue links in commit messages, no personal
  names or emails anywhere.
- Never modify or push to `vultisig/vulti`. No pull requests, no force-push, no history rewrite.
- Test vaults only. Never touch the real Vulti app, its keychain items or its data, on this Mac or any device. The
  experiment runs under its own name and ids, team 243DQ8379V.
- Never print or log secrets. Post nothing public (no upstream issues or comments) without the owner's word each time.
- Report honestly with counts: what ran, what did not, failures with their output.
- Another agent measures pixels and timings in the Mac app: do not drive the Mac's screen or bring windows to the
  front; simulators headless; heavy builds at low priority (`nice`). Do not use its folder
  `/Users/dev/Dev/Vulti/vulti-blood`, its branch `vulti-wip/mac-parity` or `reports/handoff/mac/QUEUE.md`.
- The owner's decisions since: downloads allowed; `org.vulti.blood` for all app ids, the Mac app too, and the Mac
  screens app takes that id over from the first experiment app ("takeover"); the iPhone app must work on the
  folding iPhone Duo; the red look for every app; the local agent owns iOS and watchOS and tells the coordinator
  through the queue; the watch ships only the text it can show.
- No signed device build and no id registered until the coordinator's entry for it is open with the ids written out.

## What is where on this Mac

| Thing | Place |
|---|---|
| This repository, in step with `main` | `/Users/dev/Dev/Vulti/vulti-blood-ios` |
| The toolkit (`vultisig/blood`), local branch `vulti/ui-ios`, one commit (244d7b08, shaders) past the cloud's branch, pushed as `vulti/ui-ios-mac` | `/Users/dev/Dev/Vulti/blood-ios-src` |
| The released source at 3f6bfc16 with the Blood drop-in (watch builds) | `/Users/dev/Dev/Vulti/vulti-watch` |
| A copy of it for the paired test: owner check skipped in simulator builds, nothing else | `/Users/dev/Dev/Vulti/vulti-watch-pair` |
| A copy with the cut word lists | `/Users/dev/Dev/Vulti/vulti-watch-words` |
| The Rust baseline, and two copies for pictures | `/Users/dev/Dev/Vulti/vulti-watch-rust`, `vulti-watch-shots-rust`, `vulti-watch-shots-blood` |
| The compiler 0.0.23, the first agent's, READ ONLY | `/Users/dev/Dev/Vulti/blood-out/all-0.0.23/blood` |
| Scratch: builds, the std store, build settings (`ios-stage2/env.sh`). A restart may clear it; all of it can be made again from the scripts | `/private/tmp/claude-501/s/190793729218/scratchpad/` |

Simulators: every one named "BloodIOS-..." is this work's, all shut down, none deleted. "BloodIOS-pair-phone" and
"BloodIOS-watch" are a pair and still hold the test vault and the watch's share of `watch-5.md`. The iPhone Duo
simulator was there before and was used for `duo-1.md`. Any simulator found running is someone else's.

## Where the work stands

Done and reported: the iPhone app's screens run in the simulator through the whole test-vault flow; it locks when it
leaves the front and covers its picture; fold, half open and open on the Duo (first screen only); the size and
start-up climbs; shaders built with the app; what a crash leaves; the watch over the Blood core at 2.25 MB with its
screens, engine and word lists checked; a watch on the Blood core joined a vault made by the released iPhone code.

Next, in this order unless the queue says otherwise:

1. Build the merged `ios/ui_shell` and run `scripts/first.txt` and `again.txt`. The last merge (the coordinator's
   changes with the shader step in `build.sh`) merged without conflict and was NOT built.
2. Queue entry 6: the coordinator's form of stage-2 patches 1 to 3, built for iOS and seen in the simulator.
3. The paired run to its end (`watch-5.md` lists the taps): a login with a one-time code, lock, unlock by the watch
   three times with seconds, the code by the watch, stop on the watch.
4. Queue entry 7: AutoFill and the share sheet in the simulator.
5. Watch A6: the watch libraries with compiler 0.0.25, then the speed run again.
6. Entry 4: the card reader's timing, on a quiet Mac, not at low priority.
7. Smaller: the word-list check as a build phase; real touch (fling, edge swipe, fold while typing, more screens on
   the Duo); the remaining 170 ms of shader work; what `stage-2.md` lists as still wrong on screen.

Waiting on others: the red palette and the id takeover in the shared screens (the coordinator); the compiler flags
of `opt-1.md` that change generated code (the coordinator); an Apple Watch paired to this Mac, and the profiles for
a signed build (the owner).

## Learned the hard way

- An app that crashes without handlers in a headless simulator raises the Mac's "quit unexpectedly" dialog on the
  owner's screen, which offers to send a report to Apple. Do not crash an app there without the `_exit` handlers.
- The paired simulators see each other only when the watch is started first and given about a minute; otherwise
  the iPhone app shows its watch row as "Soon".
- A simulator has no Face ID enrolled, so the released iPhone app's owner check brings up the system's passcode
  sheet. Do not type into it; use the `vulti-watch-pair` copy.
- Pushes to `main` race with other sessions: fetch, merge without rebase, push, and try again.
- Helper agents were refused the tool that taps in a simulator; the main agent had to do every tap.
- The watch's old `scripts/shots/watch.sh` fails at 3f6bfc16 (it does not copy `i18n/`).
- The test passphrases of the paired vault are in no file. Make a new test vault if one must be opened by passphrase.
