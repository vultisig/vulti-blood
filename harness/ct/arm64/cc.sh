#!/bin/bash
# The arm64 Linux linker and C compiler of reports/crypto/linux-arm64.md: clang
# and lld on Ubuntu's unpacked arm64 cross libc, no GCC files.
#   A64_ROOT  where the libc6-arm64-cross packages were unpacked
#   A64_GLUE  where unwind.c was built into libgcc_s.a and libgcc.a
L=${A64_ROOT:?}/usr/aarch64-linux-gnu
base=(--target=aarch64-linux-gnu --sysroot="$A64_ROOT" -isystem "$L/include" -Wno-unused-command-line-argument)
start=$L/lib/Scrt1.o
for a in "$@"; do case $a in -c|-E|-S) exec clang "${base[@]}" "$@";; -shared) start=;; esac; done
exec clang "${base[@]}" -fuse-ld=lld -nostartfiles -L"$L/lib" -L"${A64_GLUE:?}" \
  -Wl,--dynamic-linker=/lib/ld-linux-aarch64.so.1 $start "$L/lib/crti.o" "$@" "$L/lib/crtn.o"
