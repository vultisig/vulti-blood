# The whole of sites.rs in Blood

EXPERIMENT, 2026-12-25, Linux x86-64. Nothing here ships.

**Can the site rules be a package? Yes: `blood/sites`.** It has all of
`vulti_core::sites` (3f6bfc1, 357 lines), held against the Rust directly: 0
mismatches. Before, only what `quick.rs` calls was ported.

**State:** at or under 1.00 but `trim` of text that is not ASCII (1.2, two nanoseconds).

## For who wants to use it

| File | What |
|---|---|
| `sites.blood`, namespace `sites` | `is_space`, `trim`, `lower`, `fold`, `clean`, `typed_host`, `lookup`, `without_www`, `to_store`, `Labels`, `labels`, `key`, `query`, `from_text` |
| `rules.blood`, `sites.rules` | COPY of `blood/quick/sites.blood`, still the source: `normalize_host`, `released_site`, `site_of_login`, `site_name`, `ends_in_number`, `SHARED_HOSTING`, `clean_alt_hosts`, `check_rp_id` |
| `text.blood`, `casing.blood`, `sites.text` | COPIES of `blood/quick`'s: `str::to_lowercase`, which `query` needs for a sigma that ends a word |
| `seam.blood`, `sites_tests.blood` | the harness's one C function; 3 tests |

Blood takes no path out of a package, so a user copies the first three rows' files with the
namespace changed, as `blood/sites/sync.sh` does (`--check` says when they are
stale). Who already has a copy of quick's `sites.blood` (actlog, vault, passkey, sync)
adds only `sites.blood` and the two text files.

The Public Suffix List is **not** ported: it is the service `sites.rules.Psl`, one
function, `psl::domain_str`, which the caller provides. The Rust's `in_place_of` and
`lower_chars` have no name here; what they are for, a text that never moves, is
`lowered`, and `clean` wipes it.

## Speed against Rust

`harness-siterules/bench.sh`: nanoseconds a text, median (fastest) of 61 runs, both
sides in turn and each in its own loop, the Rust with LTO; 4-core Xeon 2.10 GHz, a
shared machine, load about 1. Both ask the same `psl` crate, Blood through C.

| Function, texts | Rust | Blood | ratio | with clang |
|---|---|---|---|---|
| normalize_host, hosts | 116 (113) | 78 (74) | 0.67 (0.66) | 0.65 (0.64) |
| released_site, hosts | 96 (93) | 70 (67) | 0.73 (0.72) | 0.67 (0.67) |
| site_of_login, hosts | 123 (121) | 80 (78) | 0.65 (0.64) | 0.64 (0.63) |
| trim, hosts | 6 (6) | 4 (4) | 0.69 (0.73) | 0.64 (0.58) |
| lower, hosts | 15 (14) | 13 (12) | 0.90 (0.83) | 0.86 (0.76) |
| fold, hosts | 15 (15) | 14 (12) | 0.90 (0.82) | 0.85 (0.77) |
| clean, hosts | 86 (81) | 47 (45) | 0.54 (0.56) | 0.54 (0.54) |
| without_www, hosts | 43 (42) | 30 (29) | 0.70 (0.68) | 0.71 (0.69) |
| to_store, hosts | 144 (140) | 83 (80) | 0.57 (0.57) | 0.54 (0.53) |
| key, hosts | 136 (134) | 95 (92) | 0.70 (0.68) | 0.68 (0.66) |
| labels, hosts | 170 (165) | 137 (132) | 0.81 (0.80) | 0.80 (0.79) |
| query, hosts | 227 (223) | 135 (131) | 0.60 (0.59) | 0.55 (0.55) |
| trim, addresses | 7 (6) | 6 (6) | 0.85 (0.86) | 0.80 (0.79) |
| lower, addresses | 17 (17) | 16 (15) | 0.96 (0.93) | 0.99 (0.94) |
| clean, addresses | 108 (102) | 58 (55) | 0.53 (0.54) | 0.52 (0.52) |
| typed_host, addresses | 256 (247) | 153 (144) | 0.60 (0.58) | 0.55 (0.55) |
| lookup, addresses | 249 (241) | 149 (143) | 0.60 (0.59) | 0.55 (0.54) |
| to_store, addresses | 176 (171) | 97 (93) | 0.55 (0.55) | 0.53 (0.52) |
| query, addresses | 263 (257) | 158 (153) | 0.60 (0.59) | 0.56 (0.55) |
| trim, not ASCII | 8 (8) | 10 (10) | 1.21 (1.22) | 1.11 (1.13) |
| lower, not ASCII | 202 (199) | 98 (91) | 0.49 (0.46) | 0.52 (0.49) |
| fold, not ASCII | 125 (122) | 96 (89) | 0.77 (0.73) | 0.85 (0.83) |
| clean, not ASCII | 249 (218) | 125 (108) | 0.50 (0.50) | 0.51 (0.50) |
| typed_host, not ASCII | 279 (269) | 165 (157) | 0.59 (0.58) | 0.57 (0.55) |
| labels, not ASCII | 385 (380) | 282 (270) | 0.73 (0.71) | 0.78 (0.77) |
| query, not ASCII | 221 (216) | 149 (146) | 0.68 (0.67) | 0.67 (0.66) |
| query, names typed | 24 (23) | 22 (21) | 0.90 (0.89) | 0.88 (0.87) |
| from_text, shared text | 189 (184) | 109 (104) | 0.58 (0.57) | 0.56 (0.55) |

Before the last changes `lower` was 1.5 to 1.7, `fold` 1.2 to 1.7, `query` of a name 1.2
and `trim` of text that is not ASCII 1.8.

## Checks

- `harness-siterules`, all 18 functions through one seam. `ends_in_number`, `ipv4` and
  `site_name`, which the core keeps private, are of the same file built into the
  harness; each random text also checks that that file and the core agree.
  - Random texts (addresses, hosts, shared text, words, damaged ones; the generator
    is harness-sites'), 2,000,000 with each of seeds 1 and 20261225: 36,000,000
    comparisons each, 0 mismatches.
  - Every character there is, alone and in two places, and those under U+3000 in four
    more: 17,565,696, 0. By hand: 1,386, 0.
  - Built by clang, 300,000 texts of seed 1 and the rest: 0.
- 20 broken copies (`broken.py`), all caught, and the control passes. A 21st was no
  break and is not in the list: that a port needs a host with one colon only is said
  twice, in the Rust too.
- A name and a password before an `@`: no piece of eight bytes on the stack or
  elsewhere after `clean`, `typed_host`, `lookup`, `to_store`, `query` and
  `from_text`; without the wipe the test fails. An address with a backslash or two
  `@` can give part of them back as its answer, as in Rust. Registers were not looked at.
- `clean_alt_hosts` and `check_rp_id` are not of sites.rs: reports/crypto/quick.md.

Not checked: constant time (nothing here handles a key), and a Mac.
