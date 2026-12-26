# The schema

One TOML file per module, `schema/<module>.toml`, is the single source of the
module's C header and its Swift and Kotlin wrappers. It says in types what
`seam/<module>.h` says in prose. `vbgen check schema/m.toml seam/m.h` fails
when the two have different functions, argument types, orders or names. It
compares C signatures only: the layout inside a slice is checked by running
the golden vectors through the wrappers (`run-tests.sh`, `check-vectors.sh`).
That is how fields added to `code_import`'s result (`missing_parts`) and to
`list_model`'s text ask (the decimal mark) show: `check` passed.

```toml
module = "usage"                       # vb_usage_*, VBUsage, VbUsage
doc = "..."

[types.Use]                            # PascalCase
kind = "record"
fields = [{ name = "at", type = "u64", doc = "Unix seconds." }, { name = "entry_id", type = "string" }]

[[functions]]
name = "add"                           # snake_case; the symbol is vb_usage_add
params = [
  { name = "prev", type = "optional<string>", pass = "empty_is_none" },
  { name = "own", type = "list<Use>" },
  { name = "now", type = "u64" },
]
result = "rest<string>"
none = "nil"
```

Names are snake_case in the schema and camelCase in Swift and Kotlin; a word
of the language is quoted with backticks. An unknown key, an unknown type or a
type that holds itself is an error.

## Types

| Schema | On the seam | Swift | Kotlin |
|---|---|---|---|
| `u8` `u32` `u64` | little-endian, fixed width | `UInt8` `UInt32` `UInt64` | `UByte` `UInt` `ULong` |
| `bool` | u8, 0 or 1; anything else is malformed | `Bool` | `Boolean` |
| `f32` `f64` | the bits, as u32 / u64 | `Float` `Double` | `Float` `Double` |
| `string` | u32 length, UTF-8 | `String` | `String` |
| `bytes` | u32 length, bytes | `Data` | `ByteArray` |
| `list<T>` | u32 count, the items | `[T]` | `List<T>` |
| `map<K, V>` | u32 count, each key and its value, in any order; a key twice is malformed. K is `string`, `u8`, `u32` or `u64` | `[K: V]` | not made yet |
| `optional<T>` | u8 0; or u8 1, T | `T?` | `T?` |
| `optional_fixed<S>` | u8 0 or 1, then S either way (S a scalar) | `S?` | `S?` |
| `rest<string>` `rest<bytes>` | no length: to the end of the result | `String` `Data` | `String` `ByteArray` |
| a name | as its `[types]` entry says | nested type | nested class |

`rest<>` may only be the very end of a result: the result itself, the last
field of a record there, or inside an `optional` there.

`[types.Name]` has a `kind`:

| kind | Holds | On the seam | Swift | Kotlin |
|---|---|---|---|---|
| `record` | `fields` (`name`, `type`, `doc`) | the fields in order | struct | data class |
| `enum` | `values` (`name`, `code`, `doc`) | u8 code | enum | enum class |
| `variant` | `cases` (`name`, `tag`, `doc`, `fields`) | u8 tag, the case's fields | enum with payloads | sealed class |
| `error` | as `variant`; only for `throws` | the same | `Error` enum | sealed `Exception` (`XError` becomes `XException`) |

A record's field may have a `bit` (1, 2, 4 ... 128), for a `bool` or an
`optional<T>`: the record then starts with a u8 of those bits. The bool is only
its bit; the optional is its bit and, where that is set, the value in its place
with no byte in front. A bit no field has is malformed.

## Functions

| Key | Meaning |
|---|---|
| `name`, `doc` | |
| `symbol` | The C name, when it is not `vb_<module>_<name>`. |
| `params` | In the order of the C function: `name`, `type`, `doc`, and see below. |
| `result` | The type of the bytes written. Bytes left over are malformed. |
| `none` | What `-1` (VB_NONE) is. `"error"` (default): throws `VBError.noResult` / `VbNoResult`. `"nil"`: the operation's own "none", so the result is optional. |
| `throws` | A type of kind `error`. The result then starts with a byte: `ok_tag` (default 0) and the result, or an error's tag and its fields, thrown. |
| `ok_tag` | Without `throws`: a byte every result starts with (`list_model`'s 1); any other is malformed. |
| `room` | A parameter passed as bytes that the result may be as long as: the runtime's first buffer holds that much, as a call told VB_TOO_SMALL does its work twice. |

How a parameter crosses, `pass` (the default follows from the type):

| `pass` | For | C arguments |
|---|---|---|
| `scalar` | a scalar | `uint64_t name` (a float's bits) |
| `raw` | `string`, `bytes` | `const uint8_t *name, size_t name_len`, without a length inside |
| `frame` | everything else | the same, holding the type as in the table above |
| `scalars` | a record of scalars | one `uint64_t` for each field, by the field's name |
| `empty_is_none` | `optional<string>`, `optional<bytes>` | as `raw`; none is no bytes, so an empty text is none too |

`c_name` gives the C argument's name where it is not the parameter's.
`uint8_t *out, size_t out_cap` is always last and is not written down.

## What the schema cannot say yet

- maps (a list of records does), dates, defaults for parameters;
- a type shared by two modules (`Totp` in `code_import` and `totp` would be two
  types): needs an `import`;
- JSON a seam passes as it is (`Entry`, the `totp` module's `TOTP`): `string`;
- `item.h`'s and `picture.h`'s layouts fit, except IMAGE/CARRAY (a count that
  is a product of two fields): `bytes`, decoded by hand;
- text that need not be UTF-8: `usage`'s `notes` are `string` here, as in
  UniFFI, though the seam skips notes that are not UTF-8. `bytes` would say it.
