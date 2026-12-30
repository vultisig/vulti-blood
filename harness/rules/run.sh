#!/bin/bash
# run.sh OUT EACH: EACH cases a rule through the six runners that
# build-runners.sh made in OUT/base and OUT/new, and where they differ.
set -euo pipefail
o="$1"; rules="$o/release/rules"; jna="${VB_JNA:-${VULTI_REPO:-$(git -C "$(dirname "$0")" rev-parse --show-toplevel)/../vulti}/bindings/kotlin-smoke/lib/jna-5.17.0.jar}"
(cd "$o/base/src" && . scripts/env.sh && command -v java > "$o/java")
java="$(cat "$o/java")"
"$rules" gen "$o/cases" "$2"
kt() { "$java" -cp "$o/$1/rules.jar:$jna" -Djna.library.path="$o/$1" -Dvulti.test=1 -Dvulti.rust="$2" MainKt "$3" "$o/cases" ${4:-}; }
kt base off run "$o/kt-base" & kt new on run "$o/kt-on" & kt new off run "$o/kt-off" & wait
"$o/base/swift-off" run "$o/cases" "$o/sw-base" & "$o/new/swift-on" run "$o/cases" "$o/sw-on" & "$o/new/swift-off" run "$o/cases" "$o/sw-off" & wait
for p in "kt-base sw-base" "kt-base kt-off" "sw-base sw-off" "kt-base kt-on" "sw-base sw-on" "kt-on sw-on"; do
  set -- $p; echo "=== $1 and $2"; "$rules" diff "$o/cases" "$o/$1" "$o/$2" "${SHOW:-0}"
done
