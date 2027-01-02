# Moving into the repository named vulti

2 January 2027. The owner: "Vultisig/Vulti rename to Vulti-legacy and make private. Rename Vulti-blood repo to vulti. Move all missing stuff (like site) to the new vulti", and "Prepare the repo move". Prepared on `vulti-wip/repo-move`. Joined to main the same day. Nothing is renamed yet.

**On the branch**, from vultisig/vulti `0ba84325`: `site/`, `landing/`, `docs/` (the store texts and pictures too), `i18n/`, `SECURITY.md`, the five scripts that make the site's pages, and `pages.yml`, which does nothing until this repository is named `vulti`. New: the Safari banner for the App Store on the home and docs pages, and the wasm app under vulti.org/app/, since a repository has one site. `build-audit.py` and `build-help.py` make the same pages here, byte for byte. `docs/` describes the 26.9 app; it is rewritten for Blood before a Blood release, not now. The root README is the new one; what it said of the proofs is in `verification/PORTS.md`.

**Left behind**: the old app's code (Rust, Swift, Kotlin), its builds and its checks.

**The old versions.** The checks here read the released code from `github.com/vultisig/vulti`, which will be this repository. So seven tags carry it: `v26.6` to `v26.9`, `legacy/align`, `legacy/agent` and `legacy/main`. All of it was public already; the owner: "Keep 26.9 code public". The `v` tags hold the old app's release workflow, which a tag starts: they are pushed seven at once, since GitHub starts nothing for more than three.

**The switch** is `release/move-repo.sh`, run by the owner on their own computer: a cloud session can neither push tags nor rename.
1. `prepare`: 26.9's 12 files are fetched and checked, the tags pushed. Nobody sees a change.
2. `switch`: the domain leaves the old repository; `vulti` becomes `vulti-legacy`, `vulti-blood` becomes `vulti`; the release v26.9 is made with the same bytes; the site is published from here with the wasm app under /app/; every download and page is looked at; issues 5, 14 and 63 move.
3. `private`: `vulti-legacy` becomes private, if the site and the downloads are right.

Each can be run again after a failure. It was tried against a stand-in for GitHub, with the second rename and the upload failing; not yet against GitHub.

Pull requests 60 and 61 stay with the old app.

**What is lost**: the stars and watchers of the old repository; links to releases 26.6 to 26.8, unless they are made again here; GitHub's build attestations of 26.9, which belong to the old repository (the SHA-256 sums stay); old issue and pull request links.

## After the rename: one fetch to try

Android's text recognition fetches its networks from `raw.githubusercontent.com/vultisig/vulti-blood/fe8efa2a8…/android/ocr/`.
GitHub answers under the old name of a renamed repository (tried on two others). Try `en_dict.txt` there once after
the rename, and keep commit `fe8efa2a8` reachable: no squash, no rewriting, and no other repository named `vulti-blood`.
