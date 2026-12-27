# The crash and trap backtrace cannot be resolved from a stripped, position-independent binary

0.0.23 and 0.0.25, Linux x86-64 (seen on the fork; the code is upstream's, `llvm_crash_unwind.blood`).

The report prints absolute run-time addresses (`#0 0x5579d6b3d1f0`) and neither the load base nor the build id. Under
ASLR a symbol file cannot be applied without guessing the base (we recover it from the frame in `_start`).

Wish: each frame as `module+0xOFFSET`, and one line per module with its build id (ELF note, `LC_UUID`). Windows
already falls back to `module+0x<rva>`.

Repro: any `--release --symbols` program that reads past an array, then `llvm-objcopy --strip-all`, then run it.
