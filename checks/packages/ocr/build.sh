#!/bin/sh
# build.sh APP OUT: the port as a C library, and the app's own PaddleOcr.kt
# (from the clone APP, unchanged) as a program. Needs blood and kotlinc.
set -eu
here=$(cd "$(dirname "$0")" && pwd); app=$1; out=$2; mkdir -p "$out"; out=$(cd "$out" && pwd)
(cd "$here/../../../blood/pkg_ocr" && blood build . --emit cdylib --release -o "$out/libocr.so") &
kotlinc -nowarn "$here"/kotlin/*.kt "$app/android/vault/src/main/java/com/vulti/app/PaddleOcr.kt" -include-runtime -d "$out/paddle.jar"
wait
