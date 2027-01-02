#!/bin/sh
set -eu
here=$(cd "$(dirname "$0")" && pwd)
tmp=$(mktemp -d "${TMPDIR:-/tmp}/ocr-models.XXXXXX")
trap 'rm -rf "$tmp"' EXIT
javac -d "$tmp" "$here/../java/com/vulti/blood/OcrModels.java" "$here/OcrModelsTest.java"
java -ea -cp "$tmp" com.vulti.blood.OcrModelsTest "$tmp/private" "$here/../../ocr"
