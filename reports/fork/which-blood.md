# Which Blood a script takes

2026-12-27, for all sessions whose scripts these are. Until now every script put `~/.blood/bin` first in the path, so with the fork's `env.sh` loaded an installed 0.0.22 was started all the same.

**Now:** the caller's Blood first, `~/.blood/bin` after it. 37 shell scripts (`harness-*/build-blood.sh`, `scripts/*.sh`, `harness-agent-*`, `blood/ui_scout`) print path, version and hash to stderr; 14 Python runners of broken copies hand
the caller's on. Nothing changes where only the installed one is there.

| | |
|---|---|
| A script that checks the pin in `BLOOD_VERSION` | refuses another version, as before, unless `VB_BLOOD=<version>` says it is meant: `VB_BLOOD=0.0.23 sh harness-p256/build-blood.sh` |
| `scripts/build-apple.sh`, `scripts/build-desktop.sh` | want the pinned one to the hash, with no way round: they make what other code takes |
| New scripts | `PATH="$PATH:$HOME/.blood/bin"`, then print `$(command -v blood), $(blood --version)` |

**Look at old results:** what was run on a machine with both, and meant for the fork, was an installed 0.0.22 if the script is one of these and nobody saw a hash.

Tried: `harness-p256` and `harness-quick` with the installed one alone, with the fork first, and with `VB_BLOOD`; the others were read for syntax and not run.
