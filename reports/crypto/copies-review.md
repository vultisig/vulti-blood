# The copies of the primitives in other packages: a review

EXPERIMENT, 2026-12-25, on main at d6e5f27. Nothing here ships and no
cryptographer has reviewed it. No port and no copy was changed.

## In short

- **Every `--check` can fail, and does.** In a scratch worktree every copy, and
  every source, was changed one at a time: 18 scripts, none passed a changed
  copy. One changed source goes unseen, by design (below).
- **`quick` never runs its check:** `harness/quick/build-blood.sh` builds a
  stale copy without a word. The other 15 harnesses with copies refuse one.
- **No caller breaks the new number forms.** `seal` and `cosign` have a `Scalar`
  of their own in Montgomery form, where P-256's is now plain. The field is
  `priv` in each, and `seal` converts on every way in and out.
- **The branch budget holds** for `shares`, `vault`, `seal3`, `vault3` and
  `quick`, both back ends (static archives).
- **The packages still behind lose nothing by the resync:** with every copy
  brought up to date in the scratch worktree, eleven were built and pass their
  Blood tests: `sync`, and all listed as behind below but `passkey`, which was not
  tried there. Their differentials were not run.

## Which copies are exact

`sync-copies.sh --check` on main:

- **Exact:** `shares`, `vault`, `sync`, `sshroot`.
- **Behind** (files that differ; not all are primitives): `unlock` (18), `cosign` (18), `emergency` (18), `pairing` (15), `seal` (4), `seal3` (19), `vault3` (22), `actlog` (5), `quick` (4), `passkey` (1), `pqid`.

## What each check was tried with

| | Copies | Changed copy unseen | Changed source unseen |
|---|---:|---|---|
| shares, quick, seal, seal3, unlock, vault3, vault, sync, cosign, emergency, pairing, passkey, actlog | 335 | none | none |
| sshroot | 8 | none | `frost.blood`, when only its end changes |
| `sync-cryp.sh`, `sync-sjson.sh`, `sync-xchacha.sh`, `sync-mldsa.sh` | 25 | none | none |

sshroot's script leaves out the end of `frost.blood` ("the core's moved keys") on
purpose. So a function added there never reaches sshroot, and nothing says so.

Vault's fault, the verdict lost in the shell at the end of a pipe, is gone
from `vault` and `sync`, the only two scripts of that shape. What is left there: a source
that no longer exists gives an empty copy, on writing and on checking, so the
two agree. The build would then fail, so it cannot go unseen for long.

Only `sync` reports a copy that no rule makes any more. No such copy was looked
for in the others.

## Branches, by `harness/ct/tools/branch_budget.py`

Added: P-256 in `shares`, and `vault` and `quick`. A function that is inlined was
followed to its caller and read there: `quick`'s `mul_base` is inside the
harness's `vq_key` (25 branches with Blood's LLVM, 34 with clang: the operation
asked for, lengths, results of calls, runtime flags, "is it the identity", loop
counters). `sshroot` uses P-256 on public data only. The other packages get
theirs after their resync.

## For the owners of the copies

- `quick`: run `harness/quick/sync-copies.sh --check` in `build-blood.sh`, as the
  others do. And `quick.blood` 109, 117 and 132 take the key from `scalar_of` and
  `secret_of`, which return it: a copy can stay where no wipe reaches
  (decision 11).
- A clean residue result for a primitive does not carry over to a package that
  copies it (`p256.md`).
