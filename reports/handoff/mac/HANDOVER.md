# The Mac session, handed over (2026-12-28)

For whoever takes the Mac work next (the owner hands it to another agent). The state of the whole programme is in
`reports/handoff/main-session.md`; the Mac's work list is `reports/handoff/mac/QUEUE.md`. This file says only what
those two do not: how the Mac session worked, where its things are on this Mac, and what is half done.

Paths: DEV is the folder that holds this checkout. SCRATCH is `/private/tmp/claude-501/s/599319929471/scratchpad/mac3`
(about 496 GB on 28 Dec, nearly all of it builds and caches; a restart of the Mac may clear it: nothing there is needed that cannot be built
again, but the builds and measuring scripts save hours).

## The job

A coordinating session works on Linux and writes `QUEUE.md`. The Mac session does only what needs a Mac: builds, signs,
runs, measures and pictures the apps, and writes reports into `reports/handoff/mac/`. Entries in order; results as a
paragraph under "## Done" in `QUEUE.md`; what needs a person under "## Needs the owner". Push after every finished
entry. A failure is reported with its output, not worked around; say what ran and what did not, with counts.

## The owner's rules (in their words where quoted)

- Posts, commits and pushes ONLY as `vulti-admin` (`32980929+vulti-admin@users.noreply.github.com`); never under the
  owner's personal account, name or email, anywhere. Check `git credential fill` gives `username=vulti-admin` before
  every push. No personal name, no session link, no issue link or "owner/repo#N" in a commit message.
- This repository is PUBLIC. Nothing private in it: no home paths, names, secrets, real vault data.
- "Test vaults only." The released app "Vulti", its keychain items, its data and its Bonjour type `_vulti._tcp` / port
  47823 are never touched. Never a real vault or credential; never print a secret. Password fields, OS password,
  permission and Touch ID prompts are the owner's. Change no system setting; never lock the screen or sleep the Mac.
- Test apps: their own names and bundle identifiers, signed with the owner's PERSONAL team `243DQ8379V`, never the
  company team. Agents' scratch copies use an identifier NOT under `org.vulti.*`.
- Nothing in `blood/` or `mac/` on main is mended by the Mac: mend in scratch or on a `vulti-wip/*` branch and report.
  `vulti-wip/*` branches go only to `vultisig/vulti-blood`. Nothing to `vultisig/vulti`. No pull requests, no force.
  Never `git add -A`: files by name. Never `reset --hard`, `clean`, bare `stash`.
- DEV`/vulti` (the main checkout) is never modified or entered. `~/.blood` and `~/.cache/blood` are never modified.
  No download, install or new dependency without the owner's yes.
- Upstream (anomalyco/blood): issues only, as vulti-admin, each approved by the owner; no pull requests, no comments,
  no reply to a maintainer without asking; nothing about our app or any person.
- Change no cryptography, format, derivation, nonce or random generation.
- "ok don't accept any issues you find, take advantage of this port to bring this app up to a higher standard".
- "I think as a rule I prefer user-speed over device ram usage."
- Accessibility: "just enough to pass app store".
- Pixels: "Fix. I want it exact" (the Blood screens against the Swift app). Palette of the Blood apps: red, not gold.
- "dude get committing": commit small and often; push work branches as they grow.
- Do NOT build with `--exports`, and do not apply `reports/handoff/ui/own-name-takeover.patch`, until the owner says.

## Where things are on this Mac

- Toolkit and compiler fork clone: DEV`/blood-fork` (origin `vultisig/blood`); worktrees in DEV`/blood-fork-wt/`
  (`ui-all-e83a` is the pinned toolkit `e83a66ea`; `ui-text-21d2` has two rebuilt shader files uncommitted, now
  superseded by `2224d653`; `ui-text-2224`). Compiler used: DEV`/blood-out/all-0.0.23/blood` (the pin file says
  0.0.22: pass `VB_BLOOD=0.0.23`, and `BLOOD_STD_STORE` must be set).
- The Swift app's source, read only: DEV`/worktrees/mac/first-mac-build-15`.
- **The owner's own test app is running**: "Vulti Blood Screens" (`org.vulti.blood.screens`), the copy at
  SCRATCH`/e90/owner/`; its test vault with Touch ID is in `~/Library/Application Support/Vulti Blood Screens`
  (list by names and dates only, never read; never start a test with `window FOLDER` on a bundle carrying that name).
  Newer signed bundles, not started: SCRATCH`/e105/owner/` (the red look), SCRATCH`/e107/owner/` (main `ffdeffed`).
- Each queue entry's scratch is SCRATCH`/eNN/`; its brief is SCRATCH`/ENTRYnn-TASK.md`; the common rules for
  sub-agents are SCRATCH`/MAC-RULES.md` (read it: it is the long form of the rules above).

## Branches of the Mac's (on `vultisig/vulti-blood`)

- `vulti-wip/mac-parity` `2d29ce84`: the look branch (51 commits under `blood/ui_app`); judged to stand; not merged.
- `vulti-wip/mac-size` `311e7f57`: the size climb (signed bundle 16,790,362 to 13,578,671 bytes); may go to the gate
  (queue 102); after it lands, run `mac/ui-shell/same.py` on the new main once.
- `vulti-wip/mac-memory-search` `6991fe7e`: five memory-search tests made real on a Mac; NOT looked over.

## Half done (stopped in mid-work; no report exists; start each again from its brief)

1. **Queue 105** (a disk that never answers; the doors; memory searches): brief SCRATCH`/ENTRY108-TASK.md`, scratch
   `e108`. Runs were made, no figures kept in a report. Deliverable `ui/system-mac-14.md`.
2. **Queue 106** (toolkit text `2224d653`, second run): brief SCRATCH`/ENTRY110-TASK.md`, scratch `e110`. It built.
   The question: does the first frame of a login's page opened for the first time beat 7.68 ms. Deliverable
   `ui/text-mac-2.md`.
3. **The Swift pictures anew from one recipe** (so that exactness can be shown; 2,127 of 3,403 differing rows were the
   comparison's own): brief SCRATCH`/ENTRY109-TASK.md`, scratch `e109` (recipes, masks, comparison scripts).
   Deliverable `ui/reference-2/` and `ui/parity-mac-3.md`. Seen on the way: Blood's Sort menu lacks "Sort" as heading.

## Known and reported, waiting on the coordinator or the owner

- The list behind Settings is drawn wider in the look branch's bundle (`App.column` in `state.blood`).
- Left behind by sub-agents, harmless, not removed: three preference files (`org.vulti.blood.parity`, `vulti-parity`,
  `local.scratch.parity86`), `sysprobe.plist`, one keychain item `get.throttle` under a scratch service name, empty
  group-container folders of renamed copies. Removing them is the owner's yes.
- For the owner by hand: Touch ID on new builds; Lock as the Mac sleeps; Wi-Fi off and on; two provisioning profiles
  for AutoFill; two-device pairing once a phone build exists; whether to open the red-look bundle in place of the
  running one; whether to do the identifier takeover after the look and size branches merge.
