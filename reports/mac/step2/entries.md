# Step 2: entries (labels, second factors, use records)

14 calls over `blood/vault` (labels, sites, entry), `blood/usage` and
`blood/psl`: `mac/blood-ffi/entries.blood`, its frames in `wire.blood`, schema
`3-entries.toml`. Against `vulti-ffi` at 3f6bfc16, on Linux x86-64, by
`mac/differential/run.sh 1 entries`. The Swift for them is not written yet.

login_labels, login_label_name, clean_label, label_menu, second_factor_methods,
second_factor_label, clean_alt_hosts, with_note_line, with_password_history,
pending_password, uses_entry, entry_usage, usage_line, recent_entry.

| Check | Result |
|---|---|
| Seeds 1 and 2, Blood's own back end | 120,116 cases each, 0 wrong, 0 traps |
| Seeds 1 and 2, clang | the same, 0 wrong, 0 traps |
| Damaged arguments among them | 29,731 and 29,729, all refused as the Rust side's frame rules say |
| Broken copies (seed 7) | 17 of 17 caught, every call at least once |
| Deepest stack | 24 KiB of 512 |

Each call has some 10,000 cases a seed, but `login_labels` and
`second_factor_methods`, which take nothing and have one.

The first run missed one broken copy: no test host was under a `*.` or `!` rule
of the Public Suffix List. Nine were added, and it is caught in 1,640 cases.
`second_factor_label`'s broken copy is caught by one case, a fixed one.

A dictionary (`Item.fields`) has no order in Swift or Rust: Blood gives it by
name, and the test sorts the Rust's before comparing.

## For the owner

- `usage_line` doubles a `u32` count of days: past 2^31 the Rust panics in a
  debug build and wraps in release. The cases stay in range.

## Not checked

arm64, macOS, and Swift. Memory left behind by these calls.
