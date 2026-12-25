# Shared brief: security features in a fork of the Blood compiler

The owner has forked the Blood compiler (github.com/anomalyco/blood, MIT, self-hosted: the compiler is written in Blood) to github.com/vultisig/blood, to add what a password manager needs before it could trust Blood with cryptography. You implement ONE feature on ONE branch in your own git worktree.

## Why (evidence from porting crypto to Blood 0.0.22, reports in /Users/dev/Dev/Vulti/vulti-blood/reports/crypto/*.md — read xchacha.md, mlkem.md, mldsa.md, frost.md "constant time", "wiping" and "gaps" sections first)
- Nothing marks data as secret; branch-free source is rewritten freely (masks became csel/cset) and nothing checks the result.
- Default overflow-checked arithmetic silently put trap branches (`b.vs`) on a secret-derived sum in ML-DSA signing until `@overflow(wrap)` was added.
- Traps skip `defer`, so wipes do not run on a crash. Secrets stay in registers, spills, and in the source of a moved linear value (FROST nonces stayed on a dead stack frame). `Copy` structs of named fields cannot be passed to `volatile_zero`.
- No constant-time checker. `blood build --emit ir` refuses a library package.
- std/crypto/secret.blood documents some of these limits itself.

## Rules
- Your worktree is /Users/dev/Dev/Vulti/blood-fork-wt/<name> on branch `vulti/<name>` (already created from `dev`). Work ONLY there, plus a report file /Users/dev/Dev/Vulti/vulti-blood/reports/fork/<name>.md. Never touch /Users/dev/Dev/Vulti/blood-fork itself, other worktrees, /Users/dev/Dev/Vulti/vulti, /Users/dev/Dev/Vulti/worktrees/*, or existing files in vulti-blood (READ only; copy a crypto package to your scratch folder if you need to compile it with your compiler).
- Every git command as `git -C <absolute worktree path>`. Commit on your branch (small commits, plain messages, each ending with the line `Co-Authored-By: Claude Fable 5.2 <noreply@anthropic.com>`); before the first commit run `git -C <wt> config user.name vulti-admin` and `git -C <wt> config user.email 32980929+vulti-admin@users.noreply.github.com`. NEVER push, never open issues or PRs, never contact upstream. No network, no downloads, no installs (no brew, no rustup). Do not modify the installed toolchain in ~/.blood; build your compiler to /Users/dev/Dev/Vulti/blood-fork-wt/<name>-out/blood-dev and use that binary to test.
- Follow the repo's own rules: read AGENTS.md, docs/compiler-workflow.md, compiler/llvm/AGENTS.md, docs/invariants.md, docs/style.md, skills/blood/SKILL.md in your worktree before changing anything. Compiler code is written in Blood. Extend the canonical owner of a concern; add tests beside it; finish with `blood check` and `blood lint` on what you touched; docs and `--help` text change in the same commit as behaviour.
- The installed compiler is 0.0.22 (~/.blood/bin/blood); the fork's `dev` branch is newer. If the installed compiler cannot build `dev`, find the supported bootstrap route in the docs (seed pin, releases/); if there is none offline, branch your work from the tag `v0.0.22` instead (`git -C <wt> reset --hard v0.0.22` is allowed in YOUR worktree only, before any commit) and say so.
- Other agents are building other worktrees at the same time: expect a loaded machine; keep your store inside your worktree.
- Scratch space: /private/tmp/claude-501/s/854282325132/scratchpad/fork-<name>/.

## Deliverable
A working, tested change on your branch that upstream could plausibly accept (their style, their test conventions, no hacks), and the report: what you built, design choices and alternatives rejected, exact commands and results (compiler tests you ran, pass/fail counts), a demonstration on the real crypto ports named in your task, what is NOT done, known unsoundness or false positives/negatives, and a draft of the upstream GitHub issue text (title + body, factual, no mention of this owner's product) describing the problem and your approach. If the full feature does not fit, land the smallest complete, tested slice and say exactly where you stopped. Report failures as failures.
