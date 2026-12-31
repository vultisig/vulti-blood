#!/bin/sh
# Run the assembled Android slot operations on a fresh host folder.
set -eu
ws=$(cd "${1:?assembled Android workspace}" && pwd)
d=$(mktemp -d "${2:-${TMPDIR:-/tmp}}/slot-storage.XXXXXXXX")
trap 'rm -rf "$d"' EXIT
export BLOOD_OFFLINE=1 BLOOD_TOOLCHAIN_AUTO=0
cd "$d"
mkdir app
echo 'Workspace { members: ["app"] }' >workspace.blood
echo 'Package { name: "app", src: ".", ffi: .Some { value: Ffi { symbols: [] } } }' >app/package.blood
{
    echo 'namespace app.device'
    echo 'pub service Disk {'
    sed -n '/^pub service Disk {/,/^}/ { /^    fn checked_/p; }' "$ws/app/core/device.blood"
    echo '}'
    sed -n '/^pub layer Folder(/,/^    fn read(/ { /^    fn read(/!p; }' "$ws/app/core/device.blood"
    sed -n '/^    fn checked_names(folder: str) .*names_in(/p' "$ws/app/core/device.blood"
    echo '}'
    sed -n '/^\(pub \)\{0,1\}fn names_in(/,/^}/p' "$ws/app/core/device.blood"
    # `stands` and what it asks, to the end of each: on one line, or up to its own closing brace.
    awk '/^(pub )?fn (stands|folder_over|parts|is_folder)\(/ { on = 1 } on { print } on && (/^}/ || /^(pub )?fn .*}$/) { on = 0 }' "$ws/app/core/device.blood"
} >app/device.blood
{
    echo 'namespace app.phone'
    echo 'layer Lent(move root: str): app.device.Disk needs { std.sys.Fs, std.os.Libc } {'
    sed -n '/^pub layer Lent(/,/^}/ { /^    fn checked_/p; }' "$ws/app/core/phone.blood"
    echo '}'
    cat <<'BLOOD'
test "Android distinguishes a new slot from a read failure" {
    provide { std.sys.Host, std.os.Libc, Lent(".".clone()) } {
        assert app.device.Disk.checked_read("slot") is .Some(.None)
        std.sys.Fs.write("slot", b"record") catch { _ => { assert false; return } }
        let .Some(.Some(b)) = app.device.Disk.checked_read("slot") else { assert false; return }
        assert b == b"record"
        assert app.device.Disk.checked_read("slot/invalid").is_none()
        assert app.device.Disk.checked_names("none-there") == .Some([]) && app.device.Disk.checked_names("slot").is_none()
        assert app.device.Disk.checked_remove("slot") is .Some(true)
        assert app.device.Disk.checked_remove("slot") is .Some(false)
    }
}
BLOOD
} >app/phone.blood
blood test app
