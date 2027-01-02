# The machine code of the cryptography for Android on x86-64, to be read

For the security session. Not to be joined to any line: a branch of its own. From `VB_ANDROID_X64=yes sh release/build.sh android OUT` at `c2bf1e54a` (27.15, compiler 565f42c7b, NDK r29's
clang); `OUT/work/names/x86_64/libapp.so.named`, sha256 `a3f4a0e249b334967b3e14f314915704c690014496914ece9e397bb2c1c8a932`, the same link as the library in the bundle (`d1c5a6b3…`, stripped).

- `crypto-android-x64.s.xz`: `llvm-objdump -d --no-show-raw-insn --no-leading-addr`, 3,300 function names by the six patterns asked for and the three that hold the processor's word
  (`os.host_cpu`, `rt.host_cpu_word`, `rt.set_host_cpu_word`).
- `sizes.tsv.xz`: address, size, name of each.
- `data.tsv.xz`: what they point at outside the code: section, size, sha256, name; where the file has no name for it, the 64 bytes from there.
- `sections.txt`: `llvm-readelf -h -S`. `made.py`: how the listing was made.
