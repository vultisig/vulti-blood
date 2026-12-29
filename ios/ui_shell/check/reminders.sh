#!/bin/sh
# Shared calendar logic and asynchronous permission ownership, without UserNotifications.
set -eu
here=$(cd "$(dirname "$0")" && pwd)
d=$(mktemp -d "${1:-${TMPDIR:-/tmp}}/phone-reminders.XXXXXXXX")
trap 'rm -rf "$d"' EXIT
export BLOOD_OFFLINE=1 BLOOD_TOOLCHAIN_AUTO=0
mkdir "$d/src"
echo 'Workspace { members: ["src"] }' >"$d/workspace.blood"
echo 'Package { name: "ui_shell", caps: [] }' >"$d/src/package.blood"
shared="$here/../../../blood/ui_shell"
sed '/^extern service Kit {/,$d' "$shared/reminder.blood" > "$d/src/calendar.blood"
sed '/^fn authorize(/,$d' "$here/../reminder_ios.blood" > "$d/src/permission.blood"
cp "$shared/reminder_tests.blood" "$d/src/"
cat > "$d/src/permission_tests.blood" <<'BLOOD'
namespace ui_shell.reminder

test "reminder authorization completion can be consumed only once" {
    let id = std.hot.box_new_shared<Permission>(Permission {})
    assert phone_answer(id, false).is_none()
    reply(id, true)
    reply(id, false)
    assert phone_answer(id, false) == .Some(true)
    assert phone_answer(id, false) == .Some(false)
}

test "a late callback cannot complete the next permission request" {
    let id = std.hot.box_new_shared<Permission>(Permission {})
    assert phone_answer(id, true).is_none()
    let next = std.hot.box_new_shared<Permission>(Permission {})
    reply(id, true)
    assert phone_answer(next, false).is_none()
    reply(next, false)
    assert phone_answer(next, false) == .Some(false)
}
BLOOD
cd "$d"
blood test ui_shell
blood test ui_shell --release
