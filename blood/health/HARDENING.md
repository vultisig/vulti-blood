# health: what was hardened

Reference: branch `harden-health` of Vulti, from 336499a to d623a18
(`crates/vulti-core/src/health.rs`, `src/words/common.txt`,
`tests/health_memory.rs`, docs/SPEC.md 6.14 and 6.28, docs/APP-UI.md). The
harness is pinned to d623a18. Tests are in `health::tests` unless another file
is named; Blood's twins are in health_tests.blood.

Nothing here is stored or synced: the report is worked out on each device each
time it is shown. So no fix changes a stored value. "Old device" below: one on
a released version may show other flags than a fixed one until it is updated.

| Issue | An input that showed it | Rule chosen | Commit | Test | Compatibility |
|---|---|---|---|---|---|
| Scoring grew with the square of the length, and a weak password was scored twice. Anyone's shared or imported login could stall the report. | 20,000 of `a`: 6.6 s | The first 256 characters are scored, once per distinct password (once more for a login whose own site or username is in it). | 5d8ba54 | `a_very_long_password_is_scored_quickly`, `a_password_past_the_limit_is_scored_by_its_start` | Up to 256 characters nothing changed. A longer password whose first 256 characters are weak is now weak. |
| Bits came from the platform's `log2`, seconds from its `pow` (`exp2` in a release build), which differ in the last place. A common word, a year and a special character is exactly 5.5 minutes, and was shown as 5. | `2f64.powf(x)`, debug against release: 169 of 100,000 differ | Whole 2^-20ths of a bit; seconds from `+`, `*`, `/` alone. Exact halves round up. No library function, in Rust or Blood. | 87a9c08 | `every_build_scores_the_same` | Old against new on 1,006,418 passwords: every flag the same; 420 lines differ, each at an exact boundary of the rounding. |
| "Change password on site" took letters, digits and `.-:[]` in any order. | `[`, `::1`, `a..com`, `256.1.1.1` gave `https://[/`, `https://::1/`, ... | Only a host a browser takes, as login_page.rs has it on its branch (repeated here until the merge): IPv6 in brackets, IPv4 without and in its usual form, port 1 to 65535, no space. | 719958e, 7c032bc, 01e27de | `change_password_urls`, `a_host_no_browser_takes_has_no_change_password_url` | A site without a usable host loses a button that opened nothing. |
| `Report.logins` said "in the order given"; it is sorted, and ties stood as given. | Two at-risk logins with as many uses, given in another order | At risk first, by uses; ties and the rest by site, username, id: the order of the vault's own list (sync.rs), so what the apps show does not move. | 3e2d1cd | `the_order_does_not_depend_on_the_order_given` | None. |
| A hostile or odd breach reply could hide a leak or cost time. | `SUFFIX:18446744073709551616`, or `SUFFIX:0` before the real line: "not leaked" | Counts saturate; the highest of a suffix listed twice; other lines skipped; the first MiB read; once per distinct password. | 8b9bcd9 | `a_hostile_reply_is_read_safely`, `an_endless_reply_is_read_only_so_far` | A count with a `+` is no longer read. The service sends none. |
| The full SHA-1 was left in memory. Only the prefix leaves the module (confirmed). | | Digest and hex wiped after use. | 8b9bcd9 | `only_five_characters_of_the_hash_are_asked_for`, `tests/health_memory.rs` | None. |
| Passwords that only look strong passed. | The 34 of `passwords_that_only_look_strong`: `AbandonAbandonAbandon123!`, `AppleAppleApple`, `AppleApple123!`, `ArtistArtistArtist`, `1qaz2wsx3edc`, `poiuytrewq`, `jo25.12.1990`, `112233445566`, `drowssap`, `Elizabeth1`, ... | New pieces: repeats, walks over US, German and French keyboards, dates, doubled sequences, words backwards, more digits for letters, 496 more common passwords and names. | b0041a4 | that one, `dates_are_read_in_every_order`, `a_word_costs_what_the_list_says` | "Weak" keeps its meaning and its bar (7 hours); more logins get it. No ASCII password is rated higher than before (harness, `no_higher.rs`). |
| A typed password in the generator's shape got the generator's score. | The first four above | The lower of the two scores. Distinct words keep the generator's; see below. | b0041a4, d623a18 | `generated_passwords_keep_the_generators_measure`, `digits_a_generator_drew_in_a_row_do_not_make_it_weak` | As above. |
| A login's own site or username in its password counted as random letters. | `Zalando#7291` at zalando.de | A word of the site or username costs 5 bits, for that login only. | b0041a4 | `a_login_s_own_site_and_username_are_the_first_guess`, `what_a_login_s_words_cost_has_a_bound` | One password on two sites can be weak on one. |
| Copies of passwords stayed in freed memory. (Reuse itself compares borrowed text and makes no copy, and nothing logs.) | Any vault | Every copy wiped; none grows. | b0041a4, test a776d35 | `tests/health_memory.rs`: `no_password_or_hash_is_left_in_memory`, `a_printed_report_has_no_secret` | None. |
| `to_lowercase` makes a final sigma another letter, and case tables grow with Unicode, so two devices could differ. | `ΟΔΟΣ` | Only ASCII letters have a case here. The Blood port's casing tables are gone. | b0041a4 | `no_score_depends_on_a_case_table` | A word written with a Kelvin sign for its K is no longer that word. |

## Words that are not repeated

`AppleOrangeLemon` was chosen and `AppleOrbitLemon` may have been drawn. No
rule tells them apart, and one that guessed would call real generated
passwords weak. The estimate for distinct words is above the generator's, so
those keep the generator's. Of 200,000 made in each style at d623a18, 0 of
the default style came out weak, 186 with three bare words and 118 with two
words, digits and a sign: about as many as draw the same word twice in a row,
which all the examples looked at had done.

"Two capitalised words, a digit and a special character" is the least that
passes, but not every such password does: `Leg4!` is also `legal`. Of a
quarter of all pairs of words before `4!` (1,047,552), 2,867 came out weak
(at 01e27de).

## Passwords written with an escape

Until 2026-12-24 `std.json.Doc` read the entries here. It unescapes a text into
a buffer it frees unwiped, so a password with an escape stayed in memory: 106
of 130 calls in `harness-health/tests/escaped.rs` left one. The entries are now
read with `sjson.blood`, which keeps no text: none is left, on the stack
neither. `usage.blood` still uses `Doc`: it reads times and counts, no secret.

## What remains

- `sha1` 0.10 has no wiping: the last block of a password may stay on the
  stack in the Rust. The next major version of the crate can wipe. Blood's
  `std.crypto.sha1` wipes its own.
- Once `harden-login_page` is merged, `url_host`, `ipv4` and `number` are in
  two files; keep one.
- Once `harden-genpass` is merged, "60 minutes" in a weak line becomes "1
  hour": mirror it in genpass.blood and regenerate the vectors.
