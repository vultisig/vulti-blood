# totp at 3f6bfc16

2026-12-26, Linux x86-64, Blood 0.0.22. An experiment; nothing ships.

**What differed.** One thing, since the old pin `5c9db35`: a link that names an `encoder` is refused as a code Vulti does not make (Rust `6fa515b`, `a47449b`).
`otpauth://totp/a?secret=MY&encoder=steam` gave an ordinary code of digits, where Steam shows letters. An `encoder` with nothing in it, or white space, changes nothing. The other five changed lines
name the HMAC crate's traits.

**Changed.** `blood/totp/totp.blood` (3 lines), its tests; `harness/totp` (pin, cases, two broken copies); `vectors/totp.txt`, written again: 2,068 to 2,104 cases, 36 new ones for `encoder`,
and the random ones drawn anew because the generator has one more choice.

**The cases reach it.** The old port on them: 14 wrong of the 511 links in the vectors, 2,987 of 300,481 random links.

| Run | Result |
|---|---|
| `blood test` | 40 of 40 |
| vectors, and 5,000,000 random cases, seeds 1 and 2, clang (`20cb36a588e88a71`) | 0 mismatches |
| the same, Blood's own back end (`f97d8f7fc4e0f63b`) | 0 mismatches |
| the harness's memory searches, `wipe` and `escaped` | rerun on the new port: passed, 0 copies left |
| broken copies (clang) | 25 of 25 caught |

**Left stale.** `blood/vault/totp_totp.blood` and `blood/sync/v_totp_totp.blood` are copies of this file in frozen ports: their `sync-copies.sh --check` names them now. By reading, neither port calls
`parse_otpauth`.

## Wipes

Every wipe in `totp.rs`, read from top to bottom, and the port's (`totp.blood`). **One was missing, and two copies the Rust does not make were left.**

| Rust line | What | The port |
|---|---|---|
| 97-101 | `Totp::zeroize`: secret, issuer, account | `Totp.zeroize`, the same three |
| 191, 406, 413 | the decoded key, in `code_at`; refused half-way too | `defer` in `code_at`; `errdefer` in `decode_letters`; `decode_plain` where it gives up |
| 197 | a fixed value that is not UTF-8 | the same `defer` |
| 205, 314, 315 | the hash's output, and the copy of it | one array, `defer` in `code_at`; `coefficients` |
| 229-231, 322 | `piece_for`: secret, coefficients, piece | `defer` for each (the piece takes the coefficients' place) |
| 254, 260 | `join`: both pieces, and the secret, also when the second is refused | `defer` for each (the secret takes the first one's place) |
| 392 | the key in `canonical_secret` | `defer` |
| 458 | **the link's label** | **missing; added** |
| 464, 473, 483 | the link's secret, and each value | `defer` for both. A short one lay in the value itself and was moved: it is in its own block now |
| 548, 551 | what is read from `%XX`, and its bytes when not UTF-8 | same block; wiped where a new text is made |

- **Two copies of the port's own:** `rest[..].clone()` copies the link's parameters twice, and one was never wiped: the whole secret stayed after some refused links. And short texts, above.
- **Not wiped in the Rust, so not here:** a parameter's name, the issuer and account of a refused link, the copy `algorithm` is compared in.

**The old port on the new cases** (`harness/totp/wipe/check.c`, 7 more): 4 leave a copy, on either back end: the secret in the label, the same not UTF-8, the secret given twice, a link refused at its last
value. On Blood's own back end a secret of 16 letters was on the stack as well (2 places). The new port: 0, stack too.

| Run | Result |
|---|---|
| `blood test` | 40 of 40 |
| all harness tests, clang (`b39b95150bd62508`) and Blood's own (`87b63926269f75b6`) | 9 of 9 each |
| 2,000,000 random cases of each kind, seeds 1 and 2, both | 0 mismatches |
| broken copies | 31 of 31, 6 of them new. The full run caught 30; its case was mended and the six new ones run again |

**The copies in `blood/vault/totp_totp.blood` and `blood/sync/v_totp_totp.blood` have the old text.** By reading, neither calls `parse_otpauth`, where all of this is.

Run again by the lead with seed 82, 500,000 random links, both back ends: every test exits 0.
