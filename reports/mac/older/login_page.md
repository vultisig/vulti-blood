# login_page at 3f6bfc16

Old pin `c9d8299b`. Every changed code line of `login_page.rs` (37) was read, and the functions it calls elsewhere.

## What differed

| What | Rust commit | Input that shows it | Rust now | The old port |
|---|---|---|---|---|
| A last number past 32 bits is a number (`sites.rs`, 64 bits, saturating) | `1de676f` | `https://a.0xfffffffff/x` | none | kept |
| `change_password_url`, which `open_url` falls back to, is another function now. **Not in the list of known differences:** it is in `health.rs` | `719958e` | `open_url("1::2:80.")` | `https://[1::2:80]/` | `https://[1::2]:80/` |
| `of_proposal` asks `site_of_login` for the login's own site | `3d73388` | page `https://a.com/x`, login `a.com..` | kept | the caller's answer decides, see below |
| `normalize_host` drops one dot at the end, not all | `21e154a` | `a.com..` | no host | a host |

- The third is a change for the **caller**: it passes `site`, and that is `site_of_login(host)` now, not `normalize_host(host)`. The seam's functions are the same.
- The fourth cannot show through the seam: every caller drops the dots first. It is ported, and only a unit test shows it.

## Mismatches of the old port, new cases

Vectors 33 of 2,811: `normalize` 10, `open` 23. Differential, default size, seed 1: 44 of 5,000: `normalize` 8, `open` 36. `of_proposal` 0 in both: the harness passes the new
`site`. No traps.

## Changed

- `blood/login_page/login_page.blood` (`ends_in_number`, `number`, comments), `quick_host.blood` (one dot), `health_url.blood` (the current `change_password_url`), both test files,
  `HARDENING.md` (the pin).
- `seam/login_page.h`, `bindgen/schema/login_page.toml`: the text on `site`. No signature changed.
- `harness/login_page`: `reference/login_page.rs` copied again, `reference/sites.rs` new (three functions private in Vulti), `lib.rs` (`site_of_login`), `gen.rs` (`changed_case`, every eighth random
  case), `broken.txt` new, `Cargo.toml` (comment).
- `vectors/login_page.tsv`: 2,379 to 2,811. Of the old ones 15 changed, all `of_proposal`, and only the input `site`: a host of numbers is an address or whole now (`127.1` is `127.0.0.1`, `1.2.3.4.5` was `4.5`).
  No old answer changed.

## Runs

| | |
|---|---|
| `blood check`, `blood test` | clean; 20 of 20 |
| Harness tests, both back ends | 10 of 10 in 4 programs, each back end |
| Differential, seeds 1 and 7741, both back ends, default | 5,000 cases a run, 0 mismatches, 0 traps |
| The same, 1,500,000 cases | 0 mismatches, 0 traps |
| Broken copies | 15 of 15. One more, all dots dropped in `quick_host`, passed and was taken out: see the fourth difference |
| `vbgen check` | the same 3 functions |

Libraries, sha256: clang `23b920a6d619a210…`, Blood's own `2642266305c16354…`; the old port `08f6c37afe02d004…`.

**Expected:** `harness/sync/sync-copies.sh --check` now says that `blood/sync/lp_quick_host.blood` and `blood/sync/login_page.blood` are no copies. Not touched: `blood/sync` is frozen.

## Not checked

macOS and arm64. Speed. The generated Swift and Kotlin were not built.

OWNER: nothing.

## Run again by the lead

Seed 78, on both back ends, every test of the harness: 0 mismatches, 0 traps.

## Wipes

`login_page.rs` has none, nor have the functions it calls (`sites::normalize_host`, `site_of_login`, `ends_in_number`, `ipv4`; `health::change_password_url`). So the port lacks none.
It wipes more: its seam wipes its copies of the address given and of the answer (`seam.blood`). Nothing changed, nothing run; the module has no wipe test.
