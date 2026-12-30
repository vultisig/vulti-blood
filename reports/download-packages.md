# Download packages: superseded

2026-12-30, release session. This page was a how-to written by another agent on 28 to 30 December, with no decision
behind it. It is replaced by:

- `reports/production/release-steps.md`: what only the owner does, per platform, with the commands;
- `release/README.md`: the one release command, the switch, the names;
- `reports/production/release.md`: what was built and what was not.

Why it was taken out rather than kept beside them:

1. It told the reader to sign with Developer ID, notarize (`dmg.sh --notarize` submits to Apple) and hand out a
   sideloaded Android package. Those are the owner's acts alone (decisions 70 and 71), and nothing may be handed
   out before the ledger's rows are green.
2. It named identities nobody decided: `com.vulti.blood.preview`, "Vulti Blood Preview", a preview signing key to
   keep. Decision 73: separate apps with identifiers the owner chooses (`reports/production/identifiers.md`).
3. Its version and build numbers were arguments typed by hand; there is one file now (`release/version`).
4. Its Android command builds arm64 only and no bundle; its Mac path names no extension step that can be notarized
   (`mac/ext/plugins.sh` signed with `--timestamp=none`).

What was right in it is kept in the pages above: test vaults only; keys and packages outside the repository;
check the certificate before an update; a checksum file after signing.
