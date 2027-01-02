#!/bin/sh
# On a Mac: reads the pictures that Linux made, makes its own, and leaves those to take back. TEST KEYS ONLY.
#   checks/picture-across/mac.sh <folder of mac/blood-ffi/build.sh -o> <a new folder> [how many, 24]
set -eu
here=$(cd "$(dirname "$0")" && pwd); lib=$(cd "$1" && pwd); mkdir "$2"; t=$(cd "$2" && pwd); n=${3:-24}
cc -O2 -Wall -I"$lib" "$here/cross.c" "$lib/libvulti_blood.a" -o "$t/cross" -lm -lpthread
mkdir "$t/linux" "$t/own" "$t/own-jpeg" "$t/back"
for p in "$here"/pictures/*.jpg "$here"/pictures/*.png; do b=$(basename "$p"); sips -s format bmp "$p" --out "$t/linux/${b##*.}-${b%.*}.bmp" > /dev/null; done
echo "made on Linux, read here:"; "$t/cross" read "$t/linux" || bad=1
"$t/cross" write "$t/own" mac 0 "$n" | tee "$t/back/numbers.txt"
echo "made here, read here:"; "$t/cross" read "$t/own" || bad=1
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
echo "made here, through a JPEG of 60, read here:"; "$t/cross" read "$t/own-jpeg" || bad=1
echo "To take back: $t/back ($(du -sh "$t/back" | cut -f1))"; [ -z "${bad:-}" ] && echo "as expected" || { echo "NOT as expected"; exit 1; }
