#!/bin/bash
# pictures.sh PROGRAM      pictures_win.blood and c/pictures.c over the files in pictures/ (make.py made them). PROGRAM: keys-port.exe, or on Linux a script that
# starts it under Wine, with WINE=1: Wine has no PDF reader, turns no colours and does not say how a camera was held, so those lines are left out.
set -u; here=$(cd "$(dirname "$0")" && pwd); p=$1 good=0 bad=0; if [ -n "${WINE:-}" ]; then f="Z:$here/pictures"; else f=$(cygpath -m "$here/pictures"); fi
is() { if [ "$3" = "$2" ]; then echo "ok   $1"; good=$((good + 1)); else echo "FAIL $1: \"${3:0:300}\", not \"$2\""; bad=$((bad + 1)); fi; }
ask() { "$p" pictures "$@" 2> /dev/null | tr -d '\r'; }
is "what is clear lies on white" "4x2 ff0000 7fff7f ffffff 0a141e bfbfbf ffffff c86432 010203" "$(ask at "$f/clear.png" 100 '0,0;1,0;2,0;3,0;0,1;1,1;2,1;3,1')"
is "a palette, one colour of it clear" "3x1 ff0000 00ff00 ffffff" "$(ask at "$f/palette.png" 100 '0,0;1,0;2,0')"
is "of two codes in a photo the 2FA setup's" "otpauth://totp/Example:ann?secret=JBSWY3DPEHPK3PXP&issuer=Example" "$(ask code "$f/codes.jpg")"
is "no code, no picture, half a picture, an empty file" "no no no no" "$(: > "$here/pictures/empty.tmp"; ask code "$f/no-code.jpg" code "$f/words.txt" at "$f/cut.jpg" 0 '0,0' code "$f/empty.tmp" | paste -sd' '; rm "$here/pictures/empty.tmp")"
# What the released app opens too: a JPEG that breaks off, as far as it goes, and a picture of 108 million points.
python3 -I - "$here/pictures" <<'P'
import struct, sys, zlib
d = sys.argv[1]; b = open(d + "/codes.jpg", "rb").read(); open(d + "/half.tmp", "wb").write(b[:len(b) // 2])
part = lambda k, v: struct.pack(">I", len(v)) + k + v + struct.pack(">I", zlib.crc32(k + v)); z = zlib.compressobj(1)
rows = b"".join(z.compress((b"\0" + b"\0" * 750 + b"\xff" * 750) * 1000) for _ in range(9)) + z.flush()
open(d + "/large.tmp", "wb").write(b"\x89PNG\r\n\x1a\n" + part(b"IHDR", struct.pack(">IIBBBBB", 12000, 9000, 1, 3, 0, 0, 0)) + part(b"PLTE", bytes([255, 0, 0, 0, 255, 0])) + part(b"IDAT", rows) + part(b"IEND", b""))
P
is "a JPEG that breaks off opens as far as it goes" "$(ask at "$f/codes.jpg" 1100 '5,5;600,20')" "$(ask at "$f/half.tmp" 1100 '5,5;600,20')"
is "a picture of 108 million points opens, made smaller" "2000x1500 ff0000 00ff00" "$(ask at "$f/large.tmp" 2000 '500,700;1500,700')"
rm "$here/pictures/half.tmp" "$here/pictures/large.tmp"
is "and is made smaller until it fits" "1 0" "$(ask photo "$f/codes.jpg" 60000 | tee /dev/stderr | grep -c ', fits, tells nothing$') $(ask photo "$f/codes.jpg" 60000 | grep -c '^1100x')"
is "a photo that cannot fit, and what is none" "too large no" "$(ask photo "$f/codes.jpg" 100 photo "$f/words.txt" 9999 | paste -sd' ')"
is "a picture as a PNG and back is the same" "apart by at most 0 apart by at most 0" "$(ask again "$f/codes.jpg" again "$f/clear.png" | paste -sd' ')"
is "a key hidden in a picture is found in the JPEG and in the PNG of it" "found found" "$(ask hidden)"
O='otpauth://totp/Example:ann?secret=JBSWY3DPEHPK3PXP&issuer=Example' E='https://example.com/menu'
got=$(VULTI_TEST_KEYS=1 VULTI_TEST_CAMERA="$f/codes.jpg" ask camera); got=${got//$O/a code}; is "a camera that is played sees a code, once, and again when it is opened again" "saw a code; saw a code;" "${got//$E/a code}"
is "one with no code before it, and where there is none" "saw nothing; saw nothing; none; none;" "$(VULTI_TEST_KEYS=1 VULTI_TEST_CAMERA="$f/no-code.jpg" ask camera) $(ask camera)"
is "without test keys nothing is played" "none; none;" "$(VULTI_TEST_CAMERA="$f/codes.jpg" ask camera)"
if [ -z "${WINE:-}" ]; then
n=0; for o in 1 2 3 4 5 6 7 8; do got=$(ask at "$f/held-$o.jpg" 100 '8,8;56,8;8,40;56,40'); python3 - "$got" <<'P' && n=$((n + 1)) || echo "  held $o: $got"
import sys
a = sys.argv[1].split(); want = ["ff0000", "00ff00", "0000ff", "ffffff"]
near = lambda x, y: all(abs(int(x[i:i + 2], 16) - int(y[i:i + 2], 16)) <= 3 for i in (0, 2, 4))
sys.exit(not (a[0] == "64x48" and len(a) == 5 and all(near(x, y) for x, y in zip(a[1:], want))))
P
done; is "a photo is upright, however the camera was held" 8 $n
is "its longest side at most what is asked, and never larger than it was" "1000x4 64x48 32x24" "$(ask at "$f/long.jpg" 1000 '0,0' at "$f/held-1.jpg" 5000 '0,0' at "$f/held-6.jpg" 32 '0,0' | cut -d' ' -f1 | paste -sd' ')"
is "a photo to keep is upright and says nothing of its maker" "400x300, fits, tells nothing" "$(ask photo "$f/held.jpg" 26214400)"
    is "a profile that is sRGB's own changes nothing" "64x48 ff0000 00ff00 0000ff ffffff" "$(ask at "$f/srgb.png" 100 '8,8;56,8;8,40;56,40')"
    is "a PDF's first page, on white, and sharp enough to fill the window whatever is asked for" "1600x800 ff0000 ffffff" "$(ask page "$f/page.pdf" 560 '400,400;1200,400')"
    is "one with a password, and what is no PDF" "no no" "$(ask page "$f/locked.pdf" 600 '0,0' page "$f/words.txt" 600 '0,0' | paste -sd' ')"
fi
echo "$good good, $bad bad"; [ $bad = 0 ]
