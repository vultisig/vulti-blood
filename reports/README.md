# Reports: where things are

| Read first | |
|---|---|
| `decisions.md` | every decision of the owner, numbered |
| `production/BRIEF.md`, `production/ledger.md` | the bar for production and where each platform stands |
| `review-2026-12-30/` | the review of 28 to 30 December, one report an area |
| `fork/` | our compiler fork; `fork/move-0.0.27-BRIEF.md` for the move to Blood 0.0.27 |
| `handoff/main-session.md` | the coordinating session's state |
| `handoff/RULES.md`, `handoff/child-rules.md` | rules for every session |
| `handoff/mac/QUEUE.md`, `handoff/ios/QUEUE.md` | work for the two agents on the owner's Mac |
| `ledger.md`, `ledger.tsv` | features, screen by screen |
| `tidy.md` | the layout of the repository since 30 December (the 55 harness folders of the top level are now `harness/<name>/`), and the one line that brings an older branch over |

By area: `android/ crash/ crypto/ ext/ fuzz/ hardening/ i18n/ ios/ linux/ mac/ net/ packages/ site/ ui/ upstream/
walks/ wasm/ watch/ wear/ windows/`. The Mac agent's own reports are in `handoff/mac/ui/` and the folders beside it
that scripts or code still name.

## Archive (2026-12-30)

Finished evidence was moved, not deleted; history keeps the old paths.

- `archive/mac/<name>` was `handoff/mac/<name>`: the first build probes, relay and speed runs, size climbs.
  A report that names such a folder by a relative path (`speed-mac-4/…`) means the folder here.
- `archive/early/<name>` was `reports/<name>`: the first phases (0 to 7), the helper and alignment reports.

Not moved: anything a script or source file names by path.
