# Reading a serde struct in Blood

What `#[derive(Deserialize)]` with `serde_json::from_str` accepts, and the
Blood code that accepts the same. The working copy is `json.blood` here
(`Item`: three strings and a map of strings); it agrees with Rust on the 191
`json` cases of `vectors/item.jsonl` and on 300,000 random cases across all
operations, most of which read an item first.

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

## What `std.json` does

- `Pull` with `.Reject` refuses lone surrogates everywhere, skipped values
  too, and stops at `std.json.MAX_DEPTH` in them.
- `Pull` with `.Replace`, the default, takes them everywhere and turns them
  into U+FFFD: a struct read so accepts what serde refuses.
- `Doc` can do either and has no depth limit when told so, but keeps the
  texts it decodes in a private buffer that nothing can wipe. Not for secrets.

So: read with `.Reject`. Only when that is refused, write the object again
with every unknown value as `null`, and read that. What Vulti writes takes the
first way, so the second costs nothing in practice.

## The code

The struct. `seen` finds a name given twice and a required one that is
missing (here only the first, `kind`):

```
fn member(name: [u8]) -> u64 {
    if std.bytes.eq(name, "kind") { 0 } else if std.bytes.eq(name, "title") { 1 } else { 2 }
}

fn T.read_from(mut it: T, src: [u8], mut scratch: std.bytes.Bytes) -> bool fails { std.json.Bad } {
    let p = std.json.Pull.with_surrogates(src, .Reject)
    let seen: [bool; 2] = [false, false]
    if p.peek_kind()? == .Array {
        p.enter_array()?
        let n: u64 = 0
        while p.next_elem_kind()? is .Some(_) {
            if n > 1 { return false }
            it.read_member(n, mut p, mut scratch)?
            seen[n] = true
            n = n + 1
        }
    } else {
        p.enter_object()?
        loop {
            let m: u64 = if p.next_field_key_bytes(mut scratch)? is .Some(k) { member(k) } else { break }
            if m == 2 { p.skip_value()?; continue }
            if seen[m] { return false }
            seen[m] = true
            it.read_member(m, mut p, mut scratch)?
        }
    }
    p.at_end() && seen[0]
}
```

`read_member` reads field `m` with `p.read_str_bytes(mut scratch)?`,
`p.read_u64()?` and so on. For an `Option`, ask `p.peek_kind()? == .Null`
first and take it with `p.read_null()?`.

The two passes:

```
pub fn T.from_json(src: [u8]) -> Option<T> {
    let scratch = std.bytes.Bytes.with_capacity(src.len())
    defer scratch.zeroize()
    if read(src, mut scratch) is .Some(it) { return .Some(move it) }
    let kept = std.bytes.Bytes.with_capacity(src.len())
    defer kept.zeroize()
    if !without_skipped(src, mut scratch, mut kept) { return .None }
    read(kept, mut scratch)
}
```

`without_skipped`, `member_at`, `space`, `after_scalar`, `after_name` and
`after_value` can be copied from `json.blood` as they are, but for the number
that `member` gives an unknown name (`4` there, twice). They need no recursion:
the only memory is one byte for each bracket that is open. An array instead of
the object has no unknown names, so `without_skipped` is false for one.

## Things that cost time

- A bare number or word must end where the input of `Pull` ends (or at a
  space): `1,` is refused. Cut the slice first, as `after_scalar` does.
- Copy a text the parser lends before the next call: the next one reuses
  `scratch`.
- `scratch` as long as the input never grows, so no copy of a secret is left
  behind by growing.
- `std.text.push_utf8` and `from_utf8_slice` go through a copy when the text
  is over 46 bytes, and free it as it is. For a secret, validate, fill a
  `Bytes` and take it with `into_str()` (`item.text.of_bytes`), which moves
  the block.
- Cases to have in the vectors: each row of the table, and nesting of 126 to
  129 and of 5,000 in a skipped value.
