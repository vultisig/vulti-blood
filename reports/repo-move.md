# Moving into the repository named vulti

2 January 2027. The owner: "Vultisig/Vulti rename to Vulti-legacy and make private. Rename Vulti-blood repo to vulti. Move all missing stuff (like site) to the new vulti", and "Prepare the repo move". Prepared on `vulti-wip/repo-move`; the switch comes after 27.9. Nothing is renamed yet.

**On the branch**, from vultisig/vulti `0ba84325`: `site/`, `landing/`, `docs/` (the store texts and pictures too), `i18n/`, `SECURITY.md`, the five scripts that make the site's pages, and `pages.yml`, which does nothing until this repository is named `vulti`. New: the Safari banner for the App Store on the home and docs pages, and the wasm app under vulti.org/app/, since a repository has one site. `build-audit.py` and `build-help.py` make the same pages here, byte for byte. `docs/` describes the 26.9 app; it is rewritten for Blood before a Blood release, not now.

**Left behind**: the old app's code (Rust, Swift, Kotlin), its builds and its checks.

**The old code that our tests read.** 165 files here name `github.com/vultisig/vulti`, most at a fixed commit: cargo fetches the released core from there to compare against. Under the new names that address is this repository, so those commits have to be in it, or the comparisons can't run. Two tags carry them: `v26.9` and `legacy/align` (the tip of `align-core`), with `legacy/agent` for one commit more. The same tags keep old links to those commits alive. The owner, 2 January 2027: "Keep 26.9 code public".

**The switch, in this order**
1. 27.9 is green and no run is going. Sessions pause.
2. The tags above are pushed here; the branch is joined to main.
3. In GitHub, the owner: `vulti` becomes `vulti-legacy`, then `vulti-blood` becomes `vulti`. Old addresses of vulti-blood lead on by themselves.
4. Pages: in `vulti-legacy` the domain vulti.org is taken out; in `vulti` the source is "GitHub Actions" and the domain vulti.org is set. Until both are done the site is down for some minutes.
5. The release v26.9 with its 12 files, the same bytes and sums, is made in `vulti` and marked latest: the site's downloads and the agent's install line read "latest". Then `pages.yml` is run by hand.
6. Looked at: vulti.org, /docs.html, /help.json, /c, both files under /.well-known, /app/, each download link and its sum, one full gate.
7. Issues 5, 14 and 63 are moved here if they still hold; pull requests 60 and 61 are closed or carried over.
8. Last, the owner makes `vulti-legacy` private.

**What is lost**: links to releases 26.6 to 26.8, unless they are made again here; GitHub's build attestations of 26.9, which belong to the old repository (the SHA-256 sums stay); old issue and pull request links.
