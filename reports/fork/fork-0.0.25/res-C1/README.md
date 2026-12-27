# Part C1: ports above, one half, on the 0.0.25 fork

2026-12-27, Linux x86-64, clang 18.1.3, 4 cores, 16 GB. Compiler `901550667b71c4a2` from `f81cf33e`, built here by `setup.sh fork`.
Tree `11e2873` (the sources mended for 0.0.25, on main as `40e55fc`); `quick` once more from `7613c0e`, which has `b2e9d4d`.
Nothing ships; no cryptographer has reviewed it.

| Run | Compared | Wrong | Tests |
|---|---|---|---|
| ten ports, own back end | 28,153,257 | 0 | 122 passed, 0 failed, 2 ignored |
| ten ports, clang | 28,153,257 | 0 | the same |
| newer `quick`, own, then clang | 11,659,183 each | 0 | 13 passed, 0 failed, 2 ignored each |

The two ignored are `quick`'s `make_set` and `measure`, which its test `what_is_left` runs. Lines and library hashes: `ports.txt`.

Broken copies, built-in back end only, caught of all (controls not counted):

| shares | seal | seal3 | vault3 | unlock | cosign | passkey | pairing | pqid | quick | newer quick |
|---|---|---|---|---|---|---|---|---|---|---|
| 15/15 | 15/15 | 20/20 | 21/21 | 12/12 | 14/14 | 14/14 | 33/33 | 5/5 | 23/23 | **26/27** |

**Missed: `label_moved` in the newer `quick`**, in the run and in three more by itself. It makes `name: move k` a `k.clone()` (`build.blood:109`), so that a folded label should be left unwiped.
`what_is_left` finds nothing of the labels on this compiler. `b2e9d4d` says all 27 were caught when it was written. The cause is not known.

Not run: broken copies with clang (`broken.sh` has no such run). A first `shares` run on `af52657` was stopped unfinished when the sources changed, and is not counted.
