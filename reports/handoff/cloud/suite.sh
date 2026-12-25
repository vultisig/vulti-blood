#!/bin/bash
# suite.sh <worktree> <label> <part...>   parts: rust release bindings repeat native desktop-on desktop-off android-on android-off engine-on engine-off
# Linux cloud machine (tools from the "vulti" environment, /opt/vt). Logs to $VB_OUT/<label>-<part>.log, one status line per part in <label>.status. Never stops at a failure.
# release: the workspace tests as the Mac ran them. bindings: CI's "Bindings match the core". repeat: agent_tools.rs and AgentRotationTest, N times each (10); bindings and repeat want native first.
# TAILCAT=1: native also builds libtailcat, which clones it from GitHub and fetches its Go modules; no suite here needs it.
W=$1; L=$2; shift 2
H=$(cd "$(dirname "$0")" && pwd)
S=${VB_OUT:-/tmp/vulti-suite}; mkdir -p "$S"
. /opt/vt/env.sh
export LC_ALL=${LC_ALL:-C.UTF-8} # the container has no locale: Java 17 would read and write ASCII
cd "$W" || exit 1
st() { echo "$1 exit=$2 $(date -u +%H:%M)" >> "$S/$L.status"; }
for p in "$@"; do
  log="$S/$L-$p.log"
  case $p in
    rust)
      cargo fmt --all --check > "$S/$L-fmt.log" 2>&1; st fmt $?
      cargo clippy --locked --workspace --all-targets -- -D warnings > "$S/$L-clippy.log" 2>&1; st clippy $?
      cargo test --locked --workspace --no-fail-fast > "$log" 2>&1; st rust-test $?
      cargo test --locked -p vulti-core --test convergence -- --ignored > "$S/$L-conv.log" 2>&1; st convergence $? ;;
    release)
      cargo test --locked --release --workspace --no-fail-fast > "$log" 2>&1; st release-test $? ;;
    bindings)
      k=$(mktemp -d)
      { cargo run --locked -q -p vulti-ffi --features cli --bin uniffi-bindgen -- generate --library target/debug/libvulti_ffi.so --language kotlin --out-dir "$k" --no-format &&
        sh scripts/guard-kotlin-handles.sh "$k/uniffi/vulti_ffi/vulti_ffi.kt" &&
        sha256sum "$k/uniffi/vulti_ffi/vulti_ffi.kt" bindings/kotlin/uniffi/vulti_ffi/vulti_ffi.kt &&
        diff -q "$k/uniffi/vulti_ffi/vulti_ffi.kt" bindings/kotlin/uniffi/vulti_ffi/vulti_ffi.kt; } > "$log" 2>&1; st bindings $? ;;
    repeat)
      for i in $(seq ${N:-10}); do
        cargo test --locked -p vulti-core --test agent_tools > "$S/$L-agent_tools-$i.log" 2>&1; st agent_tools-$i $?
        for sw in on off; do
          (cd desktop && xvfb-run -a ./gradlew test --tests '*AgentRotationTest' --no-daemon --rerun -Pvulti.rust=$sw) > "$S/$L-rotation-$sw-$i.log" 2>&1; st rotation-$sw-$i $?
          rm -rf "$S/$L-rotation-$sw-$i-results"; cp -r desktop/build/test-results/test "$S/$L-rotation-$sw-$i-results" 2>/dev/null
        done
      done ;;
    native)
      { cargo build --locked -p vulti-ffi -p vulti-relay && cargo build --locked --release -p vulti-ffi -p vulti-relay &&
        mkdir -p desktop/native/linux-x86-64 desktop/appResources/linux-x64 &&
        cp target/release/libvulti_ffi.so desktop/native/linux-x86-64/ && cp target/release/vulti-relay desktop/appResources/linux-x64/ &&
        mkdir -p bindings/kotlin-smoke/lib && cp /opt/vt/jna-5.17.0.jar bindings/kotlin-smoke/lib/ &&
        { [ -z "$TAILCAT" ] || sh scripts/build-tailcat.sh host; }; } > "$log" 2>&1; st native $? ;;
    desktop-on|desktop-off)
      sw=${p#desktop-}
      (cd desktop && xvfb-run -a ./gradlew test --no-daemon --rerun -Pvulti.rust=$sw) > "$log" 2>&1; st $p $?
      rm -rf "$S/$L-$p-results"; cp -r desktop/build/test-results/test "$S/$L-$p-results" 2>/dev/null ;;
    android-on|android-off)
      sw=${p#android-}
      bash "$H/onnx-stub.sh" "$W" >> "$S/$L-onnx-stub.log" 2>&1 # a stand-in the unit tests compile against, if the real one is not there
      (cd android && ./gradlew :vault:testDebugUnitTest --no-daemon --rerun -Pvulti.rust=$sw -x :vault:checkNativeLibs) > "$log" 2>&1; st $p $?
      rm -rf "$S/$L-$p-results"; cp -r android/vault/build/test-results "$S/$L-$p-results" 2>/dev/null ;;
    engine-on|engine-off)
      sw=${p#engine-}
      bad=0; : > "$log"
      for e in all retireddecoy item; do
        VULTI_RUST=$sw sh android/engine-test/run.sh $([ $e = all ] || echo $e) >> "$log" 2>&1; r=$?; [ $r = 0 ] || bad=1
        echo "== $e exit=$r" >> "$log"
      done; st $p $bad ;;
  esac
done
echo "DONE $(date -u +%H:%M)" >> "$S/$L.status"
