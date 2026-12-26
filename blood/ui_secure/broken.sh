#!/bin/sh
# Wrong copies of the toolkit: each has one line changed, and one of its tests must notice.
#   BLOOD_SRC=<clone of vultisig/blood at vulti/ui-secure, with no changes> broken.sh [name...]
set -eu
: "${BLOOD_SRC:?}"; unset BLOOD_STD_STORE
work=$(mktemp -d); trap 'rm -rf "$work"' EXIT
(cd "$BLOOD_SRC" && git archive HEAD) | tar -xf - -C "$work"
cd "$work"; git init -q .; git add -A; git -c user.name=x -c user.email=x@example.invalid commit -qm x
bad=0
broke() { # name, file, perl expression, test file
    [ -z "$names" ] || case " $names " in *" $1 "*) ;; *) return 0 ;; esac
    git checkout -q -- .
    perl -0pi -e "$3" "$2"
    git diff --quiet && { echo "FAIL $1: the line to break was not found"; bad=1; return 0; }
    if blood test "$4" > log 2>&1; then echo "FAIL $1: not noticed"; bad=1
    elif grep -q 'refused=0' log; then echo "PASS $1: $(grep -m1 -oE '\(pkg/ui/[a-z_]*_tests.blood:[0-9]+\)|at pkg/ui/[a-z_]*_tests.blood:[0-9]+' log)"
    else echo "FAIL $1: it does not compile"; grep -m3 rejected log; bad=1; fi
}
names=$*
R=pkg/ui/secret_residue_tests.blood T=pkg/ui/secret_tests.blood S=pkg/ui/secret.blood F=pkg/ui/slab/field.blood
broke no-wipe-on-clear    $S 's/(fn secret_cell_clear\(mut c: SecretCell\) \{\n)    std\.mem\.volatile_zero\(mut c\.room\)\n/$1/' $R
broke no-wipe-of-inlet    $S 's/(    c\.used = used\n)    std\.mem\.volatile_zero\(mut c\.inlet\)\n/$1/' $R
broke no-wipe-of-commit   $F 's/(std\.num\.min<u64>\(got, ui\.SECRET_CAP\)\]\)\n)    std\.mem\.volatile_zero\(mut buf\)\n/$1/' $R
broke no-wipe-of-paste    $F 's/(else \{ 0u64 \}\n)    std\.mem\.volatile_zero\(mut buf\)\n/$1/' $R
broke no-wipe-of-scratch  pkg/ui/window/shell.blood 's/std\.crypto\.Wipe\.wipe_in_place\(mut sh\.secret_scratch\) \}/sh.secret_scratch.clear() }/' $R
broke no-wipe-of-deleted  $S 's/        std\.mem\.volatile_zero\(mut rest\)\n/        let _ = rest\n/' $R
broke secret-in-tree      pkg/ui/view.blood 's/let dots = secret_filler\(len\)/let dots = t.with_bytes(|b: [u8]| -> str { std.text.from_utf8_lossy(b[from.to_u64()..(from + len).to_u64()]) }) ?? ""/' $T
broke copies-the-dots     $F 's/    if f\.secret is \.Some\(_\) \{ return \.None \}\n//' $T
broke composes            $F 's/    if f\.secret is \.Some\(_\) \{ return w\.eph\.clear_preedit\(\) \}\n//' $T
broke not-secure          $F 's/shown\.ime_cursor\.active = ui\.IME_SECURE/shown.ime_cursor.active = 1u32/' $T
broke text-to-input-method $F 's/if f\.secret is \.None \&\& !is_secure_node\(decl, f\.node\) \{/if true {/' $T
broke not-described       pkg/ui/view.blood 's/    v\.describe_secure_field\(label\)\n    if reveal/    if reveal/' $T
broke measured-in-order   pkg/ui/view.blood 's/(    let one: \[u8; 1\] = \[32u8\]\n)    for c in 32u8\.\.127u8 \{[^\n]*\n/$1/' $T
broke revealed-as-one-run pkg/ui/gpu/encode.blood 's/push_revealed\(decl, i\.to_u32\(\), al_enum, tr\.w \/ zoom, wide_field, zoom, shown_run, mut fb\)/false/' $T
broke stale-change        $S 's/rev != b\.cells\[i\]\.line\.rev/rev > b.cells[i].line.rev/' $T
[ $bad = 0 ] && echo "all noticed" || exit 1
