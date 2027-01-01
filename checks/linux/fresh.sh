#!/bin/sh
# The Linux package of this commit, started by an account that has nothing yet (fresh.py): built as it is handed out, unpacked, and run on a desktop of its own, without a screen
# and without a network. For blood/ui_app/slow.sh's part `fresh`.      fresh.sh WS     WS: a folder of its own, made anew. About five minutes, most of it the build
# Exit 3: what it needs is not here; the last line names it. apt: xvfb openbox xdotool x11-utils dbus at-spi2-core gnome-keyring mesa-vulkan-drivers python3-dbus python3-dbusmock
# python3-pil python3-cryptography iproute2, beside what release/linux.sh needs.
set -eu
root=$(cd "$(dirname "$0")/../.." && pwd); ws=${1:?the workspace}; py=${VB_DESK_PYTHON:-/usr/bin/python3}; lacks=
for t in Xvfb openbox xdotool dbus-daemon gnome-keyring-daemon patchelf fakeroot rpmbuild dpkg-deb; do command -v $t > /dev/null || lacks="$lacks $t"; done
"$py" -c 'import dbus, dbusmock, PIL' 2> /dev/null || lacks="$lacks python3-dbus,python3-dbusmock,python3-pil"
su=; [ "$(id -u)" = 0 ] || if sudo -n true 2> /dev/null; then su="sudo -E"; else lacks="$lacks root"; fi
[ -z "$lacks" ] || { echo "fresh: NOT RUN, without:$lacks"; exit 3; }
rm -rf "$ws"; mkdir -p "$ws/x"
( unset VB_GATE BLOOD_CC BLOOD_LIBLLVM BLOOD_RELEASE_CC BLOOD_CACHE_DIR BLOOD_DB BLOOD_JOBS
  export VULTI_APP_NAME="Vulti Blood" VULTI_BUNDLE_ID=org.vulti.blood VULTI_HOST_NAME=com.vulti.blood.host VULTI_CHROME_ID=- VULTI_EDGE_ID=-
  sh "$root/release/build.sh" linux-amd64 "$ws/out" ) > "$ws/build.log" 2>&1 || { tail -20 "$ws/build.log"; echo "fresh: the package was not built"; exit 2; }
dpkg-deb -x "$ws"/out/*.deb "$ws/x"
# By the processor, wherever this is: the same everywhere.
for i in /usr/share/vulkan/icd.d/lvp_icd*.json; do [ -z "${VK_ICD_FILENAMES:-}" ] && [ -f "$i" ] && export VK_ICD_FILENAMES="$i"; done
$su "$py" -u "$root/checks/linux/fresh.py" "$ws/x/opt/vulti-blood" x11
