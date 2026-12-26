# password_import at 3f6bfc16
The reference is now the core's `password_import.rs` (it came with `de09b74a`), called directly. Before, it was the apps' Kotlin and Swift.

## What differed
Found by the new cases, run against the old port before it was changed. Mismatches of files:

| cases | files | differ |
|---|---|---|
| random exports, seed 53759 | 5,000 | 473 |
| odd addresses (from `harness-import-rust`) | 5,000 | 748 |
| hosts near the rule (new) | 5,000 | 3,465 |
| letters whose case is hard | 5,000 | 16 |
| every address the rule turns on, as URL, title and vault host (new) | 2,550 | 744 |
| every character | 2,781 | 1 |

All come from the site rule (`sites.rs`), by what differs first: host, counts, `notIn`, quick, whether the file is refused, notes.

| point | input | old port | Rust |
|---|---|---|---|
| a scheme only before `/`, `?`, `#` | `bank.com/?next=https://evil.com` | evil.com | bank.com |
| a backslash is a slash | `evil.com\@bank.com` | bank.com | `evil.com\@bank.com` |
| two colons are no port | `a.com:80:90` | a.com:80 | a.com:80:90 |
| space inside | `https:// bank.com /x` | with spaces | bank.com |
| `www.` only when the site is the same | `www.gov.uk` | gov.uk | www.gov.uk |
| dots at the end of a vault's host | `bank.com..` | no host | bank.com |

Also missing, by reading: ids from random bytes, dates (`new_id`, `NewLogin::entry`), `new_login`. All there now.

## Changed
- `blood/password_import/sites.blood` (new): `clean`, `without_www`, `key`, from `blood/sites`. **The list is still not in the port:** the caller gives `site_of_login(host)`. That one answer also says whether `www.` may go: it may when the site is shorter than the host. I reasoned this from how the list works; the comparison covers wildcard and exception names (`www.ck`, `city.kawasaki.jp`), shared hosting and addresses.
- **The seam changed** (header, schema and harness together; `vbgen check`: the same 5 functions). `ask` gives the cleaned site. Roots are `site_of_login`, not `normalizeHost`. A vault's code is given as `Totp::from_secret` keeps it. `plan` takes the date and random bytes, 16 a row, and gives id and both dates. `new_login` is new. **Existing callers of `ask` and `plan` must follow.**
- Still asked of the caller: one-time codes and `normalize_login_url`.
- The core never says "no passwords" of an app exchange. `plan` says it of any rows; the header tells the caller to ignore it there.

## Vectors
1,075 (710 before). Of the 710, 253 answers changed, the number `reports/alignment/import.md` has. I looked at each kind: `example.com:80:90` and three other odd hosts; codes kept in one form (`gezd gnbv…`, `…PXP====`); short keys now read (`123456`); one link with an unknown algorithm refused; 6 counts that follow from these. None unexplained.

## Runs
| | |
|---|---|
| `blood check`, `blood test` | ok; 25 passed |
| harness tests | 11 passed |
| differential, seeds 11 and 12, `VB_DIFF_CASES=40000` | clang 292,110 and 291,777; built-in 292,110 and 291,777: **0 mismatches, 0 traps** |
| damaged frames | 23,009 refused, 191 answered, 0 traps |
| `importspeed check 5000 3` (`harness-import-rust`) | 16,075 files, 0 not as the core |
| broken copies | 27 of 27 caught |

clang `97b2ba5c…8fa9f3`, built-in `61a2c8d7…79b7e` (sha256, first and last digits). `sync-sjson.sh --check` is clean.

## The apps' runners
- No test compares with the apps now: the core differs from them on purpose. `src/bin/apps.rs` counts it. Kotlin at `0b6c407f`, run here: 184 of 1,075 kept cases, 537 of 5,000 random, 13 casing, 3,510 hosts. **Swift not run: it needs a Mac.**
- `harness-import-rust` compiles. `importways` (four ways) was **not run**: its script builds Mac libraries.
- Removed tests, by name: `vectors_are_the_references`, `all_three_on_the_vectors`, `all_three_on_random_cases`, `all_three_on_every_character` (Kotlin, Swift and the port held to one
  another). Their successors have the core as the reference.
- Removed too: `broken.py` (now `broken.txt`) and `witness.rs` (now `apps.rs`).

## For the coordinator
`bindgen/check-vectors.sh` needs `vb_password_import_new_login=-1` beside the other three, or the app builds fail. The patch is with `list_model.md`.

## OWNER
- Known and kept: a NUL inside a username or password can make two logins look the same to an import. An app exchange never says that no row has a password, a file does.

## Run again by the lead
Seed 77, `VB_DIFF_CASES=20000`: all 11 tests on both back ends, 0 mismatches, 0 traps.
