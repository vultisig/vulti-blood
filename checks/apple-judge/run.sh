#!/bin/sh
# run.sh [SED_SCRIPT]      ui_shell/judge.blood on Linux, over stand-ins for Apple's functions: its rules, and that it lets go of everything once. SED_SCRIPT:
# a broken copy, which has to fail. Apple's own answer: `judge HOST CERT.der,...` of ui_shell's probe, on a Mac. Blood 0.0.23 on PATH.
set -eu
here=$(cd "$(dirname "$0")" && pwd); root=$(cd "$here/../.." && pwd); w=$(mktemp -d); trap 'rm -rf "$w"' EXIT
export BLOOD_TOOLCHAIN_AUTO=0 BLOOD_OFFLINE=1; mkdir "$w/ui_shell" "$w/judged"
cp "$root/blood/ui_shell/judge.blood" "$w/ui_shell/"
if [ -n "${1:-}" ]; then sed -i "$1" "$w/ui_shell/judge.blood"; ! cmp -s "$w/ui_shell/judge.blood" "$root/blood/ui_shell/judge.blood" || { echo "the edit changed nothing"; exit 2; }; fi
sed 's/"dlsym"/"stand_find"/' "$root/blood/ui_shell/cf.blood" > "$w/ui_shell/cf.blood"
sed -i '/@target(os: "macos")/d' "$w"/ui_shell/*.blood
cp "$here/main.blood" "$w/judged/"; cp "$here/apple.c" "$w/ui_shell/"
names=$(grep -oh ' = "[A-Za-z_]*"$' "$w"/ui_shell/*.blood | cut -d'"' -f2 | sort -u)
# What the judge does not use answers nothing.
for n in $names; do case $n in memcpy) ;; *) grep -q "[ *]$n(" "$here/apple.c" || echo "long $n(void) { return 0; }" ;; esac; done > "$w/ui_shell/rest.c"
list=$(for n in $names; do printf '"%s", ' "$n"; done)
printf 'Package {\n    name: "ui_shell"\n    caps: []\n    ffi: Ffi { linux: Link { c_sources: ["apple.c", "rest.c"] }, symbols: [%s"stand_*"] }\n}\n' "$list" > "$w/ui_shell/package.blood"
printf 'Package {\n    name: "judged"\n    caps: [.Stdio]\n    deps: [Dep { name: "ui_shell", allow_ffi: true }]\n    ffi: Ffi { symbols: ["stand_*"] }\n}\n' > "$w/judged/package.blood"
echo 'Workspace { members: ["ui_shell", "judged"] }' > "$w/workspace.blood"
cd "$w"; blood build judged.main.main -o "$w/judged-run" > "$w/log" 2>&1 || { grep -v '^ *$' "$w/log" | head -40; exit 2; }
"$w/judged-run"
