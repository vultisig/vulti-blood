#!/bin/sh
# The probes of blood/ui_shell: what the Mac app asks of macOS, from Blood with no Swift.
#   BLOOD_SRC=<clone of vultisig/blood that has release/pins' BLOOD_UI> mac/ui-shell/build.sh [output folder]
# Checks them, runs the tests that need no Mac, and
#   on a Mac (Apple silicon, Xcode's command line tools, Blood 0.0.27) builds <folder>/ui-shell-probe;
#   elsewhere compiles for macos-arm64 and lists what a Mac would still have to link. It cannot run there.
# Nothing is downloaded. The working tree's blood/ui_shell is what is built.
set -eu
here=$(cd "$(dirname "$0")" && pwd); root=$(cd "$here/../.." && pwd); out=${1:-$root/target/ui-shell}
: "${BLOOD_SRC:?a clone of vultisig/blood}"
export BLOOD_TOOLCHAIN_AUTO=0 BLOOD_OFFLINE=1
case "$(blood --version)" in "blood 0.0.27 "*) ;; *) echo "build: needs blood 0.0.27" >&2; exit 1 ;; esac
pkg=$root/blood/ui_shell
# The list the `names` probe looks up must be every constant the sources name.
used=$(cat "$pkg"/[!n]*.blood | grep -v '^ *//' | grep -oE 'c"(k[A-Z]|AV|VN|NS)[A-Za-z0-9]+"' | sort -u)
listed=$(grep -oE 'c"[A-Za-z0-9]+"' "$pkg/names.blood" | sort -u)
[ "$used" = "$listed" ] || { echo "build: names.blood is not the constants in use" >&2; exit 1; }
# Every job must be in the table that the screens are written from.
for j in $(sed -n '/^pub enum Job {/,/^}/p' "$pkg/jobs.blood" | grep -oE '^    [A-Z][A-Za-z]*' ); do
    sed -n '/^| Job |/,/^$/p' "$root/reports/ui/shell-inventory.md" | grep -qE "\`$j[\` ]" || { echo "build: job $j is not in reports/ui/shell-inventory.md" >&2; exit 1; }
done
mkdir -p "$out"; out=$(cd "$out" && pwd); src=$(mktemp -d "$out/src.XXXXXX")
trap 'rm -rf "$src"' EXIT
git -C "$BLOOD_SRC" archive "$(sed -n 's/^BLOOD_UI=//p' "$root/release/pins")" pkg/objc | tar -xf - -C "$src"
mkdir "$src/ui_shell"; cp "$pkg"/*.blood "$src/ui_shell/"
echo 'Workspace { members: ["pkg/objc", "ui_shell"] }' > "$src/workspace.blood"
cd "$src" && blood check ui_shell && blood test ui_shell
if [ "$(uname -s)" = Darwin ]; then
    blood build ui_shell.main --release -o "$out/ui-shell-probe"
    echo "built $out/ui-shell-probe"
    # The program itself, each command that needs no person and changes nothing that stays: none may answer with the help.
    "$here/commands.sh" "$out/ui-shell-probe" "$pkg/main.blood" names enclave extension login lock app settings overwritten
    exit 0
fi
"$here/commands.sh"
# A program for Linux that has this package, as the app's tests do: everything that is a Mac's alone must stay out of it.
mkdir "$src/door_user"
cat > "$src/door_user/package.blood" <<'P'
Package { name: "door_user", entry: "door_user.main", caps: [.Fs, .Stdio], deps: [Dep { name: "ui_shell", allow_ffi: true }], ffi: Ffi {} }
P
cat > "$src/door_user/main.blood" <<'P'
namespace door_user
layer Processes.None: ui_shell.asker.Processes {
    fn on(fd: i32) -> Option<i32> { .None }
    fn about(pid: i32) -> Option<(str, i32)> { .None }
}
fn main() -> u8 needs { std.sys.Stdio } {
    provide { std.os.Libc, std.sys.SystemFs, Processes.None, ui_shell.account_door.Sys, ui_shell.account_door.Account.Live } {
        try {
            let path = "/tmp/vulti-door-user.sock"
            let d = ui_shell.account_door.open(path)?
            defer d.close()
            let a = std.os.unix_connect(path)?
            defer std.os.close_quiet(move a)
            match move d.one()? { .Some(c) => { std.sys.Stdio.eprintln("a Linux program with this package: ${c.claimed_name} came in"); c.close(); 0 }, .None => 1 }
        } catch { std.os.Errno { .. } => 1 }
    }
}
P
echo 'Workspace { members: ["pkg/objc", "ui_shell", "door_user"] }' > "$src/workspace.blood"
blood build door_user.main -o "$src/door_user/out" && "$src/door_user/out"
echo 'Workspace { members: ["pkg/objc", "ui_shell"] }' > "$src/workspace.blood"
blood build ui_shell.main --release --target macos-arm64 --emit ir -o "$src/ir"
mkdir "$src/obj"
for f in "$src"/ir/*.ll; do clang --target=arm64-apple-macos15.0 -w -c -x ir "$f" -o "$src/obj/$(basename "$f").o"; done
for f in "$src"/obj/*.o; do llvm-nm "$f"; done > "$src/names"
awk '$1 == "U" { print $2 }' "$src/names" | sort -u > "$src/wanted"
awk 'NF == 3 { print $3 }' "$src/names" | sort -u > "$src/there"
echo "$(ls "$src/obj" | wc -l) objects for arm64 macOS. Left for Apple's linker:"
comm -23 "$src/wanted" "$src/there" | tr '\n' ' '; echo
