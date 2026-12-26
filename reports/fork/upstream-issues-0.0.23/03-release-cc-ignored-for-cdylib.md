Title: [compiler] `BLOOD_RELEASE_CC=libllvm` has no effect on a release `--emit cdylib`
Labels: bug, compiler

**Version**
`blood 0.0.23` (tag v0.0.23, f3fc22cb) and dev at 76481469, both built from source on Linux. Also 0.0.22.

**Platform**
Linux x86_64 (Ubuntu 24.04), clang 18.1.3

**Minimal reproduction**
```blood
namespace repro

@export("entry")
pub fn entry(x: u64) -> u64 { x * 3 }
```

**Command**
```sh
BLOOD_RELEASE_CC=clang   blood build . --release --emit cdylib -o a.so
BLOOD_RELEASE_CC=libllvm blood build . --release --emit cdylib -o b.so
sha256sum a.so b.so
```

**Expected vs actual**
- Expected: the second build uses the in-process libLLVM back end, as a `staticlib` build does, or says that it cannot.
- Actual: both are compiled by clang, without a message, and are the same file. On 0.0.23, counting processes with strace (on dev: 22 each, same file again):
```
clang: clang -c processes started: 23; c6eb24c330e4
libllvm: clang -c processes started: 23; c6eb24c330e4
```

A release cdylib defaults to ThinLTO, which needs bitcode, so clang is chosen before the variable is read. With `--lto off` the variable works. Either
turning the default off when the variable names libllvm, or a one-line note, would do.

**Kind**
- None of the listed ones: a build setting without effect and without a message
