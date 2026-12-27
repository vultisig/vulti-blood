#!/bin/sh
# draw.sh OUT SEED COUNT: texts made into codes by the original and the port;
# with a fourth word, their times too.
set -eu
here=$(cd "$(dirname "$0")" && pwd); out=$1; d=$out/draw-$2; export PYTHONDONTWRITEBYTECODE=1 PYTHONPATH="$here"
J="java -Dfile.encoding=UTF-8 -cp $out/zx.jar:$out/original.jar com.vulti.checks.MainKt"
rm -rf "$d.high"
python3 "$here/draw.py" make "$2" "$3" "$d"
$J draw "$d" "$d.answers" 2>/dev/null
python3 "$here/draw.py" check "$out/${LIB:-libzxing.so}" "$d" "$d.answers"
if [ -d "$d.high" ]; then $J read "$d.high/list" "$d.high/answers" 2>/dev/null; python3 "$here/draw.py" high "$d"; fi
if [ $# -gt 3 ]; then $J drawtime "$d" /dev/null > "$d.times" 2>/dev/null; python3 "$here/draw.py" time "$out/libzxing.so" "$d" "$d.times"; fi
