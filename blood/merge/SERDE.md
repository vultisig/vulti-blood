# Reading what serde reads

How `entry.blood` takes exactly the JSON `serde_json::from_str::<Entry>` takes;
`harness/merge` checks it in both directions. The rules of serde and the calls
that follow them are in `blood/item/SERDE.md`; this is what an entry has more.

The reader is `blood/sjson/sjson.blood`, copied into each package by
`scripts/sync-sjson.sh`. `harness/sjson` checks it against serde_json. It holds
no text of the document, so it is the one to use where a secret can be; it
replaced `std.json` here on 2026-12-24.

- **Members with a default, and optionals.** `fields` gives `.None` for one
  that is missing. `text_or_empty`, `number_or_0`, `flag_or_false` and
  `texts_or_none` put the default there; `given` takes `null` for none, and is
  used for an `Option` only (elsewhere `null` is an error).
- **A smaller number** is an `as_u64` and then `at_most`.
- **A map** (`stamps`, `item_fields`) is read in order with `BTreeMap.insert`,
  so the last of two equal keys counts. `insert` drops the value it replaces;
  for a secret one use `replace` and wipe what it gives back.
- **Hex** (`Vec<u8>` of a passkey): `is_hex` looks without a copy, then the
  digits are decoded and wiped.
- **A refused entry.** `Entry.parse` fills an `Entry` member by member and wipes
  it when one is refused. The structs inside read their secret last.
- **Depth.** serde's limit of 128 is on what it builds, not on what it passes
  over. No type here nests that deep, so none is set.
