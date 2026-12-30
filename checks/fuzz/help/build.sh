#!/bin/sh
# Builds the helpers' fuzzer: checks/fuzz/help/build.sh -> target/fuzz/help. Blood 0.0.22. harness/helpers
# names vultisig/vulti by a path of the Mac: here it is taken from where it is published, read only.
set -eu
here=$(cd "$(dirname "$0")" && pwd); root=$(cd "$here/../../.." && pwd); out=${FZ_OUT:-$root/target/fuzz}
export PATH="$PATH:$HOME/.blood/bin" BLOOD_TOOLCHAIN_AUTO=0 BLOOD_OFFLINE=1 BLOOD_CC="$here/../fzclang" BLOOD_CACHE_DIR=${BLOOD_CACHE_DIR:-$HOME/.cache/vb-fuzz-help}
stage=$out/help-stage; mkdir -p "$out"; rm -rf "${stage:?}"; mkdir -p "$stage/help_fuzz"
cp -r "$root/blood/helpers/agent" "$root/blood/helpers/relay" "$stage/"; rm -rf "$stage"/*/.blood
echo 'Workspace { members: ["agent", "relay", "help_fuzz"] }' > "$stage/workspace.blood"
cat > "$stage/help_fuzz/package.blood" <<'P'
Package {
    name: "help_fuzz"
    caps: [.Process, .Clock, .Env]
    ffi: Ffi { symbols: ["fz_*", "vb_agent_*", "vh_agent_*", "vb_desk_*"] }
    deps: [Dep { name: "relay", source: .Path { path: "../relay" }, caps: [.Process, .Clock, .Env] }]
}
P
cat > "$stage/help_fuzz/help_fuzz.blood" <<'P'
namespace help_fuzz

@export("fz_member")
pub fn fz_member(key: [u8], b: [u8], mut out: [u64]) -> i32 {
    let .Some(r) = relay.member(std.bytes.to_str(key) ?? "", b) else { return -1 }
    out[0] = r.from
    out[1] = r.to
    1
}
P
(cd "$stage/help_fuzz" && blood build help_fuzz --release --emit staticlib --rt-prefix fzr -o "$out/help-relay.a") > "$out/help.log" 2>&1 || { tail -20 "$out/help.log"; exit 1; }
(cd "$stage/agent" && blood build agent --release --emit staticlib -o "$out/help-agent.a") >> "$out/help.log" 2>&1 || { tail -20 "$out/help.log"; exit 1; }
CARGO_NET_GIT_FETCH_WITH_CLI=true GIT_CONFIG_COUNT=1 GIT_CONFIG_KEY_0="url.https://github.com/vultisig/vulti.insteadOf" GIT_CONFIG_VALUE_0="file:///Users/dev/Dev/Vulti/vulti" \
    CARGO_TARGET_DIR=$root/target/fuzz-help cargo build --release --manifest-path "$here/Cargo.toml" > "$out/help-rust.log" 2>&1 || { grep -A8 '^error' "$out/help-rust.log"; exit 1; }
clang++ -fsanitize=fuzzer "$root/target/fuzz-help/release/libvb_fuzz_help.a" "$out/help-agent.a" "$out/help-relay.a" -o "$out/help" -lm -lpthread -ldl
echo "built $out/help"
