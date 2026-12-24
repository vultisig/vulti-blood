# The JSON of a vault entry

What `serde_json` 1.0.157 reads and writes for `vulti_core::vault::Entry` at
the pin (PORTING.md), worked out from vault.rs, blob.rs, totp.rs, passkey.rs
and item.rs, and checked against the reference by `harness-merge` (vectors
and random cases, both directions). `entry.blood` is this in Blood.

## Entry

Written in this order, with no spaces, as one object.

| # | Member | Type | Left out when | Must be there to read |
|---|---|---|---|---|
| 1 | `id` | text | never | yes |
| 2 | `host` | text | never | yes |
| 3 | `username` | text | never | yes |
| 4 | `password` | text | never | yes |
| 5 | `notes` | text | never | yes |
| 6 | `quick` | bool | never | yes |
| 7 | `created_at` | u64 | never (0 is written) | no: 0 |
| 8 | `updated_at` | u64 | never | yes |
| 9 | `deleted` | bool | never (`false` is written) | no: false |
| 10 | `file` | FileRef | none | no |
| 11 | `totp` | Totp | none | no |
| 12 | `passkey` | Passkey | none | no |
| 13 | `edit_of` | text | none (`""` is written) | no |
| 14 | `password_history` | list of PastPassword | empty | no |
| 15 | `item` | Item | none | no |
| 16 | `login_url` | text | none (`""` is written) | no |
| 17 | `retired_at` | u64 | 0 | no |
| 18 | `second_factor` | SecondFactor | none | no |
| 19 | `keeps_password` | bool | false | no |
| 20 | `changes` | list of text | empty | no |
| 21 | `note_line` | text | empty | no |
| 22 | `label` | text | empty | no |
| 23 | `alt_hosts` | list of text | empty | no |
| 24 | `agent_change` | bool | false | no |
| 25 | `stamps` | map of text to u64 | empty | no |

There are no renames, no flattened maps and no aliases, in Entry or in any
type below. The Rust names are the JSON names.

## The types inside

Same columns, in the order written.

| Type | Member | Type | Left out when | Must be there |
|---|---|---|---|---|
| FileRef | `label`, `name`, `mime` | text | never | yes |
| | `size` | u64 | never | yes |
| | `blob`, `key` | text (hex by custom, not checked) | never | yes |
| | `folder` | text | empty | no |
| Totp | `secret`, `issuer`, `account` | text | never | yes |
| | `digits` | u8 | never | yes |
| | `period` | u32 | never | yes |
| | `algorithm` | `"Sha1"`, `"Sha256"`, `"Sha512"` | never | no: Sha1 |
| | `piece` | u8 | 0 | no |
| | `alone` | bool | false | no |
| | `fixed` | bool | false | no |
| Passkey | `rp_id` | text | never | yes |
| | `credential_id`, `user_handle` | bytes as hex text | never | yes |
| | `user_name` | text | never | yes |
| | `user_display_name` | text | empty | no |
| | `private_key` | bytes as hex text | never | yes |
| | `created_at` | u64 | never (0 is written) | no: 0 |
| PastPassword | `password` | text | never | yes |
| | `replaced_at` | u64 | never | yes |
| Item | `kind` | text | never | yes |
| | `title` | text | empty | no |
| | `fields` | map of text to text | empty | no |
| | `folder` | text | empty | no |
| SecondFactor | `method` | text | never | yes |
| | `detail` | text | empty | no |

Maps are written sorted by the bytes of their keys. Hex is read in either
case and written in lower case. `"`, `\`, and the controls below U+0020 are
escaped (`\b \t \n \f \r`, else `\u00xx` in lower case); nothing else is,
not `/`, U+007F or anything past ASCII. `std.json.push_str` does the same.

## Unknown members are not kept

There is no catch-all in any of the types: serde drops a member it does not
know when it reads an entry, so it is gone when the entry is written again.
SPEC.md 6.34 relies on it ("An older build reads `stamps` as an unknown
field and drops it when it writes the entry"). What is kept are unknown
keys inside the two maps, `item.fields` and `stamps` (`merge_versions`,
`combine` and `stamped` rebuild `stamps` with the known fields only).
Why it stays so: HARDENING.md, issue 6. The code that reads as serde does:
SERDE.md.

## What reading takes

Everything below is what `serde_json::from_str::<Entry>` does; anything not
said is an error, and an error anywhere means no entry.

- Members in any order. One it knows given twice is an error; one it does
  not know may be repeated.
- `null` is none for the five typed optionals and `edit_of`, `login_url`.
  For every other member it is an error, those with a default included.
- A number is digits only: `-0`, `1.0`, `1e3` and a value past the type's
  end are errors.
- In a map a key given twice counts once, the last.
- A struct may also be an array of its members in the order above
  (`["x","h.com","u","p","",true,0,1]`): the last ones may be left out if
  they need not be there, more is an error. This goes for every type here.
- `algorithm` may also be `{"Sha1":null}`.
- A lone surrogate escape (`"\ud800"`) is an error in a text and in the
  name of any member of a type here.
- The value of an unknown member is only passed over: it must be JSON, but
  a lone surrogate, a number like `1e999` and any depth of nesting are fine
  in it. This is why `Entry.parse` reads with `surrogates: .Replace` and no
  depth limit, then checks the texts it uses: `Doc` with `.Reject` and
  `max_depth: 127` refuses entries Vulti reads.
- Spaces, tabs, line feeds and carriage returns around it are fine; a byte
  order mark or anything else after it is not.
