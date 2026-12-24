#!/bin/sh
# The Blood modules as one shared library for Android arm64-v8a, and the Kotlin
# bindings: build-desktop.sh, which has the options and the notes, for that one
# target. Android's x86_64 and armeabi-v7a (the watch) get none: Blood 0.0.22
# has no such target, and the app goes on with the code it had.
#
#   scripts/build-android.sh [--into <vulti checkout>]
set -eu
export VB_OUT="${VB_OUT:-$(cd "$(dirname "$0")/.." && pwd)/target/android}"
exec "$(dirname "$0")/build-desktop.sh" "$@" android-arm64
