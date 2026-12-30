# Reading a serde struct in Blood

What `#[derive(Deserialize)]` with `serde_json::from_str` accepts, and the
Blood code that accepts the same. The working copy is `json.blood` here
(`Item`: three strings and a map of strings).

The reader is `blood/sjson/sjson.blood`, copied into each package by
`scripts/sync-sjson.sh`. `harness/sjson` checks it against serde_json. It holds
no text of the document, so it is the one to use where a secret can be; it
replaced `std.json` here on 2026-12-24.

## What serde does

| Input | serde |
|---|---|
| An unknown name | Skipped, also twice |
| A known name twice | Error, even when the value is the same |
| A name written with escapes (`"\u0074itle"`) | The same name: compare it decoded |
| A field that is missing | Error, or the default with `#[serde(default)]` |
| `null` for a `String` or a map | Error; `#[serde(default)]` is for a missing one only. `Option` takes it |
| An array instead of the object | Read as the fields in the order they are declared. Too many is an error; missing ones at the end follow the rule for missing fields |
| A key twice in a `BTreeMap` or `HashMap` | The last wins |
| A lone surrogate (`"\ud800"`) in what is read, any name included | Error |
| The same in a value that is skipped | Accepted: it is checked, not decoded |
| `1e400` in a value that is skipped | Accepted: a number is only checked. Read as `f64` it is an error |
| Nesting in a value that is skipped | No limit. In what is read: 128 |
| Anything but space after the end, a byte order mark, bytes that are not UTF-8 | Error |

`#[serde(deny_unknown_fields)]`, `flatten`, `untagged` and tagged enums
follow other rules: this recipe does not cover them. `flatten` and `untagged`
decode what they buffer, so the rows on skipped values do not hold there.

## What the reader does with it

| serde | `sjson.blood` |
|---|---|
| A struct, from an object or an array; a known name twice; a name with escapes | `v.fields(NAMES)`: an `Option` for each name in the order they are declared, or `.None` for an error |
| A field that is missing | its place is `.None`: `m[0]?`, or the default |
| `null` for an `Option` | `v.is_null()`, asked by the caller |
| A map | `v.is_map()`, then `v.members()`; the last of a repeated key is the caller's to keep (and the text it replaces to wipe) |
| A lone surrogate | no error in the parse; `own`, `text`, `is`, `is_text` and `is_map` fail on it |
| A `u64` | `v.as_u64()`: digits alone, in range |
| A unit variant | `v.variant()`, then `is` |

`Doc.parse(src, Limits {})` has no limit on depth, as serde has none for what it
passes over. That is only right where the types read do not nest: a type that
does needs serde's limit of 128 on it.

## The code

```
const MEMBERS: [str; 4] = ["kind", "title", "fields", "folder"]

pub fn Item.from_json(src: [u8]) -> Option<Item> {
    let doc = item.sjson.Doc.parse(src, item.sjson.Limits {})?
    let it = Item.new()
    if it.read_from(doc.root()).is_some() { return .Some(move it) }
    Item.wipe(move it)
    .None
}

fn Item.read_from(mut it: Item, root: item.sjson.Val) -> Option<()> {
    let m = root.fields(MEMBERS)?
    it.kind = m[0]?.own()?
    if m[1] is .Some(v) { it.title = v.own()? }
    if m[2] is .Some(v) { it.fields.read_from(v)? }
    if m[3] is .Some(v) { it.folder = v.own()? }
    .Some(())
}
```

Filled member by member, so that what was read before a refused member can be
wiped. In a struct literal, read the secret last instead (`blood/merge/entry.blood`).

## Texts

- `own()` gives a `str` in a block of its own, made at its full size: the
  caller wipes it with `std.text.zeroize`.
- `text(mut room)` lends the text, from the document or, with an escape, from
  `room`. A `Room` is linear: without `Room.wipe` it does not compile.
- `is(want)` compares without a copy: use it for names and variants.
- `std.text.push_utf8` and `from_utf8_slice` go through a copy when the text
  is over 46 bytes, and free it as it is.
- Cases to have in the vectors: each row of the first table, and nesting of 126
  to 129 and of 5,000 in a skipped value.
