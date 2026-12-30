# code_import at 3f6bfc16

2026-12-26, Linux x86-64, Blood 0.0.22. An experiment; nothing ships.

**What differed.** Not the port: what its caller must give it. `plan` takes the sites of the logins and of the codes' issuers as input ("roots"), since they need the Public Suffix List. In the Rust these are now two rules (`3d73388`):
`sites::site_of_login` for a login's stored host, which drops every dot at its end, and `sites::normalize_host` for an issuer, which drops one. And the rule itself changed since the old pin `6fa515bb` (`21e154a` dots, `5d83c99`
numbers as IPv4 addresses, `f6c5906` shared hosting). What `plan` does with a root did not change, nor did the rest of the module.

**An input that shows it:** a login stored for `bank.com..` and a code of `bank.com`. By `normalize_host` for both, the code gets a new login; the Rust puts it on that one.

**The cases reach it.** Blood with other rules for the roots, against the Rust (`other_rules_for_the_roots_give_other_answers`, which stays as a test):

| Roots worked out by | 21 fixed vaults | 833 random |
|---|---|---|
| `normalize_host` for logins too, as the harness did | 5 wrong | 116 wrong |
| the rule of `6fa515bb` for both | 8 wrong | 493 wrong |
| the two rules of now | 0 | 0 |

**Changed.**
- `seam/code_import.h`, and comments in the port: which rule for which root. The layout is the same, so `bindgen/schema/code_import.toml` is too (`vbgen check`: the same 3 functions).
- `harness/code_import`: the two rules, cases, the test above. `tests/secrets.rs` compares with totp.rs at 3f6bfc16.
- `vectors/code_import.jsonl`: 1,392 to 1,616 cases. None of the old ones changed.
- `code_import.blood`: the loop bodies of `read_aegis` and `read_two_fas` are functions of their own (`reports/fork/upstream-0.0.23/code_import-borrow.patch`, from origin/main): Blood 0.0.23 refuses them as they were. Read: the
  same steps in the same order, each code's texts wiped at the end of its turn as before. **Not tried with 0.0.23**, which is not here. Before this the library was byte for byte the old one.

All runs below are with that change.

| Run | Result |
|---|---|
| `blood check`, `blood test` | ok, 22 of 22 |
| all harness tests, both back ends (memory searches among them) | pass |
| differential, 5,000 (seed 1) and 1,000,000 cases (seeds 1, 20261226), clang `b3b0e8c1e1c39d6b` | 0 mismatches |
| the same, Blood's own back end `68dc0e2e10ff5ca4` | 0 mismatches |
| 1,000,000 secrets kept as totp.rs keeps them, both | 0 differences |
| every character in lower case, 695,040 cases, both | 0 mismatches |
| broken copies (clang) | 19 of 19 caught |

Two broken copies were missed at first (`wide-letters-are-capitals`, `plain-json-writes-a-quote`); three cases were added for them.

**Not checked.** Whoever calls `plan` in an app: no caller outside the harness and bindgen's tests was found. No timing. **OWNER:** nothing.

## Run again by the lead

Seed 81, both back ends, on libraries built from a clean checkout of main at 861bf4ff, judged by each program's exit code: every test program of the harness passes. (A first rerun with seed 79 was
read from output that was cut short, and is no evidence.)
## Wipes, added later

Lines are the Rust's `code_import.rs` at 3f6bfc16. The Rust wipes by dropping; Blood has no drop, so each is called. **The port left secrets behind in 19 of 44 cases of the new memory test.**

| The Rust wipes | In the port | |
|---|---|---|
| 104 `Codes`: the secrets, then the lists emptied | `Codes.zeroize` | was there |
| 133 a code past the most a file may have | `Codes.add` | was there |
| 165 a repeated code | `Codes.drop_repeats` | was there. But a short secret lay in the list itself: one that stays and moves up, or a list that grows, left a copy. Secrets are in blocks of their own now (`text.of_bytes`) |
| 313, 316 a name and the secret in small letters | `shown` | was there |
| 337 the secret as it is made | `canonical_secret` | was there |
| 359 a transfer code's secret as letters | `Said.zeroize` | was there |
| 393, 657 the codes so far, when a link or file is refused | `errdefer` in `parse_migration`, `parse_export` | was there |
| 589 the bytes of the base64, also of a wrong one | `read_migration` | was there |
| 637, 638 every value of a link: the secret and issuer | `read_link` | was there |
| the same: algorithm, digits, period, encoder | `Setting.zeroize`, also of one given twice | **new** |
| the same: the label's issuer, when `issuer=` wins | `label_issuer` in `read_link`, `decode_parameters` | **new** |
| the same: the link's path (the Rust lends it) | a view in `read_link`; it was a copy, by a missing type | **new** |
| 673 the JSON without needless escapes | `parse_export` | was there |
| 717, 787, 831 a JSON text the reader had to copy | it copies all: `Said.zeroize` with the kind and settings, `has`, 2FAS's label | **new**, but for the secret and two names |
| 952, 964 a transfer code in a file; its secrets are taken over | `read_part`: taken, not copied | **new**: it copied |
| 1011 an issuer another one replaces | `read_link` | was there |
| 1129, 1147 the codes `plan` compares | `plan`, `place` | was there |

The seam is not in the Rust: a list of codes refused half-way was left there, and is wiped now. The kind and the algorithm are compared where they lie, as in the Rust; the port made a copy.

**The test,** `harness/code_import/tests/wipe_all.rs` with `wipe/all.c`: 22 cases, secrets of 16 and of 40 letters, in every place an export can have one, 60 codes in most, refused calls among them. It finds a copy planted on purpose. The port before: 19 of 44 left something off the stack, on both back ends. Now 0 on both. The older `wipe.rs` saw none of it: it has one code at a time and 32 letters.

**Runs, on the port with the wipes** (clang `a51a8be0a53b0e7f`, Blood's own back end `00f28536f7c3cb65`): all harness tests and 1,000,000 cases for each of seeds 1 and 20261226, both back ends, 0 mismatches; every character in lower case, 695,040, clang only; `blood test` 22 of 22; broken copies 28 of 28, 9 of them for wipes. The hashes in the table further up are the port's before this.

One more broken copy, names and settings as short texts in the value itself, changed nothing that is off the stack, and was left out.

**Left:** copies on the stack, 0 or 1 of 44 cases.
