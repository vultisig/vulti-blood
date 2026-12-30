#!/bin/sh
# The Linux app as a .deb and a .rpm: the same tree in both.
#   build.sh APP HELPERS RESOURCES WGPU OUT
# APP: the program (linux/ui_shell). HELPERS: the folder of vulti-mcp and vulti-native-host (linux/ui_shell/helpers.sh). RESOURCES: words/, optional words.pack, symbols.otf, version.
# WGPU: libwgpu_native.so, stripped here. Needs dpkg-dev, rpm, patchelf, fakeroot. An experiment for test vaults: names of its own, beside the released app.
# EXTENSION, in the environment: the folder extension/ of the released app, which goes in as the experiment's own.
# The staged font check needs fontTools, as does font generation.
set -eu
here=$(cd "$(dirname "$0")" && pwd); app=$1 helpers=$2 res=$3 wgpu=$4; mkdir -p "$5"; out=$(cd "$5" && pwd)
name=vulti-blood version=${VERSION:-0.1.0} arch=$(dpkg --print-architecture)
t=$(mktemp -d); trap 'rm -rf "$t"' EXIT; r=$t/root; o=$r/opt/$name
# The toolkit also builds a no-window host for CI. Check its explicit
# failure paths before stripping and packaging, without starting the app.
sh "$here/window.sh" "$app"
sh "$here/machines.sh" "$arch" "$app" "$helpers/vulti-mcp" "$helpers/vulti-native-host" "$wgpu"
sh "$here/../ui_shell/old_pc.sh" "$app" "$helpers/vulti-mcp" "$helpers/vulti-native-host" "$wgpu" >&2
install -d "$o/bin" "$o/lib" "$o/share/$name"
install -m 0755 "$app" "$o/bin/$name"; install -m 0755 "$helpers/vulti-mcp" "$helpers/vulti-native-host" "$o/bin/"
install -m 0644 "$wgpu" "$o/lib/libwgpu_native.so"; strip --strip-unneeded "$o/lib/libwgpu_native.so"
strip "$o/bin/$name" "$o/bin/vulti-mcp" "$o/bin/vulti-native-host"
patchelf --set-rpath '$ORIGIN/../lib' "$o/bin/$name"
python3 "$here/renderer.py" "$o/bin/$name" "$o/lib/libwgpu_native.so"
# The app checks words/ to locate installed resources, then falls back
# from each individual JSON file to its translation in words.pack.
test -d "$res/words" || { echo "missing words directory" >&2; exit 1; }
cp -RL "$res/words" "$res/symbols.otf" "$res/version" "$o/share/$name/"
python3 -B "$here/../../linux/ui_shell/symbols.py" "$here/../../android/ui_shell/res/drawable" "$o/share/$name/symbols.otf" --check linux
if [ -e "$res/words.pack" ] || [ -L "$res/words.pack" ]; then
    test -f "$res/words.pack" || { echo "invalid words.pack file" >&2; exit 1; }
    install -m 0644 "$res/words.pack" "$o/share/$name/words.pack"
fi
python3 -B "$here/../../blood/i18n/pack.py" --check "$o/share/$name"
sh "$here/../../windows/pkg/extension.sh" "${EXTENSION:?the folder extension/ of the released app}" "$o/share/$name/extension"
f=$here/files
install -D -m 0644 "$f/$name.desktop" "$r/usr/share/applications/$name.desktop"
install -D -m 0644 "$f/$name.png" "$r/usr/share/icons/hicolor/512x512/apps/$name.png"
install -D -m 0644 "$f/org.vulti.blood.desktop.policy" "$r/usr/share/polkit-1/actions/org.vulti.blood.desktop.policy"
install -D -m 0644 "$f/$name-remind.service" "$r/usr/lib/systemd/user/$name-remind.service"; install -D -m 0644 "$f/$name-remind.timer" "$r/usr/lib/systemd/user/$name-remind.timer"
install -D -m 0644 "$f/copyright" "$r/usr/share/doc/$name/copyright"; install -m 0644 "$here/../../THIRD-PARTY-NOTICES.md" "$r/usr/share/doc/$name/"
find "$r" -type d -exec chmod 0755 {} +; find "$o/share" -type f -exec chmod 0644 {} +
desktop-file-validate "$r/usr/share/applications/$name.desktop"
says="Password manager kept across your devices (an experiment, for test vaults)"
# It draws through Vulkan alone: Mesa's drivers have one that needs no graphics card. What it links, by the distribution's own tool; and what it calls by name or asks over D-Bus.
mkdir -p "$t/debian"; echo "Source: $name" > "$t/debian/control"
# Preserve the dependency scanner's exit status. A missing shared library
# must stop the build even if the scanner produced partial output.
if ! fields=$(cd "$t" && dpkg-shlibdeps -O -l"$o/lib" "$o"/bin/* "$o/lib/libwgpu_native.so" 2>"$t/dependencies.log"); then
    cat "$t/dependencies.log" >&2
    exit 1
fi
needs=$(printf '%s\n' "$fields" | sed -n 's/^shlibs:Depends=//p')
install -d "$r/DEBIAN"; kb=$(du -sk --exclude=DEBIAN "$r" | cut -f1)
cat > "$r/DEBIAN/control" <<C
Package: $name
Version: $version-1
Architecture: $arch
Maintainer: vulti-admin <32980929+vulti-admin@users.noreply.github.com>
Installed-Size: $kb
Depends: ${needs:+$needs, }libvulkan1, mesa-vulkan-drivers | vulkan-icd, xdg-utils, polkitd | policykit-1
Recommends: xdg-desktop-portal, gnome-keyring | org.freedesktop.secrets, fonts-dejavu-core | fonts-liberation
Section: utils
Priority: optional
Homepage: https://github.com/vultisig/vulti-blood
Description: $says
 The Vulti desktop app on the Blood core. For test vaults alone: nobody has read its cryptography yet.
C
install -m 0755 "$f/after-install" "$r/DEBIAN/postinst"; install -m 0755 "$f/before-remove" "$r/DEBIAN/prerm"; install -m 0755 "$f/after-remove" "$r/DEBIAN/postrm"
fakeroot dpkg-deb --root-owner-group -Zxz -b "$r" "$t/plain.deb" > /dev/null
# xz's filter for x86 code, which dpkg-deb has no switch for and every dpkg reads, makes the package a sixteenth smaller. The order of the three parts is the format's.
case $arch in amd64) bcj=--x86 ;; arm64) bcj= ;; esac
(mkdir "$t/deb"; cd "$t/deb"; ar x "$t/plain.deb"; xz -dc data.tar.xz | xz ${bcj:+"$bcj"} --lzma2=preset=9e,dict=16MiB --check=crc64 -c > d; mv d data.tar.xz; rm -f "$out/${name}_$version-1_$arch.deb"; ar rcD "$out/${name}_$version-1_$arch.deb" debian-binary control.tar.xz data.tar.xz)
rm -rf "$r/DEBIAN"
cat > "$t/$name.spec" <<S
Name: $name
Version: $version
Release: 1
Summary: $says
License: Apache-2.0
URL: https://github.com/vultisig/vulti-blood
Requires: vulkan-loader, mesa-vulkan-drivers, xdg-utils, polkit
Recommends: xdg-desktop-portal, gnome-keyring
# The library in the package is its own.
%global __requires_exclude ^libwgpu_native
%global __provides_exclude_from ^/opt/
%global _build_id_links none
%global __strip /bin/true
%global _binary_payload w19.xzdio
%description
The Vulti desktop app on the Blood core. For test vaults alone: nobody has read its cryptography yet.
%files
%defattr(-,root,root)
/opt/$name
/usr/share/applications/$name.desktop
/usr/share/icons/hicolor/512x512/apps/$name.png
/usr/share/polkit-1/actions/org.vulti.blood.desktop.policy
/usr/lib/systemd/user/$name-remind.service
/usr/lib/systemd/user/$name-remind.timer
%doc /usr/share/doc/$name/copyright
%doc /usr/share/doc/$name/THIRD-PARTY-NOTICES.md
%post
$(tail -n +2 "$f/after-install")
%preun
$(tail -n +2 "$f/before-remove")
%postun
$(tail -n +2 "$f/after-remove")
S
# Only the staged files are packaged. Keep RPM's scratch database and
# temporary scripts in the same private build directory.
mkdir -p "$t/rpmdb"
rpmbuild -bb --quiet --define "_dbpath $t/rpmdb" --define "_tmppath $t" --define "_topdir $t/rpm" --define "_rpmdir $out" --define "_rpmfilename %{NAME}-%{VERSION}-%{RELEASE}.%{ARCH}.rpm" --buildroot "$r" "$t/$name.spec"
ls -l "$out"
