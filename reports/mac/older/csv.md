# csv at 3f6bfc16

2026-12-26, Linux x86-64, Blood 0.0.22. An experiment; nothing ships.

**"Wipes and visibility only" was wrong.** That holds for csv.rs (`Text` is `pub(crate)` with `with_capacity`, `take`, `as_str`: Rust `de09b74`, read line by line). But the export writes a login's page as login_page.rs's
`open_url` gives it, and the port has its own copy. That changed since the old pin `3a7e3be2`:

| Rule now | Rust | Stored page | Old port wrote | Rust |
|---|---|---|---|---|
| a host whose last label is a number is an IPv4 address or none | `f9a8c7e` | `https://01.2.3.4/` | as stored | `https://1.2.3.4/` |
| | | `https://256.1.1.1/` | as stored | the site instead |
| an IPv6 address stands in brackets, an IPv4 one does not | `f9a8c7e` | `https://::1:80/` | as stored | `https://[::1]:80/` |
| without a scheme, an `@` is a mail address | `8f2968d` | `mailto:jo@example.com` | `https://example.com/` | the site instead |
| a stored page may have 2,056 bytes, not 2,048 | `28acbab` | | the site | the page |

**The cases reach it.** The old port on them: 187 of 1,024 vectors, 4,268 of 5,000 exports of the new test `login_pages`, 277 of 5,000 of the older random cases, 14 of 5,000 damaged ones.

**Changed.** `blood/csv/login_page.blood` and `quick.blood` (`url_host`; the number rules from `blood/sites/rules.blood`), their tests, HARDENING.md's note on `mailto:`. `harness-csv`: cases, `broken.txt` (new).
`vectors/csv.jsonl`: 760 to 1,024 cases; of the old ones 15 changed, each in the URL column alone and each by a row above (all looked at).

| Run | Result |
|---|---|
| `blood check`, `blood test` | ok, 19 of 19 |
| all harness tests, both back ends (memory searches among them) | pass |
| differential, 5,000 (seed 1) and 60,000 cases (seeds 1, 20261226), clang `f0bc678f0544ee9d` | 0 mismatches |
| the same, Blood's own back end `402959da4c7fccd1` | 0 mismatches |
| broken copies (clang) | 17 of 17 caught |

One broken copy (`five-numbers`) was missed at first because it changed nothing; it was replaced.

**Not checked.** No timing. The parts of login_page.rs for addresses a user gives (`kept_path`, `page_name`) are not in this port: the export reads stored pages only. **OWNER:** nothing.

## Run again by the lead

Seed 81, both back ends, on libraries built from a clean checkout of main at 861bf4ff, judged by each program's exit code: every test program of the harness passes. (A first rerun with seed 79 was
read from output that was cut short, and is no evidence.)
## Wipes, added later

Lines are the Rust's `csv.rs` at 3f6bfc16. **None is missing**, read line by line; nothing was changed.

| The Rust wipes | In the port | |
|---|---|---|
| 29 the finished text, when it is dropped | the seam, also when the caller's room is too small | there |
| 61, 80 the text so far, when it grows | `Text.push` | there |
| 70, 226 the text taken out for the next owner | `logins_csv` moves it | there |
| 248 the login page of a row | `export_logins` | there |

login_page.rs's `open_url`, which csv.rs calls, wipes nothing. The port wipes what it makes there (the host, path and query). The entries are the caller's; the seam wipes its own.

Run: `wipe.rs` and `escaped.rs`, both back ends, 0 copies left. They have a secret in the password, the notes and the login page.
