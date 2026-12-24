# item, hardened

The Rust is fixed on Vulti's branch `harden-item` (from 336499a, last commit
`778e8406bad6ac835f19d2dc7fba30b56223d99e`, which `harness-item` is pinned
to); the Blood here does the same. "Fails before" is measured: the tests of 1
to 6 were run together on the code of 336499a, where each failed; those of 7
on the code before each of its commits.

## The issues

Tests are of `item.rs`'s test module unless named otherwise; `item_tests.blood`
has 2 to 6 in words.

| # | What was wrong | Showed it | Rule now | Commit | Test (fails before) | What is stored, and older devices |
|---|---|---|---|---|---|---|
| 1 | `{:?}` of an `Item` printed every field | `format!("{item:?}")` | The kind and the title's length. `Kind` and `Field` hold only the fixed table and keep theirs | cbbbda1 | `debug_shows_no_value` | No change |
| 2 | Wi-Fi codes misread: an open network kept its password, an empty first name hid the real one, an empty type dropped the password, the format's quotes became part of the name, a `\` at the end was lost | `T: nopass`; `S:;S:b`; `T:;S:a;P:p`; `S:"ABCD"`; `S:a\` | Below | a0823fe | `a_wifi_qr_follows_the_format` | Codes Vulti makes are unchanged, so older devices read them. Items already saved from a misread code stay as they are: nothing in them says so |
| 3 | A number of four digits stood whole in the title, and its first digit named a network | number `4242` gave "Visa •• 4242" | Last four, and a network read from the number, only from 8 digits on (`CARD_DIGITS`; ISO/IEC 7812: 8 to 19). Only 0 to 9 count, spaces and dashes do not | b5f827c | `a_title_never_shows_a_whole_number` | Titles are made when shown. See "Mixed versions" |
| 4 | Two ranges had no network | `8100…`, `3095…` | 8100 to 8171 UnionPay, 3095 Diners Club | a912711 | `a_card_number_names_its_network` | As 3 |
| 5 | A pasted key became the name in the list | A private key, or a key of unknown type, in the public key field; a secret key with no type showed its whole public key | Named only by a line that starts with a key type; a field of several lines never names an item. Security keys and certificates are named by type ("ed25519 key") | c19f001 | `a_key_is_never_its_own_name` | As 3 |
| 6 | A row was not found by the name it shows | "ANZ Visa •• 4242" by "visa", network not picked; an "API key" by "api key" | Both are searched. Never the number or its last digits | b6691e1 | `a_row_is_found_by_the_name_it_shows` | Search text is made for each search: no index is stored in either app |
| 7 | Card numbers, passwords and keys stayed in freed memory | Any item dropped; an item refused half-way; a key given twice | Wiped, below | c051c71, 778e840 | `tests/item_wipe.rs`; here `harness-item/tests/wiped.rs` | No change: the JSON is the same |
| 8 | The module and `APP-PROTOCOL.md` said items are never in a locked Get and never shared, and left out `SECRET` | | They follow SPEC 6.16, 6.24, 6.25 and 6.33. The code was right | 3af3a54 | documentation | |
| 9 | This harness printed up to 80 bytes of a result that differed | | Its own tally: the case, the place and the lengths | here | `a_difference_is_told_without_its_bytes` | |

Not changed, on purpose:

- **Luhn is not checked** when naming a network: a mistyped number is still
  that network's.
- **Maestro, RuPay and Mir have no network.** `CARD_NETWORKS` is what the forms
  offer; a new name is a choice for the apps. 62 is UnionPay, though Discover
  carries 622126 to 622925.

**To confirm (4):** the card-type table of Braintree's library lists 810 and
8110 to 8171 as UnionPay; Wikipedia gives 81 to RuPay. That 8100 to 8171 is
whole, and that 3095 is Diners Club, is from memory of Discover's published
range table, not looked up. If wrong, it is a wrong network name in an
untitled card's title and nothing else; reverting a912711 undoes it.

## Wi-Fi codes

- Fields in any order, names in any case. Of a repeated field the first that
  is not empty counts.
- `\` takes the next character as it is; at the very end it stands for itself.
- Quotes that are not escaped, around a whole name or password, are dropped:
  the format puts them around what could be read as hex. Without quotes it is
  text, never hex.
- `nopass`, any case, spaces around it ignored: open, and no password. Any
  other type (WPA, WEP, SAE, WPA with `R:1`), none, or an empty one keeps it.
- Every name and password survives `wifi_qr` and back:
  `every_name_and_password_survives_its_qr`, 20,000 made-up ones. It passed
  before too; it is there to keep it so.

## Wiping

**Rust.** `Item` is wiped on `Drop`, as are the texts set aside while reading
one, reading or making a code, and naming a card. `item_wipe.rs` looks into
every block that is freed.

**Blood** has no code that runs on a drop. `Item` is `linear`: a function that
lets one go without `Item.wipe` does not compile. Its fields are a sorted
`Vec`, because `std.BTreeMap` cannot lend a value to be wiped in place, and its
texts are never inline. `wiped.rs` searches all writable memory of the process
after each of ten calls, stack and Blood's own heap included (macOS only). It
found what no comparison could:

- `std.text.push_utf8` (over 46 bytes) goes through a copy it frees as it is;
- `std.json.Doc` keeps decoded texts where nothing can wipe them.

Neither is used for an item: `sjson.blood` reads the JSON and holds no text
(until 2026-12-24 `std.json.Pull` did, with a scratch buffer that was wiped;
`tests/escaped.rs` found nothing left by either). The second is written up in
`reports/upstream/json-doc-unwiped.md`.

**What the caller must wipe**: a field cloned or moved out, the JSON, the text
of `wifi_qr`, and in Blood the seam's `out`.

**What remains, and cannot be done in `item.rs`**:

- `serde_json` keeps a text with an escape in a buffer it frees as it is.
  Every SSH private key has one (`\n`). Measured: one copy. It needs
  a reader of our own (as here) or a change in `serde_json`.
- **The FFI `Item`** is a copy in Swift's or Kotlin's memory that the core can
  no longer wipe.
- Other files' copies: "Other files" below.

## Edits outside item.rs

For the sync and ffi work to reconcile. All because a type with `Drop` cannot
be taken apart; none changes what the code does.

| File | Edit | Commit |
|---|---|---|
| `vulti-ffi/src/lib.rs`, `From<core Item>` | `std::mem::take` for each field | 2331d2a |
| `vulti-core/src/sync.rs`, a note's Edit | Clone, then set the title | 2331d2a |
| `vulti-core/tests/quick_agrees.rs`, `note` | `..Item::default()` written out | c051c71 |
| `docs/SPEC.md`, `docs/APP-PROTOCOL.md` | Sentences on items | 3af3a54 |

## Mixed versions

The stored JSON is the same: of the first vectors, all 143 `json`, 30
`with_photos` and 25 `wifi_qr` answers are unchanged. Merged state is the same.

**One thing remains.** A shared card goes to a member under its title
(`quick::shared_item`), and `shared_digest` covers it. For an untitled shared
card that 3 or 4 names differently, an old and a fixed owner device get
different digests, so each can take the member for out of date and send the
package again, until both are updated. Read from the code, not run. Only cards
with fewer than 8 digits, or numbers starting 8100 to 8171 or 3095, are
affected. To end it at once, the digest would have to cover the fields and not
the title: a change in `vulti-ffi`.

## Not done: it needs a new field or a decision

- **Hidden networks** (`H:true`) and **WPA2-EAP**: an item has no place for
  them. It takes a new field and app screens. Older devices would keep the
  field, but make codes without it.
- **`%20` in a code** is read as written. The WPA3 text of the format encodes
  so and the common one does not, and a code does not say which it is.
- **Unicode forms in search**: "é" typed as one character does not find "é"
  stored as two. It takes a normaliser in the core and in what the apps type.

## Other files

- `vault.rs` `Entry`, `quick.rs` `QuickItem`, `QuickCard` and the credentials,
  and vulti-ffi's `Item` and `Entry` derive `Debug` over secrets.
- `vault.rs` takes `cvv` and `pin` out of an item's fields and drops them as
  they are.
- Android `CardFill.kt`, `label()`: a titled card with a four-digit number
  shows it whole ("ending 4242"), issue 3 again.
- `harness-kit`'s `Tally` prints up to 80 bytes of a result, for every module.
