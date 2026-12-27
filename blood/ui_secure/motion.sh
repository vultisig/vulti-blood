#!/bin/sh
# Whether pages, sheets and swaps leave anything of a secret behind: motion/lock_tests.blood beside the toolkit's own tests.
#   BLOOD_SRC=<clone of vultisig/blood with vulti/ui-motion> [LOCK_PATCH=<patch>] motion.sh [broken]
# `broken` changes one line at a time, and one of the tests must notice.
set -eu
here=$(cd "$(dirname "$0")" && pwd); : "${BLOOD_SRC:?}"
work=$(mktemp -d); trap 'rm -rf "$work"' EXIT
(cd "$BLOOD_SRC" && git archive HEAD) | tar -xf - -C "$work"; cd "$work"
[ -z "${LOCK_PATCH:-}" ] || patch -s -p1 < "$LOCK_PATCH"
cp "$here/motion/lock_tests.blood" pkg/ui/
[ "${1:-}" = broken ] || { blood test pkg/ui/lock_tests.blood pkg/ui/pages_tests.blood; exit; }
bad=0; by=pkg/ui/lock_tests.blood
broke() { # name, file, perl expression
    cp "$2" kept; perl -0pi -e "$3" "$2"
    if cmp -s "$2" kept; then echo "FAIL $1: the line to break was not found"; bad=1
    elif blood test $by > log 2>&1; then echo "FAIL $1: not noticed"; bad=1
    elif grep -q 'refused=0' log; then echo "PASS $1: $(grep -m1 -oE '(lock|secret_residue)_tests.blood:[0-9]+' log)"
    else echo "FAIL $1: it does not compile"; grep -m3 rejected log; bad=1; fi
    mv kept "$2"
}
T=pkg/ui/slab/turns.blood M=pkg/ui/slab/motion.blood
broke never-bare       $T 's/(fn leaves_bare\([^\n]*\n)/$1    if decl.len() < 1000000u64 { return false }\n/'
broke door-only        $T 's/        if !still \{ return true \}/        if !still \&\& t.now.find(decl.id, o.place) is .Some(_) { return true }/'
broke key-is-enough    $T 's/if n\.private && decl\.id/if decl.id/'
broke messages-only    $M 's/let bare = prev\.turns\.len\(\) > 0u64 && /let bare = turned \&\& /'
broke all-of-the-page  $T 's/let end = if bare \{ r \+ 1u64 \} else/let end = if false { r + 1u64 } else/'
broke old-ghosts-stay  $M 's/        if bare \{ break \}\n//'
# The frame before the last one is searched for by the toolkit's own residue tests, not by these.
by=pkg/ui/secret_residue_tests.blood
broke forgets-too-late pkg/ui/window/forget.blood 's/    std\.crypto\.Wipe\.wipe_in_place\(mut w\.slab\.prev\.fade_bytes\)\n//'
by=pkg/ui/lock_tests.blood
broke letters-for-dots pkg/ui/view.blood 's/            let dots = secret_filler\(len\)\n/            let dots = "hunter-7431"[i..i + 1u64]\n/'
exit $bad
