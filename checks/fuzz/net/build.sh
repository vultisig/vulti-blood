#!/bin/sh
# Builds the fuzzer of the network packages: checks/fuzz/net/build.sh [--asan] -> target/fuzz/net or net-asan.
# Wants Blood 0.0.23 (the packages' own) on the path, clang 18 with its runtimes, and the network once for upstream's `cbor`.
# FZ_EDIT='sed script' FZ_FILE=blood/net/bonjour/dns.blood: a broken copy.
set -eu
here=$(cd "$(dirname "$0")" && pwd); root=$(cd "$here/../../.." && pwd); out=${FZ_OUT:-$root/target/fuzz}; name=net san=
[ "${1:-}" != --asan ] || { name=net-asan; san=address,; }
export PATH="$PATH:$HOME/.blood/bin" BLOOD_TOOLCHAIN_AUTO=0 BLOOD_CC="$here/../fzclang" BLOOD_CACHE_DIR=${BLOOD_CACHE_DIR:-$HOME/.cache/vb-fuzz-net}
# Another Blood (0.0.27): FZ_CBOR=<its pkg/cbor> beside the packages, as blood/ui_app/workspace.sh has it, for the lock is 0.0.23's.
[ -n "${FZ_CBOR:-}" ] || case "$(blood --version)" in "blood 0.0.23"*) ;; *) echo "net/build: needs blood 0.0.23, not $(blood --version)" >&2; exit 1 ;; esac
stage=$out/$name-stage; rm -rf "${stage:?}/cbor"; mkdir -p "$out"; "$root/checks/net/tailcat/stage.sh" "$stage"
rm -rf "${stage:?}/net_fuzz"; mkdir "$stage/net_fuzz"; rm "$stage"/blood/net/bonjour/tool.blood "$stage"/blood/net/derp/tool.blood "$stage"/blood/net/tcp6/tool.blood; cp "$here/package.blood" "$here/net_fuzz.blood" "$stage/net_fuzz/"
# Files of packages that would bring sockets or a window with them: their own text, under another name.
as() { sed -E "s/^namespace .*/namespace net_fuzz.$1/; s/dbus\.wire\./net_fuzz.wire./g; s/key_shares\.sjson\./net_fuzz.sjson./g; s/^sjson\./net_fuzz.sjson./" > "$stage/net_fuzz/$1.blood"; }
part() { awk -v from="$2" 'index($0, from) == 1 { on = 1 } on { print } on && (/^}/ || /^[^ ].*}$/) { exit }' "$root/$1"; }
{ cat "$root/blood/net/libtailcat/proxy.blood"; part blood/net/libtailcat/text.blood "fn digit("; } | as proxy; as wire < "$root/linux/ui_shell/dbus/wire.blood"; as sjson < "$root/blood/sjson/sjson.blood"
{ echo "namespace x"; echo "const MAX_FRAME: u64 = 1 << 20"; grep "^pub const RAW: u8" "$root/blood/net/road/way.blood"; part blood/net/road/way.blood "pub fn frame("; part blood/net/road/pipe.blood "struct Tcp {"; part blood/net/road/pipe.blood "fn frames("; } | sed "s/road\.way\.frame(/frame(/" | as frames
{ echo "namespace x"; echo "pub struct Bad {}"; echo "fn bad(_s: str) -> Bad { Bad {} }"; L=blood/ui_app/core/link.blood; part $L "pub struct In"; part $L "pub fn read("; part $L "pub fn In.whole"; } | sed 's/app.call.Fault/Bad/' | as hello
{ echo "namespace x"; part blood/net/iroh/app/app.blood "pub fn parse("; } | as irohaddress
# iroh's packages lie a folder deeper: beside the others, without their tests, and QUIC with a door for the fuzzer.
for q in relay:iroh_relay quic:bquic node:iroh_node stream:iroh_stream link:iroh_link app:iroh_app page:iroh_page; do cp -r "$root/blood/net/iroh/${q%:*}" "$stage/blood/net/${q#*:}"; done
Q=$stage/blood/net/bquic; T=blood/net/iroh/quic/connection_random_tests.blood
{ cat "$here/iroh/quic_door.blood"; for f in most_unread check_streams check_sizes; do part $T "priv fn $f("; echo; done; } > "$Q/door.blood"
rm -f "$Q"/*_tests.blood "$Q"/tls/*_tests.blood "$stage"/blood/net/iroh_relay/*_tests.blood
sed -i 's#path: "../../tls"#path: "../tls"#; s#path: "../../../mlkem"#path: "../../mlkem"#; /test_caps/d; /test_deps/d' "$Q/package.blood"
for q in node stream link app page; do f=$stage/blood/net/iroh_$q/package.blood; rm -f "$stage/blood/net/iroh_$q"/*_tests.blood; sed -i 's#path: "../\.\./#path: "../#; /test_caps/d; /test_deps/d; s#path: "../\(node\|stream\|relay\|link\)"#path: "../iroh_\1"#; s#path: "../quic"#path: "../bquic"#' "$f"; done
cp "$here/iroh/page_door.blood" "$stage/blood/net/iroh_page/door.blood"; cp "$here/iroh/engine_door.blood" "$stage/blood/net/iroh_app/door.blood"
# Small buffers, so that a few KB fill them: nothing else of the node is changed.
sed -i 's/limits: bquic.Limits { bidi_streams: \([01]\), uni_streams: 0 }/limits: bquic.Limits { bidi_streams: \1, uni_streams: 0, stream_window: 4000, connection_window: 8000, send_buffer: 2000, max_window: 0 }/' "$stage/blood/net/iroh_app/engine.blood"
[ "$(grep -c 'send_buffer: 2000' "$stage/blood/net/iroh_app/engine.blood")" = 2 ] || { echo "net/build: the node's limits are written otherwise now"; exit 1; }
echo 'Workspace { members: ["blood/xchacha", "blood/mlkem", "blood/net/*", "net_fuzz"] }' > "$stage/workspace.blood"
[ -z "${FZ_CBOR:-}" ] || { cp -r "$FZ_CBOR" "$stage/cbor"; rm -f "$stage/package.lock" "$stage/blood/net/tcaddr/package.lock"; sed -i 's#name: "cbor", source: .Blood#name: "cbor"#' "$stage/blood/net/tcaddr/package.blood"; sed -i 's#"net_fuzz"#"cbor", "net_fuzz"#' "$stage/workspace.blood"; }
if [ -n "${FZ_EDIT:-}" ]; then cp "$stage/$FZ_FILE" "$stage/before"; sed -i "$FZ_EDIT" "$stage/$FZ_FILE"; ! cmp -s "$stage/before" "$stage/$FZ_FILE" || { echo "the edit changed nothing"; exit 1; }; fi
cd "$stage/net_fuzz"; [ -n "${FZ_CBOR:-}" ] || (cd "$stage" && blood pkg fetch > "$out/$name.log" 2>&1) || { cat "$out/$name.log"; exit 1; }
blood build net_fuzz --release --emit staticlib ${san:+--asan} -o "$out/$name.a" >> "$out/$name.log" 2>&1 || { head -60 "$out/$name.log"; exit 1; }
clang -O2 -g -fsanitize=${san}fuzzer "$here/net.c" "$out/$name.a" -o "$out/$name" -lm -lpthread -ldl
echo "built $out/$name"
[ -z "${FZ_TWIN:-}" ] || {
    # The originals in Go, pinned by twin/go.mod: tailcat v0.8.0's clone (FZ_TWIN), the rest from the module proxy, checked against go.sum.
    rm -rf "$stage/twin"; cp -r "$here/twin" "$stage/twin"; sed -i "s|=> ../src|=> $FZ_TWIN|" "$stage/twin/go.mod"
    (cd "$stage/twin" && go build -tags "$(cat "$FZ_TWIN/build-tags.txt")" -buildmode=c-archive -o "$out/twin.a" .) > "$out/twin.log" 2>&1 || { tail -20 "$out/twin.log"; exit 1; }
    clang -O2 -g -DTWIN -fsanitize=fuzzer "$here/net.c" "$out/$name.a" "$out/twin.a" -o "$out/twin" -lm -lpthread -ldl -lresolv
    echo "built $out/twin"
}
