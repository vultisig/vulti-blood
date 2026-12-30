# totp, hardened

The Rust is fixed on Vulti's branch `harden-totp` (from 336499a, last commit
`5c9db3517de212527bc3c5ffb2d1bc200d0f8ede`, which `harness/totp` is pinned
to); the Blood here does the same. "Fails before" is measured: each test was
run on the code of the commit before its own.

## The issues

Test names are of `totp.rs`'s test module; `totp_tests.blood` has the same
ones in words. K is `GEZDGNBVGY3TQOJQ`, L is `otpauth://totp/x?secret=K`.

| # | What was wrong | Showed it | Rule now | Commit | Test (fails before) | What is stored already, and older devices |
|---|---|---|---|---|---|---|
| 1 | A link for another algorithm became SHA-1, other digits the nearest of 6 to 8, a bad period 30: every code wrong, nothing said | `L&algorithm=SHA3`, `&digits=9`, `&period=0` | Refused, `Error::CodeNotSupported` (new). Missing or empty is the usual value. `SHA-256` is SHA-256 (it became SHA-1) | b655b0a | `a_link_for_a_code_vulti_does_not_make_is_refused` | Unchanged, below |
| 2 | A link with its secret, digits, period or algorithm twice: the last one won | `L&secret=JBSWY3DPEHPK3PXP` | Refused, `BadOtpauth`. `issuer` twice: still the last | ec2f09f | `a_link_that_gives_its_key_twice_is_refused` | Nothing stored is affected |
| 3 | A setup key of an odd length was stored with the letters that count for nothing, and one with dashes was refused | `MZX`, K + `G`, `GEZD-GNBV` | Taken as Google Authenticator takes it, below. (a3e7365 refused odd lengths; 31341e3 replaced that) | a3e7365, 31341e3 | `a_setup_key_of_any_length_gives_google_authenticators_codes`, `dashes_and_typed_look_alikes_are_as_in_google_authenticator` | Stored ones are decoded as before; the same key added now gives the same codes |
| 4 | One key was stored as many texts, so two entries of it compared as different | `gezd gnbv gy3t qojq=` | New saves: upper case, no white space, no padding. | 3eae6e0 | `one_key_is_stored_one_way_however_it_came_in` | Not rewritten on reading: merge compares the text, so a device that rewrote would differ from one that did not. The new form is one that older versions read |
| 5 | The decoded key, its text, the pieces' bytes and the hash's output were left in freed memory | any code | Wiped, below | 6dd57ab | `tests/totp_wipe.rs`; here `harness/totp/tests/wipe.rs` | No change |
| 6 | `{:?}` of a `Totp` printed the secret | `format!("{t:?}")` | `[hidden]`, the rest as before. `Algorithm`, the file's other type, holds no secret | f75b880 | `debug_does_not_show_the_secret` | No change |
| 7 | The code of a shared login that is with its owner read as a damaged one | `Totp::owner_marker().code_at(59)` | `Error::CodeWithOwner` (new) | 08cd442 | `a_code_that_is_with_its_owner_says_so` | vulti-ffi maps it to the existing `Other`, so what the bindings export is the same. The apps never see a marker: ffi takes it out |
| 8 | A link in capitals was refused | `OTPAUTH://TOTP/x?SECRET=K` | Scheme and host in either case (RFC 3986) | 8ba3434 | `a_link_in_capitals_is_the_same_link` | No change |
| 9 | A card's CVV piece and a code's piece joined to a value that is neither | `join(code.piece_for(1), cvv.piece_for(2))` | Refused, `BadOtpauth` | a851900 | `a_cards_cvv_and_a_code_do_not_join` | Both apps send and read `fixed` with a piece |
| 10 | The spec and `piece_for` said one piece gives nothing away | coefficients are never zero | The sentence is corrected: it gives the length, and one value of 256 that each byte is not | 00854aa | documentation | Pieces must stay equal across versions, so the scheme stays |
| 11 | Blood only: a stored code with half a surrogate pair in a member it does not know was refused, and serde reads it | `"x":"\ud800"` | Checked only in what serde decodes | here | `a lone surrogate counts only where serde decodes`, and vectors | The two sides now agree; the pinned difference is gone |
| 12 | The issuer of an exported code lost the white space around it (from 3eae6e0, never released) | issuer `" "`, exported and read | `issuer=` is taken exactly as it is, below | 5c9db35 | `an_exported_link_reads_back_with_its_names` | As in every released version |

## A stored code with odd values

- Digits outside 6 to 8 count as the nearest of these, a period of 0 as 30.
  As ever; `a_stored_code_reads_as_it_always_has`.
- An algorithm that is not one of the three does not read. As ever: it was
  never taken for SHA-1 here, only in links.
- A secret with letters or bits left over decodes without them. One with a dash
  does not read: no version stored any.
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
- Blood: `harness/totp/wipe/check.c` scans the process's writable memory after
  each call of the seam. 0 copies; the library of 99e7735 leaves them. It
  found one that reading the code had not: an `if` that yields a slice makes
  a copy. The JSON is read by `sjson.blood`, which holds no text;
  `std.json.Doc`, used before, cannot be wiped, and its buffers had to be
  written over with a blank document. `tests/escaped.rs`: 0 copies.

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

## Setup keys, as other authenticators take them

Read in their open sources on 2026-12-24:

| | Odd lengths (1, 3, 6 past a multiple of 8) | Bits left over | Dashes, spaces | 0, 1, 8 | Least length |
|---|---|---|---|---|---|
| Google Authenticator, Android (`Base32String`, `EnterKeyActivity`, `AccountDb`) | taken, floor(5n/8) bytes | dropped | passed over | typed: 0 is O, 1 is I, 8 refused; link: refused | typed: 10 bytes; link: none seen |
| Aegis (`GoogleAuthInfo`, `Base32`, Guava's `BaseEncoding`) | refused | dropped | passed over | refused | not empty |
| otpauth, JavaScript (`base32.js`) | taken, floor(5n/8) bytes | dropped | spaces only | refused | none in the decoder |
| Vulti | taken, floor(5n/8) bytes | dropped | passed over | as Google Authenticator | one byte |

FreeOTP reads base32 with Apache Commons Codec, which by its source makes one
byte more of a length 1 past a multiple of 8: its codes for such a key would
differ from Google Authenticator's, and so from Vulti's.

- What is stored is the key written again from its bytes, so every app reads
  it, Aegis too.
- The least is one byte (two letters). Google Authenticator's 10 bytes hold
  only for typing, and Aegis takes shorter ones, so any more would refuse a
  key that works elsewhere.
- Checked: 200,000 random keys, typed and in links, against a Python version
  of Google Authenticator's decoder and HMAC-SHA-1: 0 differences.

**A mistyped key** is no longer caught by its length. What protects the user is
the first code: a site asks for one before it turns two-factor on, and it does
not match. A key that is imported has no such step; it works as it did in the
app it came from. Letters base32 does not have are still refused.

## Names in a link

The first colon of the label parts issuer and account, `:` or `%3A`: the Key
URI format allows either, and a colon in neither name. So a parser cannot tell
which colon was meant, and the writer has to say: csv.rs (harden-csv, 4c4db3a)
writes an issuer's colon as a space in the label and as it is in `issuer=`,
which wins.

- That writer and this parser give back every issuer, and every account with
  no white space around it: 609,961 pairs in the test.
- An account loses the white space around it. The format has spaces after the
  colon that are not part of the name, so `Shop:%20bob` is `bob` from any app.
  No account Vulti saves has any: typing, links and code import trim it. To
  keep it would take a parameter of our own in the writer.
- Links of other apps read as they always did: 200,000 random labels against
  the library of 99e7735, 0 differences.

## The hash crates, not moved

Vulti's sha1 0.10.7 and sha2 0.10.9 do not use the processor's SHA
instructions on ARM. Moving needs two crates that are not in the local cargo
cache: **sha1 0.11.0 and hkdf 0.13.0** (sha2 0.11.3, hmac 0.13.0 and digest
0.11.3 are there). The `asm` feature of the present line needs sha2-asm 0.6,
not there either, and does nothing for SHA-1 on ARM. So nothing is changed.
Measured apart from Vulti: HMAC-SHA-256 of 8 bytes takes 684 ns with the
present line and 110 ns with sha2 0.11.3 and hmac 0.13.0.
