#!/bin/sh
# Proves the harness can fail: builds deliberately broken copies of blood/quick
# outside the repository's sources and runs the tests against each. Every one
# must be caught.
#   harness-quick/broken.sh <scratch folder> [copy ...]
# VQ_PERCENT (default 2) of the differential counts.
set -eu
here=$(cd "$(dirname "$0")" && pwd)
scratch=$1; shift
[ $# -gt 0 ] || set -- dst step short_blob whole_code merge_passkey boundary extra_operation slot_key utf8 site_digits site_hex site_capital site_fourth site_group site_hundred site_space site_empty short_cloned title_cloned ecdh_not_cleared hosts_unsorted names_unsorted slots_unsorted file_name_left label_moved label_key_left files_unsorted rebuild_not_covered code_any_host code_older code_host_stays code_host_unread
export VQ_PERCENT="${VQ_PERCENT:-2}" VQ_DYLIB=0
edit() { # file, old, new: the old text must be there once
    python3 - "$src/$1" "$2" "$3" <<'PY'
import sys
p, old, new = sys.argv[1:]
s = open(p).read()
assert s.count(old) == 1, (p, old, s.count(old))
open(p, "w").write(s.replace(old, new))
PY
}
missed=0
for name in "$@"; do
    src=$scratch/$name/quick
    rm -rf "$scratch/$name/quick"; mkdir -p "$src"
    cp "$here"/../blood/quick/*.blood "$src"
    case $name in
        dst) edit quick.blood 'vulti/quick/v1/P256_XMD' 'vulti/quick/v2/P256_XMD' ;;
        step) edit quick.blood 'const SLOT_STEP: u64 = 16' 'const SLOT_STEP: u64 = 8' ;;
        short_blob) edit quick.blood 'if blob.len() < NONCE_LEN + AEAD_TAG { fail .Decrypt }' 'if blob.len() < NONCE_LEN + AEAD_TAG { fail .Malformed }' ;;
        whole_code) edit quick.blood 'for c in mut named { keep_quick_code(mut c.totp) }' '' ;;
        merge_passkey) edit quick.blood 'creds[i].username == replacing && creds[i].passkey.is_none()' 'creds[i].username == replacing' ;;
        boundary) edit quick.blood '(4 + json + BUCKET - 1) / BUCKET * BUCKET' '(4 + json + BUCKET) / BUCKET * BUCKET' ;;
        extra_operation) edit build.blood '        if holds(names, g.by_name[ni].name) { continue }
' '' ;;
        slot_key) edit quick.blood 'fn Slot.wipe(mut s: Slot) { std.mem.volatile_zero(mut s.key) }' 'fn Slot.wipe(mut s: Slot) { s.tag = "" }' ;;
        utf8) edit sjson.blood 'whole = passed_over(src, at)' 'whole = std.json.scan_string_span(src, at, .Replace)' ;;
        # The site rules' one look at each byte, and the addresses without vectors.
        site_digits) edit sites.blood 'address: other || !letters,' 'address: other,' ;;
        site_hex) edit sites.blood "number: from < b.len() && b[from] >= '0'" "number: from < b.len() && b[from] > '0'" ;;
        site_capital) edit sites.blood '            capital = true' '' ;;
        site_fourth) edit sites.blood 'n > 255 || front >= 3' 'n > 255 || front >= 2' ;;
        site_group) edit sites.blood 'mut rest[..7 - head]' 'mut rest[..8 - head]' ;;
        site_hundred) edit sites.blood 'if n >= 100 {' 'if n > 100 {' ;;
        site_space) edit sites.blood 'b > 0x20 && b < 0x7F' 'b > 0x20' ;;
        site_empty) edit sites.blood 'if i == from { empty = true }' '' ;;
        # A copy whose short texts lie in it, so that a move leaves them behind.
        short_cloned) edit entry.blood '    let out = std.text.with_capacity(s.len() + 1)
    out.push(s)
    out
' '    std.text.concat(s, "")
' ;;
        title_cloned) edit build.blood 'return quick.entry.own(named)' 'return named.to_owned()' ;;
        ecdh_not_cleared) edit p256_point.blood '    if clear_ecdh() != 0 { fail .BadPoint }
' '' ;;
        # A rebuild puts things in order once, at the end.
        hosts_unsorted) edit build.blood '    g.settle_hosts()
' '' ;;
        names_unsorted) edit build.blood '    g.settle_names()
' '' ;;
        slots_unsorted) edit quick.blood '    new.sort_by(|a, b| std.text.cmp(a.tag, b.tag))
' '' ;;
        # A file's name and label, which a store keeps, left where they were.
        file_name_left) edit quick.blood '    if move old is .Some(x) {
        let it = move x
        std.text.zeroize(mut it)
    }
' '' ;;
        label_moved) edit build.blood 'g.by_name.push(NameSlot { name: move k, rows: [] })' 'g.by_name.push(NameSlot { name: k.clone(), rows: [] })' ;;
        label_key_left) edit build.blood '    for n in mut g.by_name { std.text.zeroize(mut n.name) }
' '' ;;
        # A label's slot is looked for in the last one alone, for they come sorted.
        files_unsorted) edit build.blood '    files.sort_by(|a, b| std.text.cmp(a.0, b.0))
' '' ;;
        # Whose code an ask is for, and the whole host that says it (tests/released.rs).
        code_any_host) edit quick.blood 'if all[i] == site { return .Some(i) }' 'return .Some(i)' ;;
        code_older) edit quick.blood 'if k.is_none() && one { k = .Some(0) }' 'if k.is_none() { k = .Some(0) }' ;;
        code_host_stays) edit quick.blood '                creds[i].code_host = ""
' '' ;;
        code_host_unread) edit quick.blood '    c.code_host = text_or_empty(m[7])?
' '' ;;
        # A copy of a slot's key in the rebuild's own frame, as Blood 0.0.27 leaves one by itself, and nothing over it. `rebuild_covered` is the same with what is
        # there against it: not one of the broken copies, it has to be green.
        rebuild_not_covered|rebuild_covered)
            edit build.blood '    store.many()
' '    store.many()
    let room: [u8; 32] = [0; 32]
'
            edit build.blood '            name_slot(z, mut slot)
' '            name_slot(z, mut slot)
            for i in 0..32 { room[i] = slot.key[i] }
'
            edit build.blood '    store.settle()
    if decoys > 0 {' '    store.settle()
    let _ = room[(7u64).black_box() % 32].to_u64().black_box()
    if decoys > 0 {'
            [ $name = rebuild_covered ] || edit build.blood '    defer { let _ = overwrite_stack().black_box() }
' '' ;;
        none) ;;
        *) echo "no such copy: $name" >&2; exit 2 ;;
    esac
    VQ_SRC=$src VQ_OUT=$scratch/$name/lib "$here/build-blood.sh" > "$scratch/$name/build.txt" 2>&1 || { echo "$name: DOES NOT BUILD"; tail -5 "$scratch/$name/build.txt"; missed=1; continue; }
    (cd "$here" && VQ_BLOOD_LIB_DIR=$scratch/$name/lib cargo test --offline --locked --no-fail-fast -- --nocapture --test-threads=1) > "$scratch/$name/test.txt" 2>&1 && caught=no || caught=yes
    if ! grep -q '^test result:' "$scratch/$name/test.txt"; then echo "$name: THE TESTS DID NOT RUN"; missed=1; continue; fi
    echo "$name: caught=$caught by: $(sed -n 's/^    \([a-z0-9_]*\)$/\1/p' "$scratch/$name/test.txt" | sort -u | tr '\n' ' ')"
    grep -Eo '[a-z_]+: cases=[0-9]+ compared=[0-9]+ mismatches=[1-9][0-9]*' "$scratch/$name/test.txt" | sed 's/^/    /' || true
    [ $caught = yes ] || missed=1
done
exit $missed
