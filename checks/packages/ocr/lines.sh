#!/bin/sh
# lines.sh APP OUT SEED COUNT: the same photos to the app's own code (with the
# real ONNX Runtime behind it) and to the port; every line must be the same.
set -eu
here=$(cd "$(dirname "$0")" && pwd); app=$1; out=$2; d=$out/photos-$3; rm -rf "$d"; mkdir -p "$d"
python3 -I "$here/photos.py" "$d" "$3" "$4" "$app/android/vault/src/androidTest/assets/sample.jpg"
ls "$d"/*.raw | ORT_DISABLE_TELEMETRY=1 xargs -P 3 -n $(( ($4 + 2) / 3 )) java -Xmx2g "-Dort=python3 $here/ortserve.py" -cp "$out/paddle.jar" com.vulti.app.MainKt lines "$app/android/vault/src/main/assets" 2>"$d/java.log" || { cat "$d/java.log"; exit 1; }
PYTHONPATH="$here:${PYTHONPATH:-}" python3 "$here/lines.py" "$app" "$out/${LIB:-libocr.so}" "$d"
