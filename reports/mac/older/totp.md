# totp at 3f6bfc16

2026-12-26, Linux x86-64, Blood 0.0.22. An experiment; nothing ships.

**What differed.** One thing, since the old pin `5c9db35`: a link that names an `encoder` is refused as a code Vulti does not make (Rust `6fa515b`, `a47449b`).
`otpauth://totp/a?secret=MY&encoder=steam` gave an ordinary code of digits, where Steam shows letters. An `encoder` with nothing in it, or white space, changes nothing. The other five changed lines
name the HMAC crate's traits.

**Changed.** `blood/totp/totp.blood` (3 lines), its tests; `harness-totp` (pin, cases, two broken copies); `vectors/totp.txt`, written again: 2,068 to 2,104 cases, 36 new ones for `encoder`,
and the random ones drawn anew because the generator has one more choice.

**The cases reach it.** The old port on them: 14 wrong of the 511 links in the vectors, 2,987 of 300,481 random links.

| Run | Result |
|---|---|
| `blood test` | 40 of 40 |
| vectors, and 5,000,000 random cases, seeds 1 and 2, clang (`20cb36a588e88a71`) | 0 mismatches |
| the same, Blood's own back end (`f97d8f7fc4e0f63b`) | 0 mismatches |
| the harness's memory searches, `wipe` and `escaped` | not rerun; the new line holds no copy of its own |
| broken copies (clang) | 25 of 25 caught |

**Left stale.** `blood/vault/totp_totp.blood` and `blood/sync/v_totp_totp.blood` are copies of this file in frozen ports: their `sync-copies.sh --check` names them now. By reading, neither port calls
`parse_otpauth`.
