# password_import at 3f6bfc16
The reference is now the core's `password_import.rs` (it came with `de09b74a`), called directly. Before, it was the apps' Kotlin and Swift.

## What differed
Found by the new cases, run against the old port before it was changed. Mismatches of files:

| cases | files | differ |
|---|---|---|
| random exports, seed 53759 | 5,000 | 473 |
| odd addresses (from `harness/import-rust`) | 5,000 | 748 |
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
| `importspeed check 5000 3` (`harness/import-rust`) | 16,075 files, 0 not as the core |
| broken copies | 27 of 27 caught |

clang `97b2ba5c…8fa9f3`, built-in `61a2c8d7…79b7e` (sha256, first and last digits). `sync-sjson.sh --check` is clean.

## The apps' runners
- No test compares with the apps now: the core differs from them on purpose. `src/bin/apps.rs` counts it. Kotlin at `0b6c407f`, run here: 184 of 1,075 kept cases, 537 of 5,000 random, 13 casing, 3,510 hosts. **Swift not run: it needs a Mac.**
- `harness/import-rust` compiles. `importways` (four ways) was **not run**: its script builds Mac libraries.
- Removed tests, by name: `vectors_are_the_references`, `all_three_on_the_vectors`, `all_three_on_random_cases`, `all_three_on_every_character` (Kotlin, Swift and the port held to one
  another). Their successors have the core as the reference.
- Removed too: `broken.py` (now `broken.txt`) and `witness.rs` (now `apps.rs`).

## Beside the port
`bindgen/check-vectors.sh` got `vb_password_import_new_login=-1` beside the other three, in the commit after `list_model`'s.

## OWNER
- Known and kept: a NUL inside a username or password can make two logins look the same to an import. An app exchange never says that no row has a password, a file does.

## Run again by the lead
Seed 77, `VB_DIFF_CASES=20000`: all 11 tests on both back ends, 0 mismatches, 0 traps.

## Wipes, added later
Lines are the Rust's `password_import.rs` at 3f6bfc16. The Rust wipes by dropping. **Blood has no drop**, so each type has a `wipe`, called on every path, the errors too; what a function gives back, its caller wipes. A text that may be a secret is made by `text.own`, in a block of its own: a short text otherwise lies inside the value, and a list that grows leaves it behind.

| the Rust wipes | in the port | |
|---|---|---|
| 338 the file, on every return (345, 349, 353, 374 too) | `read`: the copy it reads, and the text taken apart | new |
| 86 to 175 a field is a part of the file, never a copy | `Table`, the same; the rows given back are copies: `ImportRow.wipe`, by the caller | new |
| 214 `named`: no copy of a header's cell | `text.named`; `is_otpauth` too (443) | new |
| 357, 484 notes as `Text` | one block with room for all that comes, so it never grows; wiped with its row or login | new |
| 404 `Key`'s drop: known (517), repeated (519), both sets at the end, `not_in` (396) | `key`'s caller, `is_new`, `wipe_keys`, `not_in` | new |
| 418 to 437 the key as `Text`, the username's letters straight into it | `key`, `text.push_lower` | new |
| 431 the code's key in one form | the caller's: it gives the secret so | not here |
| 549 a planned login, when known or repeated, and with the plan (57) | `Login.wipe`, `NewEntry.wipe`, `ImportPlan.wipe` | new |
| 572 a new login | `NewLogin.wipe`, in the seam | new |
| `sites.rs` 223 the address | `sites.clean` | was there; its `lower` left a copy, gone |
| vulti-ffi's `Wiped`: arguments and answers | the seam: what it read, also of a frame it refuses, and each answer's one block | new, but for `new_login`'s site |

**Memory test** (`tests/wipe.rs`): the secret in every text, 26 cases, 16 and 40 letters, a planted copy found first. Old port: 50 of 52 left it. Now **0, and 0 on the stack.** `residue.c` on a library built `--dirty`: 1 / 2 / 0 before; now 0 after the end, after an error, after a wipe. While a plan lives it shows 2, which is one login of 32 letters counted by 16s.

**Runs after it.** `blood test` 25. Seeds 21 and 22, `VB_DIFF_CASES=40000`: 291,829 and 292,583 on each back end, 0 mismatches, 0 traps. Broken copies 51, all caught; 24 of them leave a wipe out. They were run in parts, those I corrected again by themselves. Vectors, seam, copies and `Cargo.lock` unchanged. clang `8645f9ab…fe9aef`, built-in `554eb55b…ec9292`.

**What cannot be done:** wiping when a call traps; registers and the stack (0 were found there, none is promised). A host's `root` is not wiped; the Rust does not wipe a site either.

**For the coordinator, by reading:** `planned` in `mac/blood-ffi/imports.blood` keeps `asked.codes` and `answers[..].secrets` unwiped. They hold one-time-code keys, which `residue.c` does not look for. `Ask.wipe` and `Answer.wipe` are there for it.

## The wipes, run again by the lead

Seed 80, `VB_DIFF_CASES=20000`, both back ends: every test, the memory test with them, 0 mismatches, 0 traps.
