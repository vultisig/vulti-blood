# code_import: hardening

The rule: an import never saves a code that gives wrong numbers. What cannot
be represented exactly is skipped with a reason, and nothing is guessed.

Reference: Vulti branch `harden-code_import`, 6fa515bb662469060908d6390f4b4b7eca37f335.
The tests are in `crates/vulti-core/tests/code_import.rs` and
`code_import_wipe.rs` there. Each was run against the source before its commit
and failed, for `missing_parts` because the field did not exist. The test of 8
was too lax when its fix was committed; 3b61164 makes it fail without.

| # | What was wrong | Input that showed it | Rule now | Commit | Test | Compatibility |
|---|---|---|---|---|---|---|
| 1 | A code with digits outside 6 to 8 was saved with 6 or 8 | `digits=10` saved as 8, `digits=256` as 6 | Skipped, `Unreadable` | c651f77836ac27c07c020a19a54c5955e8fe39d5 | `a_code_of_another_length_is_skipped` | a |
| 2 | A period, digits, type or algorithm that did not read became the usual one | Aegis `"period":60.0` saved as 30; `period=-30` as 30 | A number that is whole is that number, however written (`60`, `60.0`, `6e1`, `"60"`). Missing, null or blank is the usual one. Anything else, and a setting given twice, is skipped | e6f9c53096e51c7870258816893f982cb2035622 | `a_setting_that_does_not_read_is_never_the_usual_one` | a |
| 3 | A Google code of an unknown type, or of none and with a counter, was saved as time-based; so was a link with `encoder=steam` | protobuf `type = 3` | HOTP is `Counter`; Steam and others `OtherKind`; for all four formats | 52b1c2ad3348f94bc2b5d8d8b6b3554fa23c8eaa | `only_time_based_codes_are_taken_for_time_based` | a |
| 4 | An unknown algorithm in a link became SHA-1 | `algorithm=MD5` | `SHA1`, `SHA-1`, `SHA256`, `SHA-256`, `SHA512`, `SHA-512` in any case, or Google's enum; all else skipped, by one function for all formats | 5c8d0614f68e7417d3520e60bd3808d852a86276, 713a8d3d18dd279b526dab441a893134ccd4af32 | `an_algorithm_is_known_by_its_name_or_the_code_is_skipped` | a |
| 5a | One damaged transfer code in a file refused the whole file | a good link and `otpauth-migration://offline?data=!` | Listed as "Google Authenticator", `Unreadable`; the rest imports. A damaged code inside a whole transfer code costs that code only | 9428d9ae11d3979c202e9b4d319d984f10fa8f7f | `damage_costs_the_code_it_is_in_and_no_other` |  |
| 5b | Nothing said that parts of a Google export were missing | a file with part 1 of 3 | `Codes.missing_parts`, over every export in the file. A part outside its own export (4 of 3) is damage. **The apps do not show it yet** | 2c7289da68c4542cbac9f06a8d2346ec47a3930b | `missing_parts_of_a_google_export_are_counted` | new field, not stored |
| 6 | `issuer=` was not trimmed; `OTPAUTH://TOTP/` was skipped as unreadable | `issuer=%20Shop%20` | Scheme, type and parameter names in any case; both issuers trimmed; the parameter wins unless blank, as `parse_otpauth` has it | 5c8d0614f68e7417d3520e60bd3808d852a86276 | `a_link_reads_in_any_case_and_its_names_are_trimmed` |  |
| 7 | What followed the first `=` of the base64 was ignored | `data=CgA=garbage` | Either alphabet, padding right or left out, no stray bits, nothing after; `data=` twice is refused. `+` that became a space still reads | 617e0aeac293515d5025259ae9ae05d569a60621 | `a_transfer_code_is_strict_base64` |  |
| 8 | `plan` worked out each login's site again for every code | 200 codes, 1,000 logins: 71 ms at best; 5,000 and 10,000: 37 s | Once for each login and code: 1.9 ms and 0.18 s | ddf72eb576a055405972f152d1fd4237507b56cc, test 3b61164e541317f54cc7c4b3004c63b9a9cc1904 | `a_large_vault_takes_no_time_to_plan_for` | same answers |
| 9 | No limit on anything but JSON depth | see the timings | 16 MiB (as other files), 5,000 codes, 500,000 JSON values, 1,024 letters of secret, 1,024 bytes of a name, JSON depth 127, varints of 64 bits, field numbers to 2^29-1. A field of the wrong type is damage | 415b5c7cabb413113ef91c0cd6c653252584687f, 9428d9ae11d3979c202e9b4d319d984f10fa8f7f | `a_file_no_app_writes_is_refused_at_once` | larger files were read before; no app writes them |
| 9b | Found here: repeats and codes already in the vault were found by comparing each with each, and repeats did not count to the limit | 5 MB of 5,000 long secrets that differ at the end: 1.1 s | By sorting: 13 to 20 ms. A repeat counts | 6269ed624a5058d159f9044202a1c27f7a92dd89 | `a_repeated_code_counts_towards_the_most_a_file_may_have` |  |
| 10 | Decoded secrets and buffers were freed unwiped; `Debug` printed the secret; a damaged link showed its secret as a name | `otpauth://totp/bob&secret=GEZD...` listed as skipped with that name | All wiped (see below); `Debug` of `Codes` says how many; a name that holds the secret, or `secret=`, is left blank. The reason is an enum and holds no text | 5c8d0614f68e7417d3520e60bd3808d852a86276, 22a7a4698a7c5b06532f8a5165d528dec7d5941a | `nothing_freed_still_holds_a_secret`, `what_is_shown_or_logged_has_no_secret` |  |
| 11 | Some encrypted files read as empty or as no export | 2FAS `"services":[],"servicesEncrypted":["x"]`; Ente Auth's encrypted export | Anything in `servicesEncrypted` but null or blank, and Ente's `encryptedData` with `kdfParams`, is `EncryptedCodeExport`. 2FAS with no list of codes is no export | 2f07ffad3ec0327918700d79c81fd2e9b0878ced | `an_encrypted_export_is_never_an_empty_one` |  |
| 14 | Found here: a secret of an odd length was saved as it came, bits that count for nothing included | `secret=GEZDGNBVGY3TQOJQG` | Taken as Google Authenticator takes it and saved in one form, by `harden-totp`'s rule: what makes no whole byte at the end is dropped, dashes and white space are passed over; no other character, and at least one byte. (eb03cc3 refused odd lengths; 8d68ec6 replaced that.) A stored code with such a secret is the same as its kept form | 8d68ec677da10cc26fd9e1f565886b0f081b8983 | `a_secret_of_any_length_gives_google_authenticators_codes` | b |
| 15 | Found here: a code twice in an export was imported twice | the same line twice | Once, where it was first | 7147a18d309a36bb055ff3d24dbcc256d499f6e2 | `a_code_twice_in_an_export_is_one_code` |  |
| 16 | Found here: a code counted as already in the vault by its secret alone, so one with other settings was silently left out | 6 digits in the vault, 8 in the file | Secret, algorithm, digits and period, each as `code_at` takes them; a piece or a fixed value is no match | ad699a559560370c52f8073b73bedb8998aebf00 | `the_same_secret_with_other_settings_is_another_code` | stored codes are read as before |
| 17 | Found here, in totp.rs: a scanned link with `encoder=steam` was saved as an ordinary code | `otpauth://totp/Steam:bob?secret=..&encoder=steam`, also at `harden-totp`'s 5c9db35 | `parse_otpauth` refuses any encoder but a blank one, with `BadOtpauth` | 6fa515bb662469060908d6390f4b4b7eca37f335 | `a_scanned_steam_link_is_refused` | a code saved before stays, and still gives wrong digits |

12 is SERDE.md. 13: the vectors alone now catch each of the seven sabotages
(nesting 128, no f64 range check, exponent limit 307, lone surrogates let in,
varints of 9 bytes, trimming ASCII only, no final sigma), and five more
(exponents or long numbers not seen, left-over bits kept, dashes refused, Steam
let in).

**a**: a code saved wrong by an older version stays as it is stored: nothing
says which were. Importing the file again lists it as not imported.

**b**: `harness-code_import/tests/secrets.rs` compares the rule with
`harden-totp`'s `canonical_secret` (5c9db35, through its `parse_otpauth`):
1,001,826 keys, in a link and in JSON, Rust and Blood, 0 differences. Known
limits: more than 1,024 letters are refused here and not there; and FreeOTP,
by the source of its decoder, makes one byte more of a length 1 past a
multiple of 8, so for such a key its codes differ from Google
Authenticator's, and so from Vulti's.

Nothing about what is stored or synced changed.

## Time and memory

Best of three through the C seam, ms, on a machine busy with other work
(`cargo run --release -p vb-code-import --bin hostile` has all of them). The
code before hardening was not measured on these files.

| File | 50 MB: Rust | Blood | 16 MB: Rust | Blood |
|---|---:|---:|---:|---:|
| Google link, empty codes | 1.0 | 1.9 | 0.3 | 0.6 |
| Aegis, empty objects | 0.0 | 0.0 | 14.4 | 13.4 |
| Aegis, one long secret | 0.0 | 0.0 | 15.2 | 7.4 |
| Aegis, one long number | 0.0 | 0.0 | 19.3 | 23.4 |
| Aegis, nesting | 0.0 | 0.0 | 13.9 | 14.6 |
| 2FAS, a key again and again | 0.0 | 0.0 | 13.1 | 8.4 |
| links, one with all the parameters | 0.0 | 0.0 | 28.5 | 28.1 |
| links, empty transfer codes | 0.0 | 0.0 | 36.3 | 23.0 |
| blank lines | 0.0 | 0.0 | 7.1 | 9.7 |

`plan` still compares each code with each login: 5,000 codes against 5,000
logins of one site takes 0.36 to 0.47 s in Rust and 0.14 to 0.20 s in Blood. Only the vault's
owner can make that vault.

## Where the time goes in Blood

After hardening Blood took 1.07 to 1.35 times as long as Rust. By `sample` on
a build with `--symbols` (`--bin spin` repeats one input for it), that was not
the wiping but code of this port that went a byte or a copy at a time where the
Rust goes a run at a time:

| What it was | Share of the time | Now |
|---|---|---|
| `json.plain` pushed each byte of the file | 49% Aegis, 50% 2FAS, 80 to 98% of hostile JSON | copies runs, as the Rust does |
| A second walk of the text for numbers past f64's range | 12 to 14% | only if `plain` saw an exponent or 300 digits |
| A copy of each parameter's name, and a list of the names seen | 63% of the hostile link | compared in place; five counters |
| `percent_decode` pushed each byte | 27% of links | runs, or one copy if there is no `%` |
| `trim` decoded a character for each byte | 98% of blank lines | ASCII first |
| `Vec.contains` of names, a call for each | 43% of `plan` | the lengths first |

Fastest run, ms, builds taken in turn; the last two are the build of now with
one thing taken out:

| Input | Rust | Hardened, before | Now | No wiping | No `plain` |
|---|---:|---:|---:|---:|---:|
| Aegis, 1,000 codes | 0.745 | 0.947 | 0.504 | 0.445 | 0.336 |
| 2FAS, 1,000 codes | 0.872 | 1.096 | 0.525 | 0.486 | 0.364 |
| 1,000 links | 0.446 | 0.431 | 0.319 | 0.289 | 0.302 |
| Google link, 1,000 codes | 0.464 | 0.355 | 0.344 | 0.345 | 0.345 |
| plan, 200 codes, 1,000 logins | 1.349 | 1.753 | 1.102 | 1.293 | 1.433 |

(`plan`'s last two are above "now": they differ by noise and code layout.) So
wiping costs 0 to 12%, and the pre-pass a third of a JSON import. The Rust was
not tuned in return: its `percent_decode` still goes byte by byte.

The table is from before `sjson.blood`. Since 2026-12-24 that reads the JSON:
`json.plain`, the walk for wide numbers and their two passes are gone, and the
limit on values is the reader's own.
Fastest of three on one machine, before and after: Aegis 0.428 and 0.477 ms,
2FAS 0.452 and 0.504 ms, about 11% more. Probably the lookups by name: `Doc`
keeps the shapes of objects it has seen, this reader compares each name.

What std would need for the rest:

- **A `Doc` that wipes or lends**: `reports/upstream/json-doc-unwiped.md`.
- **A `from_utf8_slice` that borrows.** It copies the whole file, which is then
  wiped too: 1 to 2%.

## Secrets

- Wiped by the module: the decoded link and base64, the JSON text, every
  setting read, codes that are dropped or refused, `plan`'s copies.
- The caller wipes the file or link it passes in, the `Codes` it gets
  (`Zeroize`; Blood `Codes.zeroize`) and, at the C seam, `out`.
- Rust: an allocator that looks at every freed block finds none with the
  secret. Blood: `harness-code_import/wipe` (from harness-totp) looks at all
  writable memory after each of 22 calls and at every block freed: none.
- Not covered: the stack, on either side (a Blood `str` of up to 23 bytes is
  held inline). In Rust, a secret written in JSON with an escape passes through
  serde_json's own buffer, which nothing can wipe. In Blood it did too, for the
  escapes `plain` had to leave (79 of 104 calls of `tests/escaped.rs`);
  `sjson.blood` leaves none.

## What is left, and what would finish it

- **The apps must show `missing_parts`**: a field on vulti-ffi's
  `ImportedCodes`, and a line in each app where a file is imported.
- **A finer reason.** "10 digits" and "MD5" are `Unreadable`, which the apps
  show as "Its secret or settings couldn't be read." A reason of their own is a
  new `SkipReason`: vulti-ffi, three apps and their translations.
- **Google's type 0** (unspecified) without a counter is still taken as
  time-based. That older exports write it so is from memory, not checked
  against one. With a counter it is skipped.
- **`Totp`'s own `Debug`** is totp.rs's (`harden-totp`).

## Merging

totp.rs is changed here in one place (17), and `harden-totp` changes it too: a
trial merge has no conflict, and the tests of both pass in it. After merging,
make the refusal `CodeNotSupported` (`harden-totp`'s, which the apps explain)
instead of `BadOtpauth`; the test takes either. code_import.rs no longer calls
`parse_otpauth` or `from_secret`, so it behaves the same on either totp.rs.
blood/totp needs 17 as well.
