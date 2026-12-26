# Upstream's Swift generator against ours

2026-12-26, for the Mac session. `tools/blood-swift` at v0.0.23 (f3fc22cb) and at dev 20de4302, both built and run here on Linux
x86-64, against `bindgen/vbgen`. **No Swift was compiled:** there is no Swift compiler here. Nothing here ships.

## Answer

**Keep `vbgen` for now.** Upstream's tool takes 9 of our 26 functions, none of the ones with lists or with records that hold text, and no
callbacks. More important, **it calls the Blood function twice for every text or bytes result**, which is wrong for a call that draws
random bytes or uses something up. Look again at each upstream release; "To switch" says what is missing.

## Our 26 functions, run

`swift_slice.py` writes each function of `mac/blood-ffi/schema/*.toml` in upstream's `.binding` form and gives it alone to
`blood_swift validate` (output: `swift-slice.txt`). The tool cannot read our TOML. Both versions say the same, line for line.

| | Functions | |
|---|---:|---|
| Pass the schema stage | 9 | `interface_version`, `default_password_style`, `generate_password`, `password_strength`, `change_password_url`, `login_label_name`, `clean_label`, `second_factor_label`, `with_note_line` |
| Refused: a list, or an optional field in a record | 12 | `password_health`, `breach_prefixes`, `Entry` and all that takes or gives one |
| Refused: a record that holds text | 5 | everything with `Totp` or `TotpCode` |

"Pass" is the schema only: the header was empty, so the check of the C functions, and the Swift, were not reached. The refused show their first
refusal; there may be more behind it.

In the whole inventory (`reports/mac/ffi-inventory.tsv`), 77 of the 294 called signatures name a list or a map and 20 need a callback. The first
number is a floor: records that hold lists are not counted.

## Need by need

| Need | Upstream | Ours |
|---|---|---|
| Lists, maps | refused | lists; maps as lists of records |
| Records with text, optional fields | refused | yes |
| Records as input | only flat ones: numbers, bools, enums | yes |
| Callbacks into Swift (20) | refused | none either; `@_cdecl` by hand |
| Throwing errors | yes; a code and one message, no other fields | yes, with fields |
| Handles (`std.hot`, shared) | **yes**: a class, a lock, `close`, `deinit` | **no** |
| Buffers with secrets | **not wiped**; no wipe anywhere in what it writes | wiped after each call |
| Text or bytes result | called twice, always, unless empty | called once; again only if the 64 KiB buffer is too small |
| Traps | read after each call; a call that cannot throw stops the app (`fatalError`) | read after each call; throws |
| XCFramework, 10 Apple targets | **yes** | no |
| Kotlin | none | yes |

**The double call,** read in `src/swift.blood` (dev, lines 802 to 845; the same file at v0.0.23): the first call has no room and learns the
length, the second fills the buffer. The README says "read-only queries are retry-safe" and leaves the rest to the author. For
`generate_password` the two calls make two passwords: if the second is longer the call throws, so the lengths users get are skewed towards
the short. A call that spends a one-use nonce would spend it twice or fail. A shim could keep the first answer behind a handle.

## To switch, upstream would need

Lists; records with text and options, in and out; a result fetched in one call; wiped buffers; callbacks. Kotlin would still need ours.

## Worth taking now

- Its handle class (lock, `close` once, `deinit`) as the model for ours, if the Mac session's `std.hot` run holds.
- `blood_swift package` for the XCFramework, which is apart from the schema. It needs `xcodebuild`: not run.
- dev has a fix v0.0.23 lacks: headers go under `Headers/C<Module>/` (4487e331), said to end the module map collision.

## Not checked

Any Swift; `derive` mode, which refuses text results altogether; a real handle or header end to end (the Mac session is testing those).
