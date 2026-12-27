#!/bin/sh
# read.sh OUT SEED COUNT: pictures of codes to the original and to the port;
# every answer of every call must be the same, "none" too.
set -eu
here=$(cd "$(dirname "$0")" && pwd); out=$1; d=$out/pictures-$2; rm -rf "$d"; mkdir -p "$d"
J="java -Dfile.encoding=UTF-8 -Djava.awt.headless=true -Xmx2g -cp $out/zx.jar:$out/original.jar com.vulti.checks.MainKt"
$J make "$2" "$3" "$d/codes" 2>/dev/null; python3 -I "$here/pictures.py" "$d/codes" "$d" "$2"
$J read "$d/list" "$d/answers" 2>/dev/null
PYTHONDONTWRITEBYTECODE=1 PYTHONPATH="$here" python3 "$here/read.py" "$out/${LIB:-libzxing.so}" "$d"
