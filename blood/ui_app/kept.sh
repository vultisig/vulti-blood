#!/bin/sh
# kept.sh <name> <the workspace's folder> <the command ...>      runs the command, unless the SAME command over the SAME inputs has ended green before.
# For the gate's parts that only compile and run nothing (the Mac's and the Windows app to IR, Android's and the iPhone's types): `--emit ir` and
# `check` take nothing from a BLOOD_DB (by design, 0.0.23 to 0.0.27: compiler/drive/session/execute.blood), so each cost 2 to 5 minutes at every push,
# changed or not (reports/speed-of-work). NEVER for a command that runs a test or a program: what such a one says depends on more than its inputs.
#   The command is run in the directory kept.sh is called in. Its inputs are all in the key, by content:
#     the compiler (its bytes) and what it says of itself; the std store (BLOOD_STD_STORE, every file); every file of the workspace as it is assembled,
#     the toolkit's with it (.blood/ left out: that is Blood's own); the command, word for word (target, flags, output); the directory it is run in,
#     against the workspace; VB_KIND, VB_FOR, VB_TRIAL, VB_DRY_RUN, BLOOD_CC, BLOOD_RELEASE_CC, BLOOD_LIBLLVM, BLOOD_JOBS; the libLLVM this system offers;
#     this script.
#   Only green is remembered, after the command has ended, in one line written whole or not at all; an entry that is not exactly that line counts as none.
#   A remembered verdict says so, with the time it was compiled at, and never looks like a run: the caller shows the line.
#   VB_DB=off (the slow gate, a nightly run, any run that must stand by itself): nothing is read and nothing is written.
#   Where: beside the stores of db.sh (VB_DB, by default ~/.cache/vulti-blood-db), under kept/. An entry nothing has used for VB_DB_DAYS (7) days goes.
set -eu
name=${1:?the name}; ws=${2:?the workspace}; shift 2; [ $# -gt 0 ] || { echo "kept: no command" >&2; exit 2; }
run() { "$@"; }
[ "${VB_DB:-}" != off ] || { run "$@"; exit $?; }
if command -v sha256sum > /dev/null; then sha() { sha256sum; }; elif command -v shasum > /dev/null; then sha() { shasum -a 256; }; else run "$@"; exit $?; fi
here=$(cd "$(dirname "$0")" && pwd); root=${VB_DB:-$HOME/.cache/vulti-blood-db}/kept
key() {
    echo "kept 1 $name"
    sha < "$(command -v blood)"; blood --version
    for a in "$@"; do printf 'arg %s\n' "$a"; done
    (cd "$ws" && pwd -P); pwd -P
    for v in VB_KIND VB_FOR VB_TRIAL VB_DRY_RUN BLOOD_CC BLOOD_RELEASE_CC BLOOD_LIBLLVM BLOOD_JOBS BLOOD_STD_STORE; do eval "printf '%s=%s\n' $v \"\${$v-<unset>}\""; done
    ls /usr/lib/llvm-*/lib/libLLVM*.so* /usr/lib/*/libLLVM*.so* /opt/homebrew/opt/llvm*/lib/libLLVM*.dylib 2> /dev/null || :
    sha < "$here/kept.sh"
    if [ -n "${BLOOD_STD_STORE:-}" ]; then (cd "$BLOOD_STD_STORE" && find . -type f | LC_ALL=C sort | while IFS= read -r f; do printf '%s ' "$f"; sha < "$f"; done); fi
    (cd "$ws" && while IFS= read -r f; do
        if [ -f "$f" ]; then printf '%s ' "$f"; sha < "$f"; else echo "$f gone"; fi; done) < "$list"
}
# The files there are before the command begins; what it writes itself (its output, .blood/) is not an input.
list=$(mktemp); trap 'rm -f "$list"' EXIT
(cd "$ws" && find -L . -path ./.blood -prune -o -type f -print | LC_ALL=C sort) > "$list"   # -L: a link is read as what it leads to
k=$(key "$@" | sha | cut -c1-64)
case "$k" in *[!0-9a-f]*) k= ;; esac; [ ${#k} = 64 ] || { run "$@"; exit $?; }
entry=$root/$name/$k
if [ -f "$entry" ] && [ "$(wc -l < "$entry")" -eq 1 ] && at=$(sed -n "s/^green $k \([0-9TZ:-]*\)\$/\1/p" "$entry") && [ -n "$at" ]; then
    touch "$entry"
    echo "kept: $name NOT compiled now: as compiled at $at, green, with the same compiler, std, command and files ($(echo "$k" | cut -c1-16))"
    exit 0
fi
# Remembered only if every input is, after the command, what it was before: a command that changes its own inputs is not.
rc=0; run "$@" || rc=$?
[ $rc = 0 ] || exit $rc
again=$(key "$@" | sha | cut -c1-64)
if [ "$again" = "$k" ]; then
    mkdir -p "$root/$name"; echo "green $k $(date -u +%Y-%m-%dT%H:%M:%SZ)" > "$entry.$$" && mv "$entry.$$" "$entry"
    find "$root" -type f -mtime +"${VB_DB_DAYS:-7}" -exec rm -f {} + 2> /dev/null || :
fi
exit 0
