#!/bin/sh
# Copies into blood/passkey the sources of other packages it stands on, each
# in a namespace of this package (as scripts/sync-cryp.sh does), so that the
# copies can be made one with their sources later. Edit the source, then run
# this; `--check` says which copy differs, and fails.
#
#   blood/p256/{mont,params,point,ecdsa}.blood  -> p256_*.blood   passkey.p256
#   blood/sjson/sjson.blood, with sjson-passed-over.patch
#                                               -> sjson.blood    passkey.sjson
#   blood/merge/entry.blood                     -> entry.blood    passkey.entry
#   blood/merge/quick.blood, from "IP addresses" on (Rust's IpAddr reader and
#   writer)                                     -> ip.blood       passkey.sites
set -eu
cd "$(dirname "$0")/.."
bad=0
put() {
    if [ "${check:-}" = --check ]; then
        cmp -s "$1.new" "$1" || { echo "sync-copies: $1 is not a copy of its source" >&2; bad=1; }
        rm "$1.new"
    else
        mv "$1.new" "$1"
    fi
}
check=${1:-}
d=blood/passkey
for f in mont params point ecdsa; do
    { echo "// A COPY of blood/p256/$f.blood (harness-passkey/sync-copies.sh): do not edit."
      sed -e 's/^namespace p256$/namespace passkey.p256/' blood/p256/$f.blood; } > $d/p256_$f.blood.new
    put $d/p256_$f.blood
done
{ echo "// A COPY of blood/sjson/sjson.blood (harness-passkey/sync-copies.sh): do not edit."
  sed -e 's/^namespace sjson$/namespace passkey.sjson/' blood/sjson/sjson.blood; } > $d/sjson.blood.new
# One change of this package's own (the source has the same fault, and other
# packages' copies: reports/crypto/passkey.md): a text serde only passes over
# is not checked for UTF-8.
patch -s $d/sjson.blood.new harness-passkey/sjson-passed-over.patch
put $d/sjson.blood
{ echo "// A COPY of blood/merge/entry.blood (harness-passkey/sync-copies.sh): do not edit."
  sed -e 's/^namespace merge\.entry$/namespace passkey.entry/' \
      -e 's/merge\.sjson\./passkey.sjson./g; s/merge\.entry\./passkey.entry./g' blood/merge/entry.blood; } > $d/entry.blood.new
put $d/entry.blood
{ echo "// A COPY of blood/merge/quick.blood from its part \"IP addresses\" on"
  echo "// (harness-passkey/sync-copies.sh): do not edit. Rust's core::net::parser"
  echo "// (\`IpAddr::from_str\`) and \`Display\`, step for step."
  echo "namespace passkey.sites"
  echo
  sed -n '/^\/\/ -* IP addresses$/,$p' blood/merge/quick.blood; } > $d/ip.blood.new
put $d/ip.blood
exit $bad
