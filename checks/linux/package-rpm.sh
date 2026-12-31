#!/bin/sh
# As root in a clean system: installs, installs again and removes the .rpm with rpm itself. On Ubuntu with rpm,
# where what the package needs is not asked for (--nodeps); on a Fedora: package-fedora.sh.      package-rpm.sh /root/vulti-blood-...rpm
set -eu
pkg=$1 bad=0
ok() { n=$1; shift; if "$@" >/dev/null 2>&1; then echo "PASS $n"; else echo "FAIL $n"; bad=$((bad + 1)); fi; }
files="/opt/vulti-blood/bin/vulti-blood /usr/share/polkit-1/actions/org.vulti.blood.desktop.policy /usr/share/applications/vultiblood.desktop /usr/share/icons/hicolor/16x16/apps/vultiblood.png /usr/share/icons/hicolor/24x24/apps/vultiblood.png /usr/share/icons/hicolor/32x32/apps/vultiblood.png /usr/share/icons/hicolor/48x48/apps/vultiblood.png /usr/share/icons/hicolor/64x64/apps/vultiblood.png /usr/share/icons/hicolor/128x128/apps/vultiblood.png /usr/share/icons/hicolor/256x256/apps/vultiblood.png /usr/share/icons/hicolor/512x512/apps/vultiblood.png /usr/share/icons/hicolor/scalable/apps/vultiblood.svg /usr/lib/systemd/user/vulti-blood-remind.service /usr/lib/systemd/user/vulti-blood-remind.timer"
T=/etc/systemd/user/timers.target.wants/vulti-blood-remind.timer
all() { for f in $files; do [ -f "$f" ] || return 1; done; }
none() { for f in $files /opt/vulti-blood; do [ ! -e "$f" ] || return 1; done; }
shared() { [ "$(stat -c '%a %U %G %F' /var/lib/vulti-blood/shared)" = "1777 root root directory" ]; }
apt-get install -y -qq rpm systemd desktop-file-utils > /dev/null 2>&1
rpm -i --nodeps "$pkg" 2>&1 | grep -v "RPM should not be used\|assuming you know\|instead, you may" || true
ok "installed: its files, as rpm has them" rpm -V --nodeps vulti-blood; ok "installed: all" all; ok "installed: the shared folder" shared; ok "installed: the timer is on" test -L $T
touch /var/lib/vulti-blood/shared/kept; rpm -U --nodeps --replacepkgs "$pkg"; ok "again: all" all; ok "again: the timer is on" test -L $T; ok "again: what accounts share is kept" test -f /var/lib/vulti-blood/shared/kept
ok "installed: the notices of others' work" test -s /usr/share/doc/vulti-blood/THIRD-PARTY-NOTICES.md; known() { grep -q vultiblood /usr/share/applications/mimeinfo.cache; }; ok "installed: the desktop knows its links" known
rpm -e --nodeps vulti-blood; ok "removed: the desktop has forgotten its links" sh -c '! grep -q vultiblood /usr/share/applications/mimeinfo.cache'; ok "removed: nothing of it is left" none; ok "removed: the timer is off" test ! -e $T; ok "removed: what accounts share is kept" test -f /var/lib/vulti-blood/shared/kept
rm -rf /var/lib/vulti-blood; exit $bad
