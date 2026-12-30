#!/bin/sh
# blood/sshroot uses the primitives of blood/p256 and blood/frost as COPIES
# in a namespace of its own (Blood takes no path out of a package): edit the
# sources there, then run this.
#
#   harness/sshroot/sync-copies.sh           write the copies
#   harness/sshroot/sync-copies.sh --check   say which differ, and fail
#
# The copies are the sources but for: the namespace; and, in frost.blood,
# two parts left out, which this package has in their real place or must
# not have at all:
#   * `Nonces.export_for_harness` / `restore_for_harness`: with them gone,
#     nothing in this package can write nonces anywhere or make them from
#     bytes, so "nonces sign once" holds for every caller of the package;
#   * "the core's moved keys" (tweak, moved, public_key, key_package): they
#     are vulti-core's frost.rs, ported in root.blood.
set -eu
cd "$(dirname "$0")/../.."
bad=0
put() {
    if [ "${3:-}" = --check ]; then
        cmp -s "$2.new" "$2" || { echo "sync-copies: $2 is not a copy of $1" >&2; bad=1; }
        rm "$2.new"
    else
        mv "$2.new" "$2"
    fi
}
for f in mont params point ecdsa; do
    src=blood/p256/$f.blood; dst=blood/sshroot/p256_$f.blood
    { echo "// A COPY of $src (harness/sshroot/sync-copies.sh): edit there."
      sed 's/^namespace p256$/namespace sshroot.p256/' "$src"; } > "$dst.new"
    put "$src" "$dst" "${1:-}"
done
for f in field scalar edwards frost; do
    src=blood/frost/$f.blood; dst=blood/sshroot/frost_$f.blood
    [ $f != frost ] || dst=blood/sshroot/frost.blood
    { echo "// A COPY of $src (harness/sshroot/sync-copies.sh): edit there."
      awk '
        /^\/\/\/ FOR THE DIFFERENTIAL HARNESS ONLY/ { skip = 1 }
        /^\/\/ -+ the core.s moved keys/ { gone = 1 }
        gone { next }
        skip { if ($0 == "}") { skip = 0; getline; if ($0 != "") print }; next }
        { print }
      ' "$src" | perl -pe 's/^namespace frost/namespace sshroot.frost/; s/(?<![\w.])frost\.(field|scalar|edwards)\b/sshroot.frost.$1/g'
    } > "$dst.new"
    put "$src" "$dst" "${1:-}"
done
exit $bad
