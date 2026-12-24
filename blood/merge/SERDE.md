# Reading what serde reads

How `entry.blood` takes exactly the JSON `serde_json::from_str::<Entry>`
takes, with `std.json.Doc` (Blood 0.0.22). `Doc`'s own defaults refuse
entries Vulti reads, or read ones it refuses. The table says where; the
code after it is what `entry.blood` has, checked by `harness-merge` in both
directions.

| serde | `Doc` as it comes | Here |
|---|---|---|
| Passes over the value of a member it does not know, whatever is in it: a lone surrogate, `1e999`, any depth | refuses a lone surrogate, and more than a set depth | parsed with `.Replace` and no practical limit; each text and key that is used is then checked |
| A lone surrogate in a text it uses, or in any key of a struct or map, is an error | with `.Replace` it becomes U+FFFD | `text`, `keys_ok` look at the raw bytes again |
| A member it knows given twice is an error; one it does not know is not | the caller's business | `members` |
| In a map the last of two equal keys counts | the caller's business | `insert` in order |
| A struct may be an array of its members in order | an array | `members` |
| `null` is none for an `Option`, else an error | a null node | `given` for an `Option` only |
| A unit variant is `"Sha1"` or `{"Sha1":null}` | a string or an object | `Algorithm.from_json` |

## The document

```
let how = std.json.ParseOptions { max_depth: 1000000000, surrogates: .Replace }
let doc = try { std.json.Doc.parse_bytes_with(json, how)? } catch { std.json.Bad { .. } => return .None }
```

serde has a depth limit of 128 for what it builds, but not for what it
passes over. No type here nests that deep, so the limit never shows.

## A text that is used

```
fn text(n: std.json.DocNode) -> Option<str> {
    if !n.is_str() { return .None }
    let _ = std.json.scan_string_span(n.raw_bytes(), 0, .Reject)?
    n.as_str()
}
```

`scan_string_span` with `.Reject` reads the raw text once more: `.None` when
an escape in it is half a surrogate pair.

## The keys of an object

Only an object with U+FFFD in a key needs the second look: that is what
`.Replace` puts for a lone surrogate, though a key may also just have it.

```
fn keys_ok(n: std.json.DocNode) -> bool {
    let suspect = false
    let it = n.fields()
    while it.next(n) is .Some(f) {
        let k = f.key()
        if std.bytes.find(k, 0, k.len(), b"\xEF\xBF\xBD") < k.len() { suspect = true }
    }
    if !suspect { return true }
    let raw = n.raw_bytes()
    let at: u64 = 1
    let again = n.fields()
    while again.next(n) is .Some(f) {
        // The key, after the brace or the comma before it.
        while raw[at] != '"' { at = at + 1 }
        let .Some(key) = std.json.scan_string_span(raw, at, .Reject) else { return false }
        at = key.end
        while is_space(raw[at]) || raw[at] == ':' { at = at + 1 }
        at = at + f.value.raw_bytes().len()
    }
    true
}
```

## A struct's members

`names` in the order the struct declares them. The result has a place for
each; what must be there is asked for with `?` where the struct is made.

```
fn members(n: std.json.DocNode, names: [str]) -> Option<Vec<Option<std.json.DocNode>>> from { n } {
    let out: Vec<Option<std.json.DocNode>> = Vec.with_capacity(names.len())
    for _ in 0..names.len() { out.push(.None) }
    if n.is_array() {
        if n.len() > names.len() { return .None }
        let at: u64 = 0
        let it = n.elems()
        while it.next(n) is .Some(v) {
            out[at] = .Some(v)
            at = at + 1
        }
        return .Some(out)
    }
    if !n.is_object() || !keys_ok(n) { return .None }
    // Members mostly come in the order they are written in.
    let next: u64 = 0
    let it = n.fields()
    while it.next(n) is .Some(f) {
        for i in 0..names.len() {
            let at = (next + i) % names.len()
            if f.key_eq(names[at]) {
                if out[at].is_some() { return .None }
                out[at] = .Some(f.value)
                next = at + 1
                break
            }
        }
    }
    .Some(out)
}
```

## Members with a default, and optionals

```
fn text_or_empty(o: Option<std.json.DocNode>) -> Option<str> {
    match o { .Some(n) => text(n), .None => .Some("") }
}
fn number_or_0(o: Option<std.json.DocNode>) -> Option<u64> {
    match o { .Some(n) => n.as_u64(), .None => .Some(0) }
}
fn flag_or_false(o: Option<std.json.DocNode>) -> Option<bool> {
    match o { .Some(n) => n.as_bool(), .None => .Some(false) }
}
fn given(o: Option<std.json.DocNode>) -> Option<std.json.DocNode> from { o } {
    match o { .Some(n) => if n.is_null() { .None } else { .Some(n) }, .None => .None }
}
fn at_most(n: u64, max: u64) -> Option<u64> { if n <= max { .Some(n) } else { .None } }
```

A whole struct is then one expression (`SecondFactor` here):

```
pub fn SecondFactor.from_json(n: std.json.DocNode) -> Option<SecondFactor> {
    let m = members(n, SECOND_FACTOR)?
    .Some(SecondFactor { method: text(m[0]?)?, detail: text_or_empty(m[1])? })
}
```

## A map

```
fn stamps(n: std.json.DocNode) -> Option<std.BTreeMap<str, u64>> {
    if !n.is_object() || !keys_ok(n) { return .None }
    let out: std.BTreeMap<str, u64> = std.BTreeMap.new()
    let it = n.fields()
    while it.next(n) is .Some(f) { out.insert(f.key_str(), f.value.as_u64()?) }
    .Some(out)
}
```

## Numbers

`as_u64` takes what serde takes for a `u64`: digits only, so not `-0`,
`1.0` or `1e3`. A smaller type is checked by `at_most`.

## What it costs

A text is scanned twice (parsed, then checked) and a struct's keys once
more for U+FFFD. `Doc` keeps its own copy of texts with escapes, which it
frees without wiping: a module that reads secrets should say so
(HARDENING.md, issue 7).
