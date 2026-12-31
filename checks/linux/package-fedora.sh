#!/bin/sh
# As root in a clean Fedora: installs the .rpm by dnf with all it asks for, looks at it, installs it again, and with "remove" takes it out.
#   package-fedora.sh PACKAGE.rpm            package-fedora.sh remove
# DNF: the words for dnf where it needs more than its name (a repository, a proxy's certificate).
set -eu
bad=0; dnf=${DNF:-dnf -y}
ok() { n=$1; shift; if "$@" >/dev/null 2>&1; then echo "PASS $n"; else echo "FAIL $n"; bad=$((bad + 1)); fi; }
files="/opt/vulti-blood/bin/vulti-blood /usr/share/polkit-1/actions/org.vulti.blood.desktop.policy /usr/share/applications/vultiblood.desktop /usr/share/icons/hicolor/16x16/apps/vultiblood.png /usr/share/icons/hicolor/24x24/apps/vultiblood.png /usr/share/icons/hicolor/32x32/apps/vultiblood.png /usr/share/icons/hicolor/48x48/apps/vultiblood.png /usr/share/icons/hicolor/64x64/apps/vultiblood.png /usr/share/icons/hicolor/128x128/apps/vultiblood.png /usr/share/icons/hicolor/256x256/apps/vultiblood.png /usr/share/icons/hicolor/512x512/apps/vultiblood.png /usr/share/icons/hicolor/scalable/apps/vultiblood.svg /usr/lib/systemd/user/vulti-blood-remind.service /usr/lib/systemd/user/vulti-blood-remind.timer"
T=/etc/systemd/user/timers.target.wants/vulti-blood-remind.timer
all() { for f in $files; do [ -f "$f" ] || return 1; done; }
none() { for f in $files /opt/vulti-blood; do [ ! -e "$f" ] || return 1; done; }
shared() { [ "$(stat -c '%a %U %G %F' /var/lib/vulti-blood/shared)" = "1777 root root directory" ]; }
libs() { ! LD_LIBRARY_PATH= ldd /opt/vulti-blood/bin/vulti-blood /opt/vulti-blood/bin/vulti-mcp /opt/vulti-blood/bin/vulti-native-host | grep "not found"; }
if [ "$1" = remove ]; then
    $dnf remove vulti-blood > /tmp/removed 2>&1 || cat /tmp/removed
    ok "removed: nothing of it is left" none; ok "removed: the timer is off" test ! -e $T; ok "removed: what accounts share is kept" test -f /var/lib/vulti-blood/shared/kept; ok "removed: the desktop has forgotten its links" sh -c '! grep -qs vultiblood /usr/share/applications/mimeinfo.cache'
    exit $bad
fi
ok "dnf installs it, with what it asks for" sh -c "$dnf install '$1' > /tmp/installed 2>&1"; [ $bad = 0 ] || tail -20 /tmp/installed
ok "its files, as rpm has them" rpm -V vulti-blood; ok "all are there" all; ok "the shared folder" shared; ok "the timer is on" test -L $T; ok "the notices of others' work" test -s /usr/share/doc/vulti-blood/THIRD-PARTY-NOTICES.md; ok "every library it wants is there" libs
for p in vulkan-loader mesa-vulkan-drivers xdg-utils polkit; do ok "it asked for $p" rpm -q $p; done
touch /var/lib/vulti-blood/shared/kept; ok "again" sh -c "$dnf reinstall '$1' > /tmp/again 2>&1"; ok "again: all are there" all; ok "again: the timer is on" test -L $T; ok "again: what accounts share is kept" test -f /var/lib/vulti-blood/shared/kept
exit $bad
