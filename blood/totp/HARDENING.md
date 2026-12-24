# totp, hardened

The Rust is fixed on Vulti's branch `harden-totp` (from 336499a, last commit
`00854aa8cf9506422c4b1fafb0d4f814b979b799`, which `harness-totp` is pinned
to); the Blood here does the same. "Fails before" is measured: each test was
run on the code of the commit before its own.

## The issues

Test names are of `totp.rs`'s test module; `totp_tests.blood` has the same
ones in words. K is `GEZDGNBVGY3TQOJQ`, L is `otpauth://totp/x?secret=K`.

| # | What was wrong | Showed it | Rule now | Commit | Test (fails before) | What is stored already, and older devices |
|---|---|---|---|---|---|---|
| 1 | A link for another algorithm became SHA-1, other digits the nearest of 6 to 8, a bad period 30: every code wrong, nothing said | `L&algorithm=SHA3`, `&digits=9`, `&period=0` | Refused, `Error::CodeNotSupported` (new). Missing or empty is the usual value. `SHA-256` is SHA-256 (it became SHA-1) | b655b0a | `a_link_for_a_code_vulti_does_not_make_is_refused` | Unchanged, below |
| 2 | A link with its secret, digits, period or algorithm twice: the last one won | `L&secret=JBSWY3DPEHPK3PXP` | Refused, `BadOtpauth`. `issuer` twice: still the last | ec2f09f | `a_link_that_gives_its_key_twice_is_refused` | Nothing stored is affected |
| 3 | A setup key cut short or mistyped at its end was saved; the loose bits were dropped | `MZX`, `MZ`, K + `G` | Refused on entry, `BadOtpauth`: a length no base32 has (1, 3 or 6 past a multiple of 8), or bits left over that are not zero. One function, `canonical_secret` | a3e7365 | `a_setup_key_with_letters_missing_is_refused` | Stored ones are decoded as before and give the same codes |
| 4 | One key was stored as many texts, so two entries of it compared as different | `gezd gnbv gy3t qojq=` | New saves: upper case, no white space, no padding. `issuer=` is trimmed, and blank is none | 3eae6e0 | `one_key_is_stored_one_way_however_it_came_in` | Not rewritten on reading: merge compares the text, so a device that rewrote would differ from one that did not. The new form is one that older versions read |
| 5 | The decoded key, its text, the pieces' bytes and the hash's output were left in freed memory | any code | Wiped, below | 6dd57ab | `tests/totp_wipe.rs`; here `harness-totp/tests/wipe.rs` | No change |
| 6 | `{:?}` of a `Totp` printed the secret | `format!("{t:?}")` | `[hidden]`, the rest as before. `Algorithm`, the file's other type, holds no secret | f75b880 | `debug_does_not_show_the_secret` | No change |
| 7 | The code of a shared login that is with its owner read as a damaged one | `Totp::owner_marker().code_at(59)` | `Error::CodeWithOwner` (new) | 08cd442 | `a_code_that_is_with_its_owner_says_so` | vulti-ffi maps it to the existing `Other`, so what the bindings export is the same. The apps never see a marker: ffi takes it out |
| 8 | A link in capitals was refused | `OTPAUTH://TOTP/x?SECRET=K` | Scheme and host in either case (RFC 3986) | 8ba3434 | `a_link_in_capitals_is_the_same_link` | No change |
| 9 | A card's CVV piece and a code's piece joined to a value that is neither | `join(code.piece_for(1), cvv.piece_for(2))` | Refused, `BadOtpauth` | a851900 | `a_cards_cvv_and_a_code_do_not_join` | Both apps send and read `fixed` with a piece |
| 10 | The spec and `piece_for` said one piece gives nothing away | coefficients are never zero | The sentence is corrected: it gives the length, and one value of 256 that each byte is not | 00854aa | documentation | Pieces must stay equal across versions, so the scheme stays |
| 11 | Blood only: a stored code with half a surrogate pair in a member it does not know was refused, and serde reads it | `"x":"\ud800"` | Checked only in what serde decodes | here | `a lone surrogate counts only where serde decodes`, and vectors | The two sides now agree; the pinned difference is gone |

## A stored code with odd values

- Digits outside 6 to 8 count as the nearest of these, a period of 0 as 30.
  As ever; `a_stored_code_reads_as_it_always_has`.
- An algorithm that is not one of the three does not read. As ever: it was
  never taken for SHA-1 here, only in links.
- A secret with letters or bits left over decodes without them.
- A link that asked for 9 digits or SHA-3 was stored as 8 digits or SHA-1 by
  older versions. Nothing in it says so: only adding the code again mends it.

Checked: 766,607 calls of `code_at`, `piece_for` and `join` on made-up stored
codes, this library against the one of 99e7735. The only difference is issue
7's error, for an empty secret.

## Wiping

Wiped by this module: all it allocates that holds a secret, on success and on
error.

- Rust: `tests/totp_wipe.rs` looks at every block as it is freed. The base32
  crate leaves copies when its buffer grows, so `totp.rs` has its own encode
  and decode, tested against the crate's.
- Blood: `harness-totp/wipe/check.c` scans the process's writable memory after
  each call of the seam. 0 copies; the library of 99e7735 leaves them. It
  found one that reading the code had not: an `if` that yields a slice makes
  a copy. `std.json.Doc` cannot be wiped, so its buffers are written over with
  a blank document (`totp_json.blood`).

The caller wipes: every `Totp` it is given (`Zeroize`; `Totp.zeroize`), every
code, and its own inputs.

Remains:

- `Totp` does not wipe itself when dropped. A type with a `Drop` cannot be
  taken apart, which vulti-ffi's conversion does. It takes a change there
  first, then `ZeroizeOnDrop` here.
- sha1, sha2 and hmac of the 0.10 line leave their state, made from the key,
  on the stack in Rust. The next line of these crates can wipe it.
- The stack is not promised by either language. The scan found nothing there
  in Blood; Rust's stack was not looked at.

## For the owner to decide

Issue 3 refuses keys that some sites hand out: random letters, of a length
base32 does not have. Other authenticators drop the loose bits and work.
Such a key can no longer be added, and an import that ignores the error loses
the code silently. To take them, let `canonical_secret` return the
re-encoded key instead of refusing.
