# serde_json without `float_roundtrip`, in Blood

For PORTING.md, with the other JSON recipes. A correction of what it says.

**The range check is not `as_f64().is_some()`.** `serde_json` refuses a
document with a number that is infinite *by its own arithmetic*: the digits
that fit a u64, times a power of ten. Without the `float_roundtrip` feature
(vulti-core has it off) that is not correctly rounded, so next to `f64::MAX`
it refuses numbers a correct reader takes. `std.json.Doc` keeps such numbers,
and "the correctly rounded value is finite" gave other answers than the
reference for 4 of the first 1,069 vectors and 158 of 200,000 random cases:

- `1.7976931348623158e308`
- `17976931348623157081e289`
- `179769313486231570814e288`

It counts for every number in the document, also one that a later duplicate
key hides. So the check walks the text, not the tree. For the same reason
`DocNode.as_f64` may differ in the last bit from what the Rust got; use
`read_f64` on `raw_bytes()` wherever a float's value matters.

`whole` (a whole number written as `60`, `60.0` or `6e1`) is built on it.
`plain` also sees whether any number could be out of range (an exponent, or 300
digits in a row), so that the walk is rarely needed. It copies a run at a time:
a push for each byte was half the time of an import. It writes needless escapes
out before the document is parsed: `Doc` and
serde_json both unescape into a buffer of their own that cannot be wiped.

The code, from json.blood (no `std.Unsafe`, no wrapping arithmetic):

```blood
/// Every number of a well-formed document, one a duplicate key hides too.
fn numbers_in_range(text: [u8]) -> bool {
    let i: u64 = 0
    while i < text.len() {
        let c = text[i]
        if c == '"' {
            i = i + 1
            while i < text.len() && text[i] != '"' { i = i + (if text[i] == '\\' { 2u64 } else { 1u64 }) }
            i = i + 1
        } else if c == '-' || is_digit(c) {
            let from = i
            let exponent = false
            while i < text.len() && in_number(text[i]) {
                if text[i] == 'e' || text[i] == 'E' { exponent = true }
                i = i + 1
            }
            // Without an exponent it takes over 300 digits.
            if (exponent || i - from > 300) && read_f64(text[from..i]).is_none() { return false }
        } else {
            i = i + 1
        }
    }
    true
}

fn is_digit(b: u8) -> bool { b >= '0' && b <= '9' }

fn in_number(b: u8) -> bool {
    is_digit(b) || b == '-' || b == '+' || b == '.' || b == 'e' || b == 'E'
}

/// The f64 serde_json 1.0.157 makes of the well-formed number `n`, step for
/// step as its `parse_integer`, `parse_decimal`, `parse_exponent` and
/// `f64_from_parts` do it (without `float_roundtrip`): the digits that fit a
/// u64, times a power of ten; `.None` where it refuses the document because
/// that is infinite. Its rounding differs from a correct one, so
/// `DocNode.as_f64` would not do.
fn read_f64(n: [u8]) -> Option<f64> {
    let significand: u64 = 0
    let exponent: i64 = 0
    let full = false
    let fraction = false
    let i: u64 = if n[0] == '-' { 1 } else { 0 }
    while i < n.len() && n[i] != 'e' && n[i] != 'E' {
        let c = n[i]
        i = i + 1
        if c == '.' {
            fraction = true
            // An integer part past u64 leaves room for no digit, but
            // serde_json tries the fraction's again.
            full = false
            continue
        }
        let digit = (c - '0').to_u64()
        if !full && significand <= (18446744073709551615 - digit) / 10 {
            significand = significand * 10 + digit
            if fraction { exponent = exponent - 1 }
        } else {
            full = true
            if !fraction { exponent = exponent + 1 }
        }
    }
    if significand == 0 { return .Some(0.0) }
    if i < n.len() {
        i = i + 1
        let negative = n[i] == '-'
        if negative || n[i] == '+' { i = i + 1 }
        let e: i64 = 0
        while i < n.len() {
            e = e * 10 + (n[i] - '0').to_i64()
            if e > 2147483647 { return if negative { .Some(0.0) } else { .None } }
            i = i + 1
        }
        exponent = if negative { exponent - e } else { exponent + e }
    }
    if exponent > 308 { return .None }
    let f = significand.to_f64()
    if exponent >= 0 {
        f = f * power_of_ten(exponent)
        return if f.is_finite() { .Some(if n[0] == '-' { -f } else { f }) } else { .None }
    }
    while exponent < -308 {
        if f == 0.0 { return .Some(0.0) }
        f = f / 1e308
        exponent = exponent + 308
    }
    f = f / power_of_ten(-exponent)
    .Some(if n[0] == '-' { -f } else { f })
}

/// 10 to the power of `e`, 0 to 308: serde_json's table.
fn power_of_ten(e: i64) -> f64 {
    try { std.num.parse_f64("1e$e")? } catch { std.Malformed { .. } => 1e308 }
}

/// The whole number `x` is, if it is one: "30.0" is 30. A written fraction or
/// exponent counts only up to u32: no setting is past that.
pub fn whole(x: std.json.DocNode) -> Option<u64> {
    if x.as_u64() is .Some(n) { return .Some(n) }
    let f = read_f64(x.raw_bytes())?
    if f >= 0.0 && f <= 4294967295.0 && f.floor() == f { .Some(f.to_u64()) } else { .None }
}

/// What [[plain]] sees of a text on its way.
@derive(Copy) pub struct Seen {
    /// How many values there are, about: each `[`, `{` and `,`.
    values: u64 = 0
    /// Whether a number may be past f64's range: one with an exponent, or of
    /// 300 digits in a row.
    wide: bool = false
}

/// `text` onto `out` with the escapes of characters that need none written out
/// ("\\u003d" is "=" to some apps), so that a secret has none and `Doc` keeps
/// no copy of it. Copied a run at a time: a push for each byte takes longer
/// than all the rest of an import.
pub fn plain(text: [u8], mut out: Vec<u8>) -> Seen {
    let seen = Seen {}
    let from: u64 = 0
    let digits: u64 = 0
    let i: u64 = 0
    while i < text.len() {
        let c = text[i]
        if c != '"' {
            i = i + 1
            if is_digit(c) {
                digits = digits + 1
                if digits == 300 { seen.wide = true }
                continue
            }
            if (c == 'e' || c == 'E') && digits > 0 { seen.wide = true }
            digits = 0
            if c == '[' || c == '{' || c == ',' { seen.values = seen.values + 1 }
            continue
        }
        digits = 0
        // A string, to the quote that ends it.
        i = i + 1
        while i < text.len() && text[i] != '"' {
            if text[i] != '\\' {
                i = i + 1
                continue
            }
            let (b, len) = needless(text, i)
            if len > 0 {
                if from < i { out.push_bytes(text[from..i]) }
                out.push(b)
                i = i + len
                from = i
            } else {
                i = i + 2
            }
        }
        i = i + 1
    }
    out.push_bytes(text[from..])
    seen
}

/// The character the escape at `i` writes and the escape's length, if it needs
/// none; else 0 and 0.
fn needless(text: [u8], i: u64) -> (u8, u64) {
    if i + 1 >= text.len() { return (0, 0) }
    if text[i + 1] == '/' { return ('/', 2) }
    if text[i + 1] != 'u' || i + 5 >= text.len() || text[i + 2] != '0' || text[i + 3] != '0' { return (0, 0) }
    if code_import.text.hex_byte(text[i + 4], text[i + 5]) is .Some(b) && b >= ' ' && b <= '~' && b != '"' && b != '\\' {
        return (b, 6)
    }
    (0, 0)
}
```

Checked by the vectors and by 1,000,000 random cases with no mismatch
(seed 31); taking the check out, its exponent limit down to 307, or either
sign of a wide number not seen is caught by the vectors alone.

## `blood guide testing`

- It gives the wrong signature for a tape test. The one that compiles is
  `(seed: u64, mut t: std.Tape)`.
- Tape tests run on the VM only, and a package that calls `zeroize` is refused
  there: "host effects require native execution". Use a native test that makes
  its own tape with `std.tape.fresh(seed)`, run with `--release --seeds N -k
  NAME`, as `sweep` in fuzz_tests.blood.
