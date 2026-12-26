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
- `harness-code_import`: the two rules, cases, the test above. `tests/secrets.rs` compares with totp.rs at 3f6bfc16.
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

Seed 79, on both back ends, every test of the harness: 0 mismatches, 0 traps.
