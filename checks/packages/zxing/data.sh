#!/bin/sh
# data.sh OUT SEED COUNT: made-up data to the readers behind the pictures,
# the original's and the port's.
set -eu
here=$(cd "$(dirname "$0")" && pwd); out=$1; d=$out/data-$2; export PYTHONDONTWRITEBYTECODE=1 PYTHONPATH="$here"
python3 "$here/data.py" make "$2" "$3" "$d"
java -Dfile.encoding=UTF-8 -cp "$out/zx.jar:$out/original.jar" com.vulti.checks.MainKt data "$d" "$d.answers" 2>/dev/null
python3 "$here/data.py" check "$out/${LIB:-libzxing.so}" "$d" "$d.answers"
