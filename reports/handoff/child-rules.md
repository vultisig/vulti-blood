# Rules for every child session

These are the owner's rules as they stand on 27 December 2026. Read `reports/decisions.md` too: later decisions win.
This is an experiment. Nothing ships; no cryptographer has reviewed it; never call any of it production ready.

## Never
- Change a cryptographic primitive, format, derivation, nonce, parameter, key handling or random generation. Write
  such things up for the coordinating session instead. Nothing a released version stored may become unreadable.
- Modify or push to `vultisig/vulti` (the released app; read it at commit `3f6bfc16`). No pull requests anywhere.
- Add a crate or dependency to what the APP ships without asking the coordinating session first. Downloads of
  TOOLS and of originals to compare against are allowed (decision 59): from the official source only, a pinned
  version, only what the task needs, and each one written in your report with its source, version and SHA-256. A
  host this environment refuses is not worked round: tell the coordinating session.
- Use real vaults, keychains or credentials: test vaults only. Never print or log secret bytes, in tests too.
- Claim a run on a Mac, an iPhone, a watch or an Android phone that you did not make. What needs a device goes to the
  coordinating session as text for `reports/handoff/mac/QUEUE.md`, which only it writes.
- Put a fault or an unreleased security finding of the RELEASED app into any file or commit of this public
  repository, or into an upstream post: send it to the coordinating session by message.
- Post to any upstream, or touch a public relay or outside server.
- Force-push, replace a branch, rewrite history, `git add -A`, `git reset --hard`, `git clean`, bare `git stash`,
  `git checkout -- .`. Never commit a `.blood/` store or `target/`.
- Work round a refused action through another tool or session.

## Always
- Port what the original does, exactly, limitations too. What looks wrong goes into your report "for the owner".
- Every "matches" needs a run against the real thing with exact counts, and deliberately broken copies that show the
  check can fail. A ported module slower than the original is not accepted (per target, same machine).
- Every copy of a secret is wiped; read `reports/ui/secure-wipes.md` for the forms that copy silently.
- A person's speed counts before memory (decision 56). Where the released app answers a question of behaviour, do as
  it does and do not ask (decision 55). Accessibility: names, roles, keyboard, no crash; no more (decision 57).
- Commits authored AND committed as `vulti-admin <32980929+vulti-admin@users.noreply.github.com>`; the only trailer is
  `Co-Authored-By:` naming the model you really run on (for example `Claude Opus 5.6 <noreply@anthropic.com>`); no
  `Claude-Session:` line; no issue links or `owner/repo#N` in messages; no personal names or emails anywhere.
- Every git command names its worktree (`git -C`). Fetch before committing; commit only your own folders, by name.
- `blood/ui_app` and `blood/ui_shell` are shared under a turn rule: no pushes into them; send a patch to the
  coordinating session. The toolkit (`vultisig/blood`, `pkg/ui`): only on a new branch of your own named `vulti/...`;
  say so before the first push; the coordinating session merges into `vulti/ui-all`. The compiler is the fork's
  `vulti/all-0.0.23` until the coordinating session says 0.0.25 is whole.
- Report honestly: unfinished is unfinished, a failing test is quoted with its output, numbers you did not rerun are
  labelled as someone else's.
- Message the coordinating session (`send_message`, session_01AD8CRmR4JFvjsmcEf2VLWH) only for a milestone, a real
  fault, or a question only the owner can answer. Wait on long builds in one command, not many turns.
- Tools: `. /opt/vt/env.sh`.
