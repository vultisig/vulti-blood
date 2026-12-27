#!/bin/sh
# stage.sh W UPSTREAM: a workspace in the new folder W with iroh's QUIC, our tls and mlkem, and upstream's `verify`
# (for the tests) from its checkout UPSTREAM at v0.0.23, and the program `tool`. Then, in W: blood test --release bquic, relay,
# blood build iroh_try.main -o TOOL
set -eu
here=$(cd "$(dirname "$0")/../../.." && pwd)
[ ! -e "$1" ] || { echo "$1 is there already" >&2; exit 1; }
mkdir -p "$1/net" "$1/verify"
cp -r "$here/blood/net/iroh/quic" "$1/bquic"; cp -r "$here/blood/net/tls" "$1/net/tls"; cp -r "$here/blood/net/secure" "$1/net/secure"
# The exporter, until it is in blood/net.
[ -f "$1/net/tls/exporter.blood" ] || patch -s -d "$1/net" -p3 < "$here/reports/net/iroh/exporter/tls.patch"
cp -r "$here/blood/mlkem" "$1/mlkem"
rm -f "$1"/net/tls/hybrid_tests.blood "$1"/mlkem/*_tests.blood
git -C "$2" archive v0.0.23 pkg/verify | tar x --strip-components=2 -C "$1/verify"
rm -f "$1"/verify/*_tests.blood "$1"/verify/verify_walks.blood
printf 'Package {\n    name: "verify"\n    caps: []\n}\n' > "$1/verify/package.blood"
sed -i 's#path: "../../tls"#path: "../net/tls"#; s#path: "../../../mlkem"#path: "../mlkem"#; s#name: "verify", source: .Blood#name: "verify", source: .Path { path: "../verify" }#' "$1/bquic/package.blood"
cp -r "$here/blood/net/iroh/relay" "$1/relay"; cp -r "$here/blood/net/iroh/link" "$1/link"; rm -f "$1"/net/secure/*_tests.blood; cp -r "$here/checks/net/iroh/tool" "$1/tool"
sed -i 's#path: "../../../../blood/net/iroh/quic"#path: "../bquic"#; s#path: "../../../../blood/net/tls"#path: "../net/tls"#; s#path: "../../../../blood/net/iroh/relay"#path: "../relay"#; s#path: "../../../../blood/net/secure"#path: "../net/secure"#; s#path: "../../../../blood/net/iroh/link"#path: "../link"#' "$1/tool/package.blood"
sed -i 's#path: "../../#path: "../net/#' "$1/link/package.blood"
printf 'Workspace {\n    toolchain: "0.0.23"\n    members: ["bquic", "net/tls", "mlkem", "verify", "tool", "relay", "link", "net/secure"]\n}\n' > "$1/workspace.blood"
