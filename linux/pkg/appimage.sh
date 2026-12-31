#!/bin/sh
# appimage.sh DEB RUNTIME OUT      the .deb's own program as one file that needs no installing: nothing is built anew.
# RUNTIME: runtime-x86_64 or runtime-aarch64 of github.com/AppImage/type2-runtime, release "continuous" (its address is not a version: the sums below are).
# Needs dpkg-deb, mksquashfs. What an AppImage cannot have, since nothing is installed: the unlock by the computer's own password (a polkit policy), the
# accounts' shared folder, the reminder at login; and the browser helper's path holds only while the app is open.
set -eu
deb=$(realpath "$1") run=$(realpath "$2"); mkdir -p "$3"; out=$(cd "$3" && pwd)
arch=$(dpkg-deb -f "$deb" Architecture)
case $arch in
    amd64) a=x86_64 sum=617aa77314d57c8b8e4fae9c3f0b35af7b30d5529cb69e98f64f92510ed98a46 ;;
    arm64) a=aarch64 sum=9a72a744d221576c9347ec074243acc5c3c7568896b12714e0e82e9f0bf47900 ;;
    *) echo "appimage: $arch" >&2; exit 1 ;;
esac
[ "$(sha256sum < "$run" | cut -c1-64)" = "$sum" ] || { echo "appimage: $run is not the runtime named here" >&2; exit 1; }
t=$(mktemp -d); trap 'rm -rf "$t"' EXIT; d=$t/AppDir
dpkg-deb -x "$deb" "$d"; when=$(stat -c %Y "$d/opt/vulti-blood/bin/vulti-blood")
rm -rf "$d/usr/lib" "$d/usr/share/polkit-1"
ln -s opt/vulti-blood/bin/vulti-blood "$d/AppRun"
sed 's#^Exec=/opt/vulti-blood/bin/#Exec=#' "$d/usr/share/applications/vultiblood.desktop" > "$d/vultiblood.desktop"; rm -r "$d/usr/share/applications"
cp "$d/usr/share/icons/hicolor/512x512/apps/vultiblood.png" "$d/vultiblood.png"; ln -s vultiblood.png "$d/.DirIcon"
to=$out/vulti-blood_$(dpkg-deb -f "$deb" Version)_$a.AppImage
env -u SOURCE_DATE_EPOCH mksquashfs "$d" "$t/fs" -root-owned -noappend -no-xattrs -comp zstd -Xcompression-level 19 -mkfs-time "$when" -all-time "$when" -quiet -no-progress
cat "$run" "$t/fs" > "$to"; chmod 0755 "$to"; sha256sum "$to"
