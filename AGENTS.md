# For any agent that works here

Vulti is a password manager. Everything from version 27 is written in [Blood](https://blood-lang.org), with thin Swift, Kotlin and C shells.
Start with [reports/handoff/NOW.md](reports/handoff/NOW.md): what is out, what is open, what comes next. The owner's decisions are in
[reports/decisions.md](reports/decisions.md); a later one replaces an earlier one.

## How the owner wants it
- Short reports, plain words, milestones only. Don't ask what you can decide: where 26.9 answers a question of behaviour, do as it does.
- One build a day at most, everything finished in it, tested once. In between only for a fault that loses data, stops a start or opens something after Lock.
- Versions are YY.BUILD and go up by one with every build anybody installs (`release/version`).
- Short text on screens. Never a page without a button that leads on. Screenshots allowed. The app's name is Vulti.

## Never, without the owner's own word
- Change a cryptographic primitive, format, derivation, nonce, parameter, key handling or random generation. Write it up for a cryptographer instead.
- Make anything unreadable that a released version stored.
- Add a dependency to what the app ships. Tools are allowed: official source, pinned version, SHA-256.
- Sign for a store, notarize, upload, publish, or change an app identifier. `org.vulti.app` is the real app, `org.vulti.blood` the test one.
- Use a real vault, keychain or credential: test vaults only. Never print or log secret bytes, in tests too.
- Call the app reviewed: no outside cryptographer has looked at it, and the app says so (`VULTI_REVIEWED`).
- Post anything to another project.

## This repository is public
No unreleased security finding, no fault of a released version, and nothing about the owner's devices or vaults in a file, commit message or
branch name. Tell the owner directly. No personal names or emails.

## Git
- Author and committer: `vulti-admin <32980929+vulti-admin@users.noreply.github.com>`. Only trailer: `Co-Authored-By:` with the model that did the work.
- Work on a branch `vulti-wip/<topic>`; finished work is joined to the landing branch, and that to main once its whole suite is green.
- No force-push, no rewritten history. Commit files by name, never `git add -A`. Never commit `.blood/` or `target/`.
- `git reset --hard`, `git clean` and `git checkout -- .` only in a worktree of your own.

## Building and testing
- The compiler, the toolkit and every tool are pinned in `release/pins`; `checks/ci/tools.sh` builds them. Our fork is `vultisig/blood`: branches
  `vulti/targets-0.0.27` (compiler) and `vulti/ui-0.0.27` (toolkit). Move with upstream; drop our patch where upstream has its own.
- App: `blood/ui_app` (`test.sh` the tests, `slow.sh` the slow parts). Core: `scripts/check.sh`. GitHub: `.github/workflows/gate.yml`, `windows.yml`;
  `checks/ci/green.sh <run>` says whether every part was green on one commit.
- Release builds: `release/README.md`. Not signed for a store there.
- A fix comes with a test that failed before it, and a deliberately broken copy that the test catches. Say what you ran and what you did not, with counts.
- A ported module slower than the Rust original is not accepted.
- iPhone, Mac and Apple Watch need a Mac; don't claim a run on a device you did not make.
