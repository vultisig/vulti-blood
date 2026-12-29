#!/bin/sh
# Compile the three exported service scopes in the disposable picker
# workspace. Retain @export so Host is granted at the actual entry.
# Omit unrelated renderer, key and math providers along with their users.
set -eu
here=$(cd "$(dirname "$0")" && pwd)
cd "${1:?disposable sheets workspace}"
cat >app/lifecycle.blood <<'BLOOD'
namespace app
struct Phone { kept: u64 }
struct Kept {
    media: Option<app.phone_media.Queue> = .None
    bell: Option<ui_shell.bell.Bell> = .None
    threads: Vec<std.sys.Thread<()>>
}
fn opened(_begun: [u8]) -> u64 { 0 }
fn closed(_h: u64) -> bool { true }
fn left(_h: u64) {}
fn phone_display(_h: u64, _closing: bool) needs { std.Unsafe, std.os.Libc } {}
fn stop_phone_scan(_h: u64, _q: app.phone_media.Queue) needs { PhoneSheets } {}
BLOOD
sed -n '/^fn clear_temporary(/,/^}/p; /^@export("blood_ios_open") /,/^}/p; /^@export("blood_ios_close")$/,/^}/p; /^@export("vulti_ios_left") /,/^}/p' "$here/../entry.blood" |
    sed 's/picture.Libm, picture.Libmf, key_shares.Os, key_shares.System, //; s/ui.WindowHost, //; s/, picture.Libm, picture.Libmf, key_shares.Os, key_shares.System }/ }/' >>app/lifecycle.blood
blood check app.phone_open app.phone_close app.phone_left --all-errors
