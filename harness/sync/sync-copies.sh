#!/bin/sh
# blood/sync stands on other Blood packages as COPIES in namespaces of its own
# (Blood takes no path out of a package). The sources are read-only here: edit
# them there, then run this.
#
#   harness/sync/sync-copies.sh           write the copies
#   harness/sync/sync-copies.sh --check   say which differ, and fail
#
# blood/vault's own files, and all that blood/vault copies, go under
# `sync.vault`. The second are made from the packages they come from (shares
# with its P-384 and its JSON reader, seal3, vault3, pqid, merge, sites...) by
# the rules of harness/vault/sync-copies.sh, which is run here into a folder
# of its own: so there is one list of rules, and a source changed since
# blood/vault was synced shows here too. login_page is CHANGED by
# login_page_patch.py (its Blood source is of an older Rust).
set -eu
cd "$(dirname "$0")/../.."
check=${1:-}
d=blood/sync
tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT
put() {
    # $1 source, $2 copy; the copy's text on stdin
    { printf '// A COPY of %s (harness/sync/sync-copies.sh): edit the source.\n' "$1"; cat; } > "$tmp/new"
    touch "$tmp/made/$(basename "$2")"
    if [ "$check" = --check ]; then
        cmp -s "$tmp/new" "$2" || { echo "sync-copies: $2 is not a copy of $1" >&2; : > "$tmp/bad"; }
    else
        cp "$tmp/new" "$2"
    fi
}
under_sync() { sed -e 's/^namespace vault/namespace sync.vault/' -e '/^namespace/!{/^ *\/\//!s/\bvault\./sync.vault./g;}' "$1"; }
mkdir "$tmp/vault" "$tmp/made"
sed -e "s#^d=blood/vault\$#d=$tmp/vault#" -e 's#^cd "$(dirname "$0")/../.."$##' harness/vault/sync-copies.sh > "$tmp/rules.sh"
grep -q "^d=$tmp/vault" "$tmp/rules.sh" || { echo "sync-copies: harness/vault/sync-copies.sh is not as expected" >&2; exit 1; }
sh "$tmp/rules.sh"
for f in "$tmp"/vault/*.blood; do
    from=$(sed -n '1s/.*A COPY of \([^ ]*\) .*/\1/p' "$f")
    under_sync "$f" | sed 1d | put "$from" "$d/v_$(basename "$f")"
done
for f in labels credential public session upstream error; do
    under_sync "blood/vault/$f.blood" | put "blood/vault/$f.blood" "$d/v_$f.blood"
done
for f in quick_host text; do
    sed -e "s/^namespace login_page\.$f\$/namespace sync.login_page.$f/" -e 's/login_page\.text\./sync.login_page.text./g' \
        "blood/login_page/$f.blood" | put "blood/login_page/$f.blood" "$d/lp_$f.blood"
done
sed -e 's/^namespace login_page$/namespace sync.login_page/' \
    -e 's/login_page\.text\./sync.login_page.text./g; s/login_page\.quick_host\./sync.login_page.quick_host./g; s/login_page\.health_url\./sync.login_page.health_url./g' \
    blood/login_page/login_page.blood | python3 -I harness/sync/login_page_patch.py | put blood/login_page/login_page.blood "$d/login_page.blood"
# A copy nothing makes any more.
for f in $(grep -l '^// A COPY of' "$d"/*.blood); do
    [ -e "$tmp/made/$(basename "$f")" ] && continue
    if [ "$check" = --check ]; then echo "sync-copies: $f is a copy no rule makes" >&2; : > "$tmp/bad"; else rm "$f"; fi
done
# (A file, not a variable: `put` runs at the end of a pipe, in a shell of its
# own, and what it sets there is gone.)
[ ! -e "$tmp/bad" ]
