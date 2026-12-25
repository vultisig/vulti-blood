# genpass: what the hardening fixed

Reference: Vulti branch `harden-genpass`, from `336499a3` to
`65ca4bde63a0a988f7227667aed2b6cf0ac6b8aa` (not pushed). Rust tests are in
`crates/vulti-core/src/genpass.rs` unless another file is named.

**The same random bytes still make the same password.** For the styles that
worked before (2 to 5 words), `harness-genpass/tests/unchanged.rs` compares
the branch with the old pin over the vectors and 200,000 random cases: the
only answers that differ are the ones in this table.

| # | What was wrong | An input that showed it | The rule now | Commit | Test (fails before) | Compatibility |
|---|---|---|---|---|---|---|
| 1 | A time was given its unit before it was rounded. | `human_duration`: 59.6 s "60 seconds", 3590 s "60 minutes", 23.6 h "24 hours", 11.6 months "12 months", 996 billion years "1000 billion years", NaN "0 years" | Round, then pick the unit: "1 minute", "1 hour", "1 day", "1 year". Just under 10^12 years: "990 billion years", never more than it is. From 10^12 years, infinity included: "more than a trillion years". NaN and negative: "under a second", so a doubt never reads as strong. | `7f554313` | `crack_time_rounds_before_it_picks_the_unit` | No new text, so nothing to translate (i18n/core.json). All 16 lines the form can show are unchanged (`strength_lines_of_the_form`, which passes before too). Shown only, never stored. |
| 2 | The 13 KB word list was split into a new `Vec` for every password and every strength estimate. | `password_bits(default)` and `crack_times(default)` took 20 blocks of memory | A table of 2,049 `u16` offsets, made by the compiler. A list of another length or shape does not build. | `4713bcc2` | `tests/genpass_memory.rs`: `the_strength_of_a_style_takes_no_memory` | None. `word_list()` stays for `health.rs`, which calls it once. |
| 3 | Pieces of a password stayed in freed memory: the growing `String`, the digits' own `String`; the random bytes stayed on the stack. | The default style freed an unwiped block besides its result | One block with room for the longest password of the style, never moved. Draws are `Zeroizing`; `OsRng` wipes its bytes in `next_u32` and `next_u64`. | `0be4f9cb` | `tests/genpass_memory.rs`: `a_new_password_is_the_only_copy`. The stack wipes have no test: reading a dead stack is undefined behaviour. | The result stays a plain `String` (see below). |
| 4 | That the choices are unbiased was only a comment. (It was true.) | none | The number of draws behind each choice is counted for 2048, 1000 and 8, and must be equal. The needless refusal of the last n draws where n divides 2^32 is **kept**: dropping it would change which password those bytes make. | `332da6d2` | `every_choice_has_the_same_number_of_draws`, `the_same_draws_make_the_same_password`. Both hold before too: there was no fault. | Mapping unchanged. |
| 5 | An AI agent is offered "words: 3 to 10" (`vulti_start_rotation`, Apple and desktop), and the generator refused more than 5, so the rotation did not start. | `generate_password`, 6 words: `Malformed` | `MAX_WORDS` is 10. The apps' form clamps itself to 2 to 5 and still does. | `65ca4bde` | `options` | An error became a password. The sentence "must be 2 to 5" is corrected in `vulti-ffi` and both bindings. |

Blood only:

| # | What was wrong | The rule now | Test |
|---|---|---|---|
| 6 | `ByteRng` was `Copy`, as the lint asked: a copy hands out the same bytes again. | It is a `linear struct`, ended by `finish`. The compiler refuses a copy or a forgotten one, and the lint is satisfied with nothing silenced. | `blood check`, `blood lint` |
| 7 | The library could not make a password by itself. | `vb_genpass_generate_password_system` draws from `std.sys.Random.Live`; the package has the one capability `.Random`. `out` must hold the longest password (84 bytes) for every style, so a caller cannot ask again until a short one fits. | "the system's random source"; harness `the_system_export_keeps_the_rules`, `the_systems_random_source_is_even_too` |
| 8 | The password was a `str`. | A linear `Password` (a `std.crypto.Secret<Bytes>` until 2026-12-25; that is one block more): it cannot be printed, and the compiler refuses a caller that does not wipe it. Made in one block, copied once, into `out`. | "a password is made in one block that never moves" |

The word table in Blood is `const STARTS: [u16; 2049]`, 4 KB, filled in by the
compiler. The offsets are used in place, because a function cannot return a
view of a constant. A list one word short or long is refused at build time
(`invalid_const_expression`; tried).

## The strength estimate

`password_bits` and `crack_times` are right for every password the generator
makes: each of the 2048^words x 1000 x 8 is equally likely, no two sets of
choices give the same text (a capital starts each word), and capitals count
for nothing. `password_bits` rounds down. No change was needed here. What does
overstate is outside this module; see the end.

## What the caller must wipe

- Rust: the `String` from `generate_password`.
- C: `out`, and `random` for the export that takes one.

## What remains

- **The password after it leaves the core.** `vulti-ffi` returns a `String`;
  UniFFI frees its buffer unwiped, and Swift and Kotlin strings cannot be
  wiped. It would take a byte-array type through the binding and every form,
  clipboard and fill path: a change to the exported signature.
- **Scalars in Blood.** A draw is a `u32` in a register or on the stack.
  std has no wipe for a number.
- **V-14 of docs/AUDIT.md.** The line gives only the time against a site that
  stores passwords properly (default: 11 years; stored carelessly, 34
  seconds), and does not say so. docs/APP-UI.md specifies it that way. Saying
  both needs new text in every language and the owner's decision.

## In other modules' files

- `health.rs`, `vulti_style`: a password someone typed in the generator's
  shape is measured as if it were random, repeated words included.
  `AbandonAbandonAbandon123!`, `AppleAppleApple` and `AppleApple123!` are
  not weak.
- `AgentRotation.swift` and `AgentRotations.kt`, `fitted`: passwords are made
  until one is short enough, which keeps only the short words. The default
  style in 16 characters has 41.3 bits, not 45.9; in 14, 36.8.
