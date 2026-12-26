Title: `blood build`: export the optimized IR and assembly of a library package
Labels: enhancement

**Problem**
We review the generated code of a static library written in Blood and want to read what the release build made of it. `--emit ir` refuses a package that has exports and no
`entry:`, and it cannot be combined with `--opt`, so the only way is to disassemble the archive.

On 0.0.23 (f3fc22cb) and dev 76481469, Linux x86_64, for a package with one `@export`:
```
blood build . --release --emit ir: error: package.blood has no `entry:` field; pass an entry (`blood build <entry>`) or add `entry: "repro.main"` to package.blood
blood build . --release --emit ir --opt 3: build: --emit-ir exports plain bootstrap IR and cannot combine with --opt
blood build . --release --emit staticlib,ir: build wants exe, dylib, cdylib, staticlib or ir, not 'staticlib,ir'
```

**Proposed behavior**
- `--emit staticlib,ir` (or `cdylib,ir`) exports a library package's IR.
- With `--opt 0..3` it also writes the optimized IR and the assembly of each unit, and a manifest line tying each to its object in the archive.
- Where the release back end is libLLVM and the listing is clang's, it says so.

**Alternatives**
Disassembling the archive loses the source mapping and the IR. A patch that does the above is commit 16955b00 on
https://github.com/vultisig/blood/tree/vulti/all-0.0.23.
