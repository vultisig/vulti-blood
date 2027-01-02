#!/bin/sh
# On a Mac, or there in the iPhone simulator that is booted: reads the pictures of a folder, makes its own, and leaves those to take back. TEST KEYS ONLY.
#   checks/picture-across/mac.sh <folder of mac/blood-ffi/build.sh -o> <a new folder> [how many, 24]
#   checks/picture-across/mac.sh simulator <a new folder> [how many, 24]       builds the simulator's library itself
# PICTURES: the folder to read, as `back/` of another run or branch vulti-wip/picture-across has it; else pictures/ beside this, if it is there.
set -eu
here=$(cd "$(dirname "$0")" && pwd); from=${PICTURES:-$here/pictures}; mkdir "$2"; t=$(cd "$2" && pwd); n=${3:-24}
if [ "$1" = simulator ]; then who=iphone run="xcrun simctl spawn ${SIMULATOR:-booted}" lib=$t/library
    "$here/../../mac/blood-ffi/build.sh" --target ios-sim-arm64 -o "$lib"
    set -- xcrun -sdk iphonesimulator clang -target arm64-apple-ios17.4-simulator
else who=mac run= lib=$(cd "$1" && pwd); set -- cc; fi
"$@" -O2 -Wall -I"$lib" "$here/cross.c" "$lib/libvulti_blood.a" -o "$t/cross" -lm -lpthread
cross() { $run "$t/cross" "$@"; }
mkdir "$t/given" "$t/own" "$t/own-jpeg" "$t/back"
for p in "$from"/*.jpg "$from"/*.png; do [ -f "$p" ] || continue; b=$(basename "$p"); sips -s format bmp "$p" --out "$t/given/${b##*.}-${b%.*}.bmp" > /dev/null; done
if ls "$t/given"/*.bmp > /dev/null 2>&1; then echo "given, read here:"; cross read "$t/given" || bad=1; else echo "no pictures were given"; fi
cross write "$t/own" $who 0 "$n" | tee "$t/back/numbers.txt"
echo "made here, read here:"; cross read "$t/own" || bad=1
# sips reads no PPM: a BMP of it first.
python3 - "$t/own" <<'P'
import pathlib, struct, sys
for p in pathlib.Path(sys.argv[1]).glob('*.ppm'):
    _, size, _, px = p.read_bytes().split(b'\n', 3); w, h = map(int, size.split()); row = (3 * w + 3) // 4 * 4; out = bytearray(row * h)
    for y in range(h):
        s = px[3 * w * y:3 * w * (y + 1)]; r = bytearray(row); r[0:3 * w:3], r[1:3 * w:3], r[2:3 * w:3] = s[2::3], s[1::3], s[0::3]; out[row * (h - 1 - y):row * (h - y)] = r
    p.with_suffix('.bmp').write_bytes(b'BM' + struct.pack('<IHHI', 54 + len(out), 0, 0, 54) + struct.pack('<IiiHHIIiiII', 40, w, h, 1, 24, 0, len(out), 2835, 2835, 0, 0) + out)
P
i=0
for p in "$t/own"/*.bmp; do b=$(basename "${p%.bmp}")
    sips -s format jpeg -s formatOptions 90 "$p" --out "$t/back/$b.jpg" > /dev/null; [ $i -ge 3 ] || sips -s format png "$p" --out "$t/back/$b.png" > /dev/null; i=$((i + 1))
    sips -s format jpeg -s formatOptions 60 "$p" --out "$t/own-jpeg/$b.jpg" > /dev/null; sips -s format bmp "$t/own-jpeg/$b.jpg" --out "$t/own-jpeg/$b.bmp" > /dev/null; rm "$t/own-jpeg/$b.jpg"
done
echo "made here, through a JPEG of 60, read here:"; cross read "$t/own-jpeg" || bad=1
echo "To take back: $t/back ($(du -sh "$t/back" | cut -f1))"; [ -z "${bad:-}" ] && echo "as expected" || { echo "NOT as expected"; exit 1; }
