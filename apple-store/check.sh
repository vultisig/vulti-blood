#!/bin/sh
# check.sh [VULTI]      apple-store/privacy.py on made-up bundles: what it has to write, and what it has to refuse; with VULTI, the usage strings against the released app's.
# The programs in the bundles are real ones for iOS, compiled and linked here: clang-18, ld64.lld-18, llvm-strip-18, llvm-lipo-18. What the real apps call: checks/notices/linked.sh
# (their libraries), and each iPhone build, which writes its manifests and checks them.
set -eu
here=$(cd "$(dirname "$0")" && pwd); d=$(mktemp -d "${TMPDIR:-/tmp}/privacy.XXXXXXXX"); trap 'rm -rf "$d"' EXIT; bad=0 n=0; export PYTHONDONTWRITEBYTECODE=1
p() { python3 "$here/privacy.py" "$@" > "$d/said" 2>&1; }
ok() { n=$((n + 1)); what=$1; shift; "$@" || { echo "apple-store: NO: $what" >&2; sed 's/^/    /' "$d/said" >&2; bad=$((bad + 1)); }; }
no() { ! "$@"; }
program() { # FILE CALLS STRINGS
    { for c in $2; do echo "extern int $c(void);"; done; echo "int go(void) { int n = 0;"; for c in $2; do echo "n += $c();"; done; echo "return n; }"
      i=0; for s in $3; do i=$((i + 1)); echo "__attribute__((used)) const char s$i[] = \"$s\";"; done; } > "$d/a.c"
    clang-18 --target=arm64-apple-ios17.4 -w -c "$d/a.c" -o "$d/a.o"
    ld64.lld-18 -arch arm64 -platform_version ios 17.4 17.4 -dylib -undefined dynamic_lookup -o "$1" "$d/a.o"; }
bundle() { mkdir -p "$1"; printf '<?xml version="1.0"?><plist version="1.0"><dict><key>CFBundleExecutable</key><string>x</string></dict></plist>' > "$1/Info.plist"; program "$1/x" "$2" "$3"; }
has() { grep -q "$2" "$1/PrivacyInfo.xcprivacy"; }

a=$d/A.app; bundle "$a" "fstat getattrlistbulk mach_absolute_time puts" ""
ok "it is written" p write "$a"; ok "and is right" p check "$a"
ok "files" has "$a" C617.1; ok "the clock" has "$a" 35F9.1; ok "no settings" no has "$a" UserDefaults; ok "no picked files" no has "$a" 3B52.1; ok "no disk" no has "$a" DiskSpace
llvm-strip-18 -x "$a/x"; ok "a stripped program says the same" p check "$a"
bundle "$d/B.app" "lstat" "UIDocumentPickerViewController NSUserDefaults"; p write "$d/B.app"; ok "a file the person picked" has "$d/B.app" 3B52.1; ok "settings" has "$d/B.app" CA92.1; ok "not the group's" no has "$d/B.app" 1C8F.1
bundle "$d/C.app" "fstat" "NSUserDefaults initWithSuiteName:"; p write "$d/C.app"; ok "the group's settings" has "$d/C.app" 1C8F.1
bundle "$d/D.app" "puts" ""; ok "nothing called" p write "$d/D.app"; ok "an empty list" has "$d/D.app" '<array/>'; ok "is right" p check "$d/D.app"
bundle "$d/E.app" "fstat __getdirentries64" ""; ok "a private function is refused" no p write "$d/E.app"
bundle "$d/F.app" "statfs" ""; ok "a call without a reason is refused" no p write "$d/F.app"
bundle "$d/G.app" "puts" "activeInputModes"; ok "the keyboards too" no p write "$d/G.app"

b=$d/N.app; bundle "$b" "fstat" ""; p write "$b"; bundle "$b/Frameworks/L.framework" "lstat" ""; ok "a library in it without a manifest" no p check "$b"; p write "$b/Frameworks/L.framework"; ok "with one" p check "$b"
sed -i.was '/C617.1/d' "$b/Frameworks/L.framework/PrivacyInfo.xcprivacy"; ok "a reason taken out" no p check "$b"; mv "$b/Frameworks/L.framework/PrivacyInfo.xcprivacy.was" "$b/Frameworks/L.framework/PrivacyInfo.xcprivacy"
cp "$a/PrivacyInfo.xcprivacy" "$d/more"; cp "$b/PrivacyInfo.xcprivacy" "$d/own"; cp "$d/more" "$b/PrivacyInfo.xcprivacy"; ok "one that declares more than is called" no p check "$b"
sed 's/<false\/>/<true\/>/' "$d/own" > "$b/PrivacyInfo.xcprivacy"; ok "one that says it tracks" no p check "$b"; cp "$d/own" "$b/PrivacyInfo.xcprivacy"
bundle "$b/Watch/W.app" "fstat" ""; cp "$d/more" "$b/Watch/W.app/PrivacyInfo.xcprivacy"; ok "the released watch app's may declare more" p check "$b"
program "$b/Watch/W.app/x" "fstat" "NSUserDefaults"; ok "but not less" no p check "$b"
clang-18 --target=arm64_32-apple-watchos10.0 -w -c "$d/a.c" -o "$d/w32.o"; llvm-lipo-18 -create "$a/x" "$d/w32.o" -output "$d/fat"
ok "two processors in one file" p calls "$d/fat"; ok "the calls of the one" grep -q mach_absolute_time "$d/said"; ok "and of the other" grep -q NSUserDefaults "$d/said"
[ -z "${1:-}" ] || python3 "$here/make.py" "$1" --check || bad=$((bad + 1))
echo "apple-store: checks=$n faults=$bad"; [ "$bad" -eq 0 ]
