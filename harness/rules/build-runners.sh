#!/bin/bash
# build-runners.sh OUT TREE NEW
# Builds the apps' small rules as the sources in TREE (a `git archive` of a
# commit) have them, unmodified, under OUT: rules.jar (the whole Kotlin engine,
# CardScan.kt and ../kotlin/Main.kt) and swift-on, swift-off (all of
# Shared/Core and ../swift/main.swift). NEW is 1 for a tree whose rules are the
# core's behind the switch. What AppModel.swift and CodeLinkViews.swift have of
# them is cut out of TREE, unchanged, into a class with stand-ins.
set -euo pipefail
here="$(cd "$(dirname "$0")" && pwd)"
out="$1"; src="$2"; new="$3"
mkdir -p "$out/gen"
(cd "$src" && . scripts/env.sh && CARGO_TARGET_DIR="$out/target" cargo build --offline --release -j 6 -p vulti-ffi)
cp "$out/target/release/libvulti_ffi.dylib" "$out/target/release/libvulti_ffi.a" "$out/"

cut_out() {
  awk -v start="$2" -v file="$1" '
    !on && index($0, start) == 1 { found++; print; match($0, /^ */); indent = RLENGTH; on = 1; next }
    on { print; match($0, /^ */); if (RLENGTH == indent && $0 ~ /^ *\}/) { on = 0; print "" } }
    END { if (found != 1) { print "build-runners: " found+0 " of \"" start "\" in " file > "/dev/stderr"; exit 1 } }' "$1"
}
ui="$src/apple/Shared/UI"
{
  echo "import Foundation"
  echo "final class AppModel {"
  echo "    var codeImport: CodeImportState?; var error: String?; var contents = Held(); var device: Saved? = Saved()"
  cut_out "$ui/AppModel.swift" "    struct CodeImportState"
  [ "$new" = 1 ] || cut_out "$ui/AppModel.swift" "    private static func codeKey("
  echo "    @discardableResult"
  cut_out "$ui/AppModel.swift" "    func addImportCode("
  cut_out "$ui/AppModel.swift" "    func applyCodeImport("
  echo "}"
  cut_out "$ui/CodeLinkViews.swift" "enum CodeMatch {"
} > "$out/gen/Model.swift"

kt="$src/android/vault/src"
jna="${VB_JNA:-${VULTI_REPO:-$(git -C "$(dirname "$0")" rev-parse --show-toplevel)/../vulti}/bindings/kotlin-smoke/lib/jna-5.17.0.jar}"
kotlinc -nowarn -jvm-target 17 -include-runtime -cp "$jna" -d "$out/rules.jar" \
  "$src/bindings/kotlin/uniffi/vulti_ffi/vulti_ffi.kt" "$kt"/main/java/com/vulti/engine/*.kt "$kt/main/java/com/vulti/app/CardScan.kt" "$kt"/rust/off/*.kt "$here/kotlin/Main.kt" &
a=$!
bi="${VB_IOS:-/Users/dev/Dev/Vulti/vulti-new/bindings/ios}"
for m in on off; do
  flag=; [ $m = on ] && flag="-DVULTI_RUST"
  [ "$new" = 1 ] && flag="$flag -DNEW"
  swiftc -O -wmo -num-threads 4 $flag -swift-version 5 -suppress-warnings -target arm64-apple-macosx14.0 -module-name Runner -o "$out/swift-$m" \
    -I "$src/bindings/swift" -Xcc -fmodule-map-file="$src/bindings/swift/vulti_ffiFFI.modulemap" \
    $(find "$src/apple/Shared/Core" -name '*.swift') "$out/gen/Model.swift" "$here/swift/main.swift" "$src/bindings/swift/vulti_ffi.swift" \
    "$out/libvulti_ffi.a" -framework Security -framework CoreFoundation -framework SystemConfiguration -framework Network -lresolv
done
wait $a
