#!/bin/sh
# The Linux app as a .deb and a .rpm: the same tree in both.
#   build.sh APP HELPERS RESOURCES WGPU OUT
# APP: the program (linux/ui_shell). HELPERS: the folder of vulti-mcp and vulti-native-host (linux/ui_shell/helpers.sh). RESOURCES: words/, optional words.pack, symbols.otf, version, extension/ (mac/ui-shell/extension/own.py; its comments may be out: mac/ext/browser/slim.mjs).
# WGPU: libwgpu_native.so, stripped here. Needs dpkg-dev, rpm, patchelf, fakeroot. An experiment for test vaults: names of its own, beside the released app.
# The staged font check needs fontTools, as does font generation.
# Version and build number: release/version. The words "an experiment, for test vaults" stay until the owner says VULTI_REVIEWED=yes in a release build
# (release/lib.sh). Every file in both packages has the commit's time, so that the same inputs give the same bytes. ARCH: amd64 (default: this machine's) or arm64.
set -eu
here=$(cd "$(dirname "$0")" && pwd); app=$1 helpers=$2 res=$3 wgpu=$4; mkdir -p "$5"; out=$(cd "$5" && pwd)
vb_root=$here/../..; . "$vb_root/release/lib.sh"
name=vulti-blood version=$VB_VERSION build=$VB_BUILD arch=${ARCH:-$(dpkg --print-architecture)}
case $arch in amd64) rpmarch=x86_64 strip=strip ;; arm64) rpmarch=aarch64 strip=aarch64-linux-gnu-strip ;; *) vb_die "ARCH is $arch: amd64 or arm64" ;; esac
SOURCE_DATE_EPOCH=$(vb_epoch); export SOURCE_DATE_EPOCH TZ=UTC LC_ALL=C
if vb_reviewed; then lab=; else lab=" (an experiment, for test vaults)"; fi
t=$(mktemp -d); trap 'rm -rf "$t"' EXIT; r=$t/root; o=$r/opt/$name
# The toolkit also builds a no-window host for CI. Check its explicit
# failure paths before stripping and packaging, without starting the app.
sh "$here/window.sh" "$app"
sh "$here/machines.sh" "$arch" "$app" "$helpers/vulti-mcp" "$helpers/vulti-native-host" "$wgpu"
sh "$here/../ui_shell/old_pc.sh" "$app" "$helpers/vulti-mcp" "$helpers/vulti-native-host" "$wgpu" >&2
install -d "$o/bin" "$o/lib" "$o/share/$name"
install -m 0755 "$app" "$o/bin/$name"; install -m 0755 "$helpers/vulti-mcp" "$helpers/vulti-native-host" "$o/bin/"
install -m 0644 "$wgpu" "$o/lib/libwgpu_native.so"; $strip --strip-unneeded "$o/lib/libwgpu_native.so"
$strip "$o/bin/$name" "$o/bin/vulti-mcp" "$o/bin/vulti-native-host"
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
# The browser extension, which the app puts where the browsers can load it (../ui_shell/on_linux/browsers_linux.blood): what mac/ui-shell/extension/own.py made, and no other.
test -f "$res/extension/manifest.json" || { echo "missing extension folder: python3 mac/ui-shell/extension/own.py make $res/extension" >&2; exit 1; }
mkdir "$t/of"; cp -RL "$res/extension" "$t/of/BrowserExtension"; python3 -B "$here/../../mac/ui-shell/extension/own.py" check "$t/of"
cp -R "$t/of/BrowserExtension" "$o/share/$name/extension"
f=$here/files
install -D -m 0644 "$f/$name.desktop" "$r/usr/share/applications/$name.desktop"
if vb_reviewed; then
    sed -i 's/ (an experiment, for test vaults)$//' "$r/usr/share/applications/$name.desktop"
    ! grep -q experiment "$r/usr/share/applications/$name.desktop" || vb_die "$name.desktop is not as expected"
fi
install -D -m 0644 "$f/$name.png" "$r/usr/share/icons/hicolor/512x512/apps/$name.png"
install -D -m 0644 "$f/org.vulti.blood.desktop.policy" "$r/usr/share/polkit-1/actions/org.vulti.blood.desktop.policy"
install -D -m 0644 "$f/$name-remind.service" "$r/usr/lib/systemd/user/$name-remind.service"; install -D -m 0644 "$f/$name-remind.timer" "$r/usr/lib/systemd/user/$name-remind.timer"
install -D -m 0644 "$f/copyright" "$r/usr/share/doc/$name/copyright"
if vb_reviewed; then
    sed -i '1s/^Vulti Blood, an experiment\. /Vulti Blood. /' "$r/usr/share/doc/$name/copyright"
    ! head -1 "$r/usr/share/doc/$name/copyright" | grep -q experiment || vb_die "copyright is not as expected"
fi
find "$r" -type d -exec chmod 0755 {} +; find "$o/share" -type f -exec chmod 0644 {} +
desktop-file-validate "$r/usr/share/applications/$name.desktop"
says="Password manager kept across your devices$lab"
if vb_reviewed; then long="The Vulti desktop app on the Blood core."; else long="The Vulti desktop app on the Blood core. For test vaults alone: nobody has read its cryptography yet."; fi
# The commit's time on every file and folder, whatever the clock said when it was staged.
find "$r" -exec touch -h -d "@$SOURCE_DATE_EPOCH" {} +
# It draws through Vulkan alone: Mesa's drivers have one that needs no graphics card. What it links, by the distribution's own tool; and what it calls by name or asks over D-Bus.
mkdir -p "$t/debian"; echo "Source: $name" > "$t/debian/control"
# Preserve the dependency scanner's exit status. A missing shared library
# must stop the build even if the scanner produced partial output.
if ! fields=$(cd "$t" && dpkg-shlibdeps -O -l"$o/lib" "$o"/bin/* "$o/lib/libwgpu_native.so" 2>"$t/dependencies.log"); then
    cat "$t/dependencies.log" >&2
    exit 1
fi
needs=$(printf '%s\n' "$fields" | sed -n 's/^shlibs:Depends=//p')
# By the files' lengths, not by what this disk needed for them.
install -d "$r/DEBIAN"; kb=$(find "$r" -type f ! -path "$r/DEBIAN/*" -printf '%s\n' | awk '{ n += int(($1 + 1023) / 1024) } END { print n }')
cat > "$r/DEBIAN/control" <<C
Package: $name
Version: $version-$build
Architecture: $arch
Maintainer: vulti-admin <32980929+vulti-admin@users.noreply.github.com>
Installed-Size: $kb
Depends: ${needs:+$needs, }libvulkan1, mesa-vulkan-drivers | vulkan-icd, xdg-utils, polkitd | policykit-1
Recommends: xdg-desktop-portal, gnome-keyring | org.freedesktop.secrets, fonts-dejavu-core | fonts-liberation
Section: utils
Priority: optional
Homepage: https://github.com/vultisig/vulti-blood
Description: $says
 $long
C
install -m 0755 "$f/after-install" "$r/DEBIAN/postinst"; install -m 0755 "$f/before-remove" "$r/DEBIAN/prerm"; install -m 0755 "$f/after-remove" "$r/DEBIAN/postrm"
find "$r/DEBIAN" -exec touch -h -d "@$SOURCE_DATE_EPOCH" {} +
fakeroot dpkg-deb --root-owner-group -Zxz -b "$r" "$out/${name}_$version-${build}_$arch.deb" > /dev/null
rm -rf "$r/DEBIAN"
cat > "$t/$name.spec" <<S
Name: $name
Version: $version
Release: $build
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
$long
%files
%defattr(-,root,root)
/opt/$name
/usr/share/applications/$name.desktop
/usr/share/icons/hicolor/512x512/apps/$name.png
/usr/share/polkit-1/actions/org.vulti.blood.desktop.policy
/usr/lib/systemd/user/$name-remind.service
/usr/lib/systemd/user/$name-remind.timer
%doc /usr/share/doc/$name/copyright
%post
$(tail -n +2 "$f/after-install")
%preun
$(tail -n +2 "$f/before-remove")
S
# Only the staged files are packaged. Keep RPM's scratch database and
# temporary scripts in the same private build directory.
mkdir -p "$t/rpmdb"
rpmbuild -bb --quiet --target "$rpmarch" --define "_buildhost localhost" --define "use_source_date_epoch_as_buildtime 1" --define "clamp_mtime_to_source_date_epoch 1" --define "_binary_filedigest_algorithm 8" --define "_dbpath $t/rpmdb" --define "_tmppath $t" --define "_topdir $t/rpm" --define "_rpmdir $out" --define "_rpmfilename %{NAME}-%{VERSION}-%{RELEASE}.%{ARCH}.rpm" --buildroot "$r" "$t/$name.spec"
ls -l "$out"
