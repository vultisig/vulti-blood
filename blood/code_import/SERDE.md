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
key hides, so all of them are looked at (`Doc.is_value`), not those read. For the
same reason a float's value is taken with `Val.as_f64` (or `serde_f64`), which do
serde_json's arithmetic, never with a correctly rounding parser.

The reader is `blood/sjson/sjson.blood`, copied into each package by
`scripts/sync-sjson.sh`. `harness-sjson` checks it against serde_json. It holds
no text of the document, so it is the one to use where a secret can be; it
replaced `std.json` here on 2026-12-24.

A `serde_json::Value` (here an Aegis or 2FAS file, in `json.blood`) is

```blood
let doc = code_import.sjson.Doc.parse(text, code_import.sjson.Limits { depth: 127, values })?
if doc.is_value() { .Some(move doc) } else { .None }
```

`is_value` refuses what `Value` does and a struct passes over: half of a
surrogate pair and a number out of range, wherever they are. `values` counts
each `[`, `{` and `,`. `get` takes the last of a repeated key, as `Value` does.
`whole` (a whole number written as `60`, `60.0` or `6e1`) is in `json.blood`.

## `blood guide testing`

- It gives the wrong signature for a tape test. The one that compiles is
  `(seed: u64, mut t: std.Tape)`.
- Tape tests run on the VM only, and a package that calls `zeroize` is refused
  there: "host effects require native execution". Use a native test that makes
  its own tape with `std.tape.fresh(seed)`, run with `--release --seeds N -k
  NAME`, as `sweep` in fuzz_tests.blood.
