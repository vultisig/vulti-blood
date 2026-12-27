#!/bin/sh
# compare.sh OUT CORPUS SCRATCH: the pictures of a corpus's `modules` and `round` to the real ZXing and to the port, by checks/packages/zxing's own
# reader: every answer of every call the same, "none" too. OUT: what checks/packages/zxing/build.sh made.
set -eu
here=$(cd "$(dirname "$0")" && pwd); zx=$here/../../packages/zxing; d=$3/pictures; rm -rf "${d:?}"; mkdir -p "$d/p"
for t in modules round; do FZ=$t FZ_PICTURES=$d/p "$here/../../../target/fuzz/pkg" -runs=0 "$2/$t" > "$d/$t.log" 2>&1; done
ls "$d/p" | sed "s|^|$d/p/|" > "$d/list"
java -Dfile.encoding=UTF-8 -Djava.awt.headless=true -Xmx2g -cp "$1/zx.jar:$1/original.jar" com.vulti.checks.MainKt read "$d/list" "$d/answers" 2>/dev/null
echo "$(wc -l < "$d/list") pictures"
PYTHONDONTWRITEBYTECODE=1 PYTHONPATH="$zx" python3 "$zx/read.py" "$1/libzxing.so" "$d"
