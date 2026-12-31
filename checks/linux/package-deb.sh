#!/bin/sh
# As root in a clean system (a chroot of debootstrap): installs, installs again, removes and purges the .deb, and looks at what each leaves. The steps are those
# of the released app's own check (desktop/packaging/linux/test-packages.sh).      package-deb.sh /root/vulti-blood_...deb
set -eu
pkg=$1 bad=0; export DEBIAN_FRONTEND=noninteractive
ok() { n=$1; shift; if "$@" >/dev/null 2>&1; then echo "PASS $n"; else echo "FAIL $n"; bad=$((bad + 1)); fi; }
files="/usr/share/polkit-1/actions/org.vulti.blood.desktop.policy /usr/share/applications/vultiblood.desktop /usr/share/icons/hicolor/16x16/apps/vultiblood.png /usr/share/icons/hicolor/24x24/apps/vultiblood.png /usr/share/icons/hicolor/32x32/apps/vultiblood.png /usr/share/icons/hicolor/48x48/apps/vultiblood.png /usr/share/icons/hicolor/64x64/apps/vultiblood.png /usr/share/icons/hicolor/128x128/apps/vultiblood.png /usr/share/icons/hicolor/256x256/apps/vultiblood.png /usr/share/icons/hicolor/512x512/apps/vultiblood.png /usr/share/icons/hicolor/scalable/apps/vultiblood.svg /usr/lib/systemd/user/vulti-blood-remind.service /usr/lib/systemd/user/vulti-blood-remind.timer"
all() { for f in $files; do [ -f "$f" ] || return 1; done; }
none() { for f in $files /opt/vulti-blood; do [ ! -e "$f" ] || return 1; done; }
shared() { [ "$(stat -c '%a %U %G %F' /var/lib/vulti-blood/shared)" = "1777 root root directory" ]; }
links() { ! ldd /opt/vulti-blood/bin/vulti-blood /opt/vulti-blood/lib/libwgpu_native.so | grep "not found" && ldd /opt/vulti-blood/bin/vulti-blood | grep -q "/opt/vulti-blood/.*libwgpu_native.so"; }
timer() { ! command -v systemctl || [ -L /etc/systemd/user/timers.target.wants/vulti-blood-remind.timer ]; }
untimed() { [ ! -e /etc/systemd/user/timers.target.wants/vulti-blood-remind.timer ]; }
mine() { ! find /opt/vulti-blood $files \( ! -user root -o -perm /022 \) ! -type l | grep .; }
apt-get update -qq; apt-get install -y -qq "$pkg" >/tmp/install.log 2>&1 || { tail -20 /tmp/install.log; exit 1; }
ok "installed: its files" all; ok "installed: every library is found, its own by its own path" links; ok "installed: the shared folder" shared; ok "installed: the notices of others' work" test -s /usr/share/doc/vulti-blood/THIRD-PARTY-NOTICES.md; ok "installed: the timer is on for every account" timer; ok "installed: root's alone to change" mine
touch /var/lib/vulti-blood/shared/kept; dpkg -i "$pkg" >/dev/null 2>&1; ok "again: its files" all; ok "again: the timer" timer; ok "again: what accounts share is kept" test -f /var/lib/vulti-blood/shared/kept
[ -z "${KEEP:-}" ] || exit $bad
apt-get remove -y -qq vulti-blood >/dev/null 2>&1; ok "removed: nothing of it is left" none; ok "removed: the timer is off" untimed; ok "removed: what accounts share is kept" test -f /var/lib/vulti-blood/shared/kept
apt-get purge -y -qq vulti-blood >/dev/null 2>&1; ok "purged: the shared folder too" test ! -e /var/lib/vulti-blood
# A link in the place of the shared folder is not followed.
rm -rf /tmp/other; mkdir /tmp/other; ln -s /tmp/other /var/lib/vulti-blood; if dpkg -i "$pkg" >/dev/null 2>&1; then echo "FAIL a link in the shared folder's place is refused"; bad=1; else echo "PASS a link in the shared folder's place is refused"; fi
ok "and what it points to is untouched" test "$(stat -c %a /tmp/other)" = 755; rm /var/lib/vulti-blood; dpkg --configure -a >/dev/null 2>&1; dpkg -P vulti-blood >/dev/null 2>&1
exit $bad
