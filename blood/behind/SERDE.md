# Reading JSON as a typed serde read does

What `serde_json::from_str::<T>` does for a derived struct `T` that does not
say `deny_unknown_fields`, and the Blood that does the same. Checked against
serde_json 1 by harness/behind (every line of `NOTES` and `SYNCED` in
`harness/behind/src/gen.rs`, and random notes).

`std.json` reads the text as a whole document, so it differs from a typed
read in what the typed read *skips*:

| In the text | serde, typed | `Doc` with `.Reject` | What to do |
|---|---|---|---|
| an unknown member | skipped, its value only scanned | read | ignore it |
| half of a surrogate pair in a skipped value (or in a name inside one) | accepted | refused | parse again with `.Replace` |
| half of a surrogate pair in a **top-level member's name** | refused: the name is decoded to compare it | refused | after `.Replace`, check the names in the source (`names_are_whole`) |
| nesting deeper than 128 in a skipped value | accepted: skipping does not count depth | refused at the default | `max_depth: 4294967296` |
| a number too large for f64 (`1e400`) in a skipped value | accepted | accepted | nothing |
| a known field twice | refused | both are there | count them |
| an unknown member twice | accepted | both are there | ignore them |
| the struct as an array (`[5,7]`: fields in order) | accepted; too many or too few is refused, but a missing field with `#[serde(default)]` may be left off the end | an array | read it by position |
| `null` for an `Option` field | `None` | null | allow it |
| `-0`, `5.0`, `5e0` for a `u64` | refused | `as_u64()` is `.None` | `?` |
| anything after the value but space, a byte order mark in front | refused | refused | nothing |

A *known* field whose value is a string is decoded, so half a surrogate pair
in it is refused too: after a `.Replace` parse, check its source as
`names_are_whole` checks a name's.

The code (`lib.blood`), for `struct SeenNote { w: u64, #[serde(default)] s: Option<u64> }`:

```blood
/// A device record's notes, `{"w":<seconds>}` or `{"w":<seconds>,"s":<seconds>}`:
/// the Rust's `serde_json::from_str::<SeenNote>`, `.None` where that is an
/// error. An unknown member is skipped, `w` or `s` given twice is refused,
/// `s` may be null, and serde takes the struct as an array (`[5]`, `[5,6]`)
/// too. (The recipe for any such read: SERDE.md.)
fn seen_note(notes: str) -> Option<SeenNote> {
    // serde_json does not count the depth of a value it skips, nor mind
    // half of a surrogate pair in one; in a member's name it does.
    let doc = std.json.Doc.new()
    let whole = try { doc.parse_into_with(notes, options(.Reject))?; true } catch { std.json.Bad { .. } => false }
    if !whole {
        try { doc.parse_into_with(notes, options(.Replace))? } catch { std.json.Bad { .. } => return .None }
        if !names_are_whole(doc) { return .None }
    }
    let root = doc.root()
    let w: Option<u64> = .None
    let s: Option<u64> = .None
    if root.is_array() {
        if root.len() == 0 || root.len() > 2 { return .None }
        w = root.at(0)?.as_u64()
        if root.len() == 2 {
            let v = root.at(1)?
            if !v.is_null() { s = .Some(v.as_u64()?) }
        }
        return .Some(SeenNote { w: w?, s })
    }
    // A value that is no object has no fields, so no `w`.
    let s_given = false
    let it = root.fields()
    while it.next(root) is .Some(f) {
        if f.key_eq("w") {
            if w.is_some() { return .None }
            w = .Some(f.value.as_u64()?)
        } else if f.key_eq("s") {
            if s_given { return .None }
            s_given = true
            if !f.value.is_null() { s = .Some(f.value.as_u64()?) }
        }
    }
    .Some(SeenNote { w: w?, s })
}

fn options(surrogates: std.json.Surrogates) -> std.json.ParseOptions {
    std.json.ParseOptions { max_depth: 4294967296, surrogates }
}

/// Whether no member's name in the root object holds half of a surrogate
/// pair. The parsed name no longer tells, so this reads the source.
fn names_are_whole(doc: std.json.Doc) -> bool {
    let root = doc.root()
    if !root.is_object() { return false }
    let src = doc.raw()
    let at: u64 = 0
    let it = root.fields()
    while it.next(root) is .Some(f) {
        // Past `{` or `,` and the space before the name.
        while src[at] != '"' { at = at + 1 }
        let start = at
        at = at + 1
        while src[at] != '"' { at = at + (if src[at] == '\\' { 2 } else { 1 }) }
        at = at + 1
        let whole = try { let _ = std.json.Doc.parse_bytes_with(src[start..at], options(.Reject))?; true } catch {
            std.json.Bad { .. } => false
        }
        if !whole { return false }
        // Past the `:`, the space round it and the value.
        while src[at] != ':' { at = at + 1 }
        at = std.json.skip_ws(src, at + 1) + f.value.raw_bytes().len()
    }
    true
}
```

`std.json.Doc` is right here because a device's notes hold no secret. It frees
an unwiped copy of every text with an escape: where a secret can be, use
`blood/sjson` (`blood/item/SERDE.md`).
