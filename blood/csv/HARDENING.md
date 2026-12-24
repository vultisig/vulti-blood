# csv: what the hardening fixed

Reference: Vulti branch `harden-csv`, from `336499a3` to
`3a7e3be2845832bea51aec62e04f9efe00a133e6` (not pushed). Rust tests are in
`crates/vulti-core/src/csv.rs` unless another file is named; each is in
`csv_tests.blood` too, except where the row says otherwise.

`logins_csv` keeps its signature. `export_logins` is new: the same text, and
four counts of what the file could not carry (`LoginsCsv`).

| # | What was wrong | An input that showed it | The rule now | Commit | Test (fails before) | Compatibility |
|---|---|---|---|---|---|---|
| 1 | Formula signs: a field that starts with `=`, `+`, `-`, `@`, a tab or CR went out bare, and a spreadsheet may run it. | password `=1+1` | Every field with text is quoted. **The text is never changed.** The documents say to keep the file out of a spreadsheet. This is not a full defence, see below. | `f514cb2e` | `every_field_with_text_is_quoted_and_none_is_changed` | The same fields for any RFC 4180 reader; only the quotes are new. |
| 2 | Spaces other than ASCII ones at the ends of a field went out bare; a reader may trim them. | username U+00A0 `x` | As 1. | `f514cb2e` | as 1 | As 1. |
| 3 | A NUL went into the file; many readers end the text or refuse the file there, so later logins are lost. | password `p`, NUL, `w` | A NUL is written as U+FFFD, and the logins with one are counted (`nul_replaced`). Every other control character (ESC, DEL, U+0001, ...) is kept, in quotes: it is part of the secret. | `898b5f70` | `a_nul_never_reaches_the_file` | The only change of a field. That password is not the login's any more, which is why it is counted. The vault is not touched. |
| 4 | A one-time code that makes no code alone was exported: the empty marker of a shared login, one device's piece of a split secret (wrong codes), a card's CVV, a broken key. | secret empty; `piece` 2; `fixed` | `OTPAuth` stays empty and the code is counted (`codes_left_out`). | `d55e57c5` | `only_a_code_that_works_on_its_own_is_exported`, `the_export_says_how_many_codes_it_left_out`, `works_alone_is_what_makes_a_code` | A login with nothing else to sign in with is no longer a row, but is counted. |
| 5 | Odd digits, or a period of 0, were written as stored. Vulti itself uses 6 to 8 digits and 30 s, so the other app made other codes or refused. | digits 0, period 0 | Written as `code_at` uses them. | `689eb79b` | `a_code_is_exported_as_vulti_makes_it` | Normal codes unchanged. |
| 6 | An issuer or account with a colon read back as another issuer and account. | no issuer, account `a:b` gave `a` and `b` | In the label a colon of the issuer is a space, and an account with a colon always follows a `:`. The `issuer` parameter has the issuer exactly. | `4c4db3a4` | `every_issuer_and_account_reads_back` (Blood: the exact text; the harness reads it back) | Names without a colon unchanged. |
| 7 | Passkeys were left out without a word. | a login with a passkey | Counted (`passkeys_left_out`). | `25b552c9` | `the_export_says_how_many_passkeys_it_left_out` | New number only. |
| 8 | Copies of the passwords stayed in freed memory: outgrown buffers, one string per field. | 300 logins left 7,123 freed blocks with a secret | One buffer, written straight into, wiped when it grows. `LoginsCsv` wipes its text when dropped, and its `Debug` shows none of it. | `856c831f` | `tests/csv_wipe.rs`; Blood: `harness-csv/tests/wipe.rs` | None. |
| 9 | The documents did not say that retired logins are in the file. | an entry with `retired_at` | They stay in: retiring deletes nothing (SPEC 6.28), and who leaves with this file must not lose old accounts. The documents were wrong, not the code. | `3a7e3be2` | `a_retired_login_is_exported` passes before too: it pins the rule. Blood does not read `retired_at`; vectors cover it. | None. |

Blood and harness only:

| # | What was wrong | The rule now | Test |
|---|---|---|---|
| 10 | Malformed entries: Blood took documents serde refuses and the other way round (275 and 9 in the damaged-document test). | The whole entry is checked as serde checks it: every field, defaults, `null`, doubled members, arrays as structs, `{"Sha1":null}`, hex, lone surrogates only where serde decodes, any depth in a value passed over. | `checked` vectors (each also states whether serde takes it); `damaged_documents` now demands equality |
| 11 | Short texts lie inside the `Entry`, so a growing list, and taking the code out of its `Option`, left passwords behind. | Room for the whole list at once; those places are written over. | `harness-csv/tests/wipe.rs` |
| 12 | `std.json.Doc` cannot be wiped. | `sjson.blood` reads the entries and holds no text of theirs. (Before 2026-12-24: one `Doc` for all, made large enough first and written over after. That left nothing either, but hung on how std grows a buffer.) | as 11, and `tests/escaped.rs` |

`wipe.rs` exports 500 logins and then looks for their texts in all the memory
the process can write: none left, also when the buffer is too small or a
document is refused. A build without the wiping leaves 6,836.

On 10: the reference side of the harness reads with `from_str`. Vulti reads
its vault with `from_slice`, which does not notice bytes that are not UTF-8
inside a member it does not know. Such a document is not JSON; both sides of
the seam refuse it.

## Formula signs: why the text is not changed

The usual defence puts `'` or a tab before the sign. Every importer would
take that as part of the password. OWASP's page on CSV injection says no one
strategy is safe for every program, and that quotes do not stop Excel
(https://community.owasp.org/attacks/CSV_Injection). A researcher's survey
found that 1Password, Chrome, Firefox and Edge do not alter fields either
(https://stomper4.github.io/blog/2025/csv/). So **a formula still runs if the
file is opened in Excel**. What is left is to say so where the export is
confirmed (below). The round-trip test has 1,676 passwords that start with
such a sign; all come back exactly.

## What the caller must wipe

- Rust: the `String` from `logins_csv`, or a copy of `LoginsCsv.text`; the entries.
- C: `entries` and `out`.
- The file itself: it is plain text on a disk.

## What remains

- **The apps do not show the counts yet.** `vulti-ffi`'s `logins_csv` returns
  the text alone. It needs a second function returning `export_logins`, best
  with the text as bytes, and the three apps must show the counts and add "Do
  not open it in a spreadsheet." to the question. New text in every language.
- **The text after it leaves the core.** UniFFI's buffer and Swift and Kotlin
  strings cannot be wiped; bytes can.
- **Outer spaces of an account name** are trimmed by `parse_otpauth`, so they
  do not come back. The writer cannot help it.
- **Stack and registers** are not wiped on purpose, in either language. The
  scans found nothing there, which is no promise: builds of the same code have
  differed.
- **`mailto:`**: the copy of login_page here still reads
  `mailto:jo@example.com` as a site, as this branch's Rust does. Branch
  `harden-login_page` fixes it; after the merge, take over its Blood port here,
  change the test that pins the old answer, and make the vectors again.
