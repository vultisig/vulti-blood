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
# Only the interactive phone starts discovery. The synthetic workspace
# has no network provider. Keep the media install and cleanup in scope.
sed -n '/^fn clear_temporary(/,/^}/p; /^@export("blood_ios_open") /,/^}/p; /^@export("blood_ios_close")$/,/^}/p; /^@export("vulti_ios_left") /,/^}/p' "$here/../entry.blood" "$here/../entry_sim.blood" |
    sed '/^@export("blood_ios_open") /,/^}/ {
        /^                    if !k\.scripted {$/,/^                    }$/d
    }' |
    sed 's/picture.Libm, picture.Libmf, key_shares.Os, key_shares.System, //; s/ui.WindowHost, //; s/, picture.Libm, picture.Libmf, key_shares.Os, key_shares.System }/ }/' >>app/lifecycle.blood
# Refuse an incomplete extraction even if the remaining scopes type-check.
for call in 'install(mut k.media' 'stop_downloads(q)' 'stop_sheet(q)' 'stop_downloads(q, 0, true)' 'stop_sheet(q, 0, true)'; do
    grep -Fq "app.phone_media.$call" app/lifecycle.blood || {
        echo "Missing phone media call in lifecycle fixture: $call" >&2
        exit 1
    }
done
blood check app.phone_open app.phone_close app.phone_left --all-errors
