Title: `--emit staticlib` for Windows
Labels: enhancement

**Problem**
Embedding a Blood library in an existing native program on Windows needs a static library. 0.0.23 (f3fc22cb) and dev 76481469 refuse it:
```
error: --staticlib is supported for arm64 Apple and Linux ELF targets only; 'x86_64-pc-windows-msvc' is not supported
```

**Proposed behavior**
`blood build --emit staticlib --target windows-x64` (and `windows-arm64`) writes a `.lib` that `link.exe` and `lld-link` accept, or the docs say whether it is planned.

**Alternatives**
A cdylib, which means shipping and signing a second file. An archive writer that needs no `llvm-ar` is commit 9017ec8a on
https://github.com/vultisig/blood/tree/vulti/all-0.0.23; its output links with `lld-link` and was not run on Windows.
