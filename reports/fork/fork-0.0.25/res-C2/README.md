# Part C2, run on Linux x86-64, 2026-12-27

Compiler: the fork at f81cf33e, SHA-256 `901550667b71c4a2`. Nothing ships; nothing is production ready.
Trees: `90b61cd` (main), and `11e2873` (`vulti-wip/b25-sources`, the sources mended for 0.0.25's borrow check).

| Port | Tree | Compared, each back end | Wrong | Broken copies caught |
|---|---|--:|--:|--:|
| siterules | 90b61cd | 22,967,082 (`ports.txt` says twice that: `count.py` adds the subtotals) | 0 | 20 of 20 |
| sshroot | 90b61cd | 6,612,794 | 0 | 19 of 19 |
| vaults | 90b61cd | 6,269 | 0 | 14 of 14 |
| actlog | 11e2873 | 2,476,151 | 0 | 35 of 35 |
| emergency | 11e2873 | 7,987,129 | 0 | 25 of 25 |
| vault | 11e2873 | 3,082,836 | 0 | 41 of 41 |
| sync | 11e2873 | 3,153,050 | 0 | 124 of 126, and the other 2 at 25 % of the cases |
| merge | 11e2873 | 24,261 | 0 | 31 of 31 |
| device | 11e2873 | 6,596 | 0 | 17 of 17 |
| totp | 11e2873 | 21,302 | 0 | 39 of 39 |

- The figures of vaults, merge, device and totp include the Rust checked against its own vectors.
- **At 90b61cd actlog, vault, sync, merge and device do not build:** `refused.txt`, one function in all five.
- Not run: `sites` (its harness calls no Blood and needs swiftc; blood/sites is siterules). vault and sync with clang at 90b61cd. The broken copies were built by one back end each: static archives by the built-in one, the shared libraries of vaults, merge, device and totp by clang.
- The broken copies of siterules, vaults, merge, device and totp ran beside an unbroken one that passed; the others' lists have none.
- sync's list by itself (`harness-sync/broken.py`) does not run: its copy of the harness lacks `../harness-ct/heap.rs`. `broken.sh` puts it there.
- sync's `together-line-twice` and `resolve-retires-again` were NOT caught at the script's 5 % of the cases, as `reports/crypto/short-texts.md` already says of them. At `VY_PERCENT=25` both are, with the counts on record in `harness-sync/results/broken.txt` (3 / 12,484 and 4 / 9,288).
