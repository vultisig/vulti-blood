#!/bin/sh
# The proof that deviceId, epoch and newPqIdentitySeed need no wipe of the stack, read again in a library as it is built.
#
#   mac/blood-ffi/loads.sh <libvulti_blood.a>...      x86-64 or arm64, any compiler; needs llvm-objdump and llvm-ar
#
# deviceId and epoch: after the lease the block's address is loaded from the object, and from the block one number of at
# most four bytes, nothing else. newPqIdentitySeed: `fill_bytes` calls getentropy and at a refusal memset, no other function
# but a trap, and loads nothing but where the caller's room is. Prints what it found and the compiler's name in the file.
# Fails when a build does it another way: then its code is to be read, or the call gets its wipe back.
set -eu
here=$(cd "$(dirname "$0")" && pwd); bad=0
for lib in "$@"; do
    t=$(mktemp -d); lib=$(cd "$(dirname "$lib")" && pwd)/$(basename "$lib"); (cd "$t" && llvm-ar x "$lib")
    for o in "$t"/*; do llvm-objdump -d -r --no-show-raw-insn "$o" 2>/dev/null || true; done > "$t.dis"
    echo "== $lib"; python3 "$here/loads.py" "$t.dis" || bad=1
    rm -rf "${t:?}" "$t.dis"
done
exit $bad
