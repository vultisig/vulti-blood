# merge at 3f6bfc16

2026-12-26, Linux x86-64, Blood 0.0.22. An experiment; nothing ships.

**"Wipes and visibility only" was wrong.** That holds for merge.rs (`is_app_record` became `pub(crate)`, Rust `5e81b86`). But `combine` cleans the alternate sites with vault.rs's `clean_alt_hosts`, and the port has its
own copy of that and of `normalize_host` (`quick.blood`). Those changed since the old pin `f20e784a`:

| Rule now | Rust | Input | Old port | Rust |
|---|---|---|---|---|
| one dot at the end is dropped; more is no host | `21e154a` | alternate `foo.org...` | `foo.org` | left out |
| the login's own host loses every dot | `3d73388` | host `bank.com..` | the same | the same |
| a last label that is a number is an IPv4 address, or kept whole | `5d83c99` | alternate `1.2.3` | `2.3` | `1.2.0.3` |
| under 12 shared hosting domains each customer is a site | `f6c5906` | alternate `acme.okta.com` | `okta.com` | `acme.okta.com` |

In rows three and four the old port gave what the caller's list said: a caller that passes today's `normalize_host` was right already, one that passes the list's own answer was not.

**The cases reach it.** The old port on them: 224 of the 394 `combine` vectors wrong, and 946 of 1,666 random ones (seed 1, 5,000 cases). All other operations 0.

**Changed.**
- `blood/merge/quick.blood`: the rules, from `blood/sites/rules.blood`; `merge.blood` is untouched. The new functions stand above "IP addresses", so the frozen copy in blood/passkey is still the same.
- `seam/merge.h`: words only. A domain may be what the public suffix list says or what `normalize_host` gives; both are tested. Names that end in a number need not be there.
- `harness/merge`: gives the list's own answers (the crate psl), cases, 9 broken copies; `Item` built field by field (it has a `Drop` now).
- `vectors/merge.jsonl`: 1,000 to 1,212 cases. Of the old ones 53 changed by the reference alone. In the 30 whose answer changed, only `alt_hosts` did: 41 names such as `4.5`, `3.4`, `2.3`, `1.1` became the whole address or
  name, and `foo.org...` went. The rest differ in the domains passed in. More lines changed their domains again when the harness began to give the list's own answers.

| Run | Result |
|---|---|
| `blood check`, `blood test` | ok, 28 of 28 |
| all harness tests, both back ends | pass |
| differential, 5,000 (seed 1) and 60,000 cases (seeds 1, 20261226), clang `15552e4b80997778` | 0 mismatches |
| the same, Blood's own back end `454e9c10ea83b48c` | 0 mismatches |
| broken copies (clang) | 30 of 30 caught |

Each differential also runs the normal form of every entry, long histories, ties, and the two forms of the domains.

**Not checked.** The public suffix list is the harness's, not Blood's. No timing. **OWNER:** nothing.

## Run again by the lead

Seed 81, both back ends, on libraries built from a clean checkout of main at 861bf4ff, judged by each program's exit code: every test program of the harness passes. (A first rerun with seed 79 was
read from output that was cut short, and is no evidence.)
## Wipes, added later

Lines are the Rust's `merge.rs` at 3f6bfc16 unless a file is named. One is missing, in a file that is copied into frozen packages, so nothing was changed.

| The Rust wipes | In the port | |
|---|---|---|
| 69 the password and the notes a newer one replaces; `combine`'s notes | `replace` | there |
| 84 a code's secret | `Entry.wipe_totp` | there |
| passkey.rs 78 a passkey's private key | `Entry.wipe_passkey` | there |
| 91 an item's values | `Entry.wipe_item` | there |
| **item.rs 103, 115 the rest of that item, as it is dropped: kind, title, folder and the names of its fields** | `Entry.wipe_item` leaves them | **missing** |
| 97 a file's key | `Entry.wipe_file` | there |
| 266 the past passwords | `Entry.wipe_history` | there |
| 273 the line a locked Edit adds | `take_newest` | there |

**Missing: `blood/merge/entry.blood`, `wipe_item`.** The file is copied into blood/passkey, quick, actlog and vault, all frozen. The change would be: wipe `kind`, `title`, `folder` and each key there too.

Beside the Rust: `maps` in `merge.blood` copies the names of an item's fields to compare them, and frees the copies; the Rust compares in place. That file is copied too.

`quick.blood`, the only file changed for 3f6bfc16, holds sites and no secret; the Rust wipes nothing there.

Run: `wipe.rs` and `escaped.rs`, both back ends, 0 copies left off the stack. They look at an item's values, not at its title.
