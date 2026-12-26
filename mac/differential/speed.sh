#!/bin/sh
# The app's calls, Blood beside vulti-ffi: examples/speed.rs. On a machine that does nothing else.
#   mac/differential/speed.sh <folder of blood-ffi/build.sh -o> [part of a row's name]
# CARGO_TARGET_DIR, or <repo>/target/mac-speed.
set -eu
here=$(cd "$(dirname "$0")" && pwd); lib=$(cd "$1" && pwd); shift
export CARGO_TARGET_DIR=${CARGO_TARGET_DIR:-$here/../../target/mac-speed}
cc -O2 -c -I"$lib" "$here/speed/shim.c" -o "$lib/shim.o"; rm -f "$lib/libspeed_shim.a"; ar rcs "$lib/libspeed_shim.a" "$lib/shim.o"
cd "$here"; cargo rustc --release --locked --offline --example speed -- --cfg speed -L "$lib" -l static=speed_shim -l static=vulti_blood -l m >&2
exec "$CARGO_TARGET_DIR/release/examples/speed" "$@"
