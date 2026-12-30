#!/bin/sh
# arm64.sh FOLDER WGPU       what this x86-64 machine needs to build the Linux app for arm64: FOLDER/sys, Ubuntu 24.04's arm64 libraries unpacked and not
# installed, with a dpkg database of their own from which the package's dependencies are read; FOLDER/cc, the C compiler for BLOOD_CC.
# WGPU: wgpu-native's aarch64 archive, unpacked (release/pins). Needs clang-23, gcc-aarch64-linux-gnu, binutils-aarch64-linux-gnu, libc6-dev-arm64-cross.
#   then: BLOOD_CC=FOLDER/cc ARCH=arm64 linux/ui_shell/build.sh ...; SYSROOT=FOLDER/sys ARCH=arm64 linux/pkg/build.sh ...
set -eu
mkdir -p "${1:?the folder to make}"; to=$(cd "$1" && pwd); wgpu=$(cd "${2:?the unpacked archive of wgpu-native for aarch64}" && pwd); a=$to/apt
clang=$(command -v clang-23) || { echo "arm64: no clang-23" >&2; exit 1; }
rm -rf "$a" "$to/sys"; mkdir -p "$a/state/lists/partial" "$a/cache/archives/partial" "$to/debs/partial" "$to/sys/dpkg/info" "$to/sys/dpkg/updates" "$to/sys/dpkg/triggers"; : > "$a/status"
key=/usr/share/keyrings/ubuntu-archive-keyring.gpg
for s in noble noble-updates noble-security; do echo "deb [arch=arm64 signed-by=$key] http://ports.ubuntu.com/ubuntu-ports $s main universe"; done > "$a/sources"
cat > "$a/conf" <<C
APT::Architecture "arm64"; APT::Architectures { "arm64"; }; APT::Sandbox::User "root"; Dir::Etc::sourcelist "$a/sources"; Dir::Etc::sourceparts "-";
Dir::State "$a/state"; Dir::State::status "$a/status"; Dir::Cache "$a/cache"; Dir::Cache::archives "$to/debs";
C
export APT_CONFIG="$a/conf"; apt-get update -qq
apt-get install -y -qq --download-only --no-install-recommends libwayland-dev libxkbcommon-dev libxkbcommon-x11-dev libxcb1-dev libxcb-xkb-dev libxcb-randr0-dev libxcb-xfixes0-dev \
    libxcb-cursor-dev libxcb-shape0-dev libxcb-render0-dev libxcb-sync-dev libxcb-xinput-dev libxcb-keysyms1-dev libxcb-icccm4-dev libxcb-image0-dev libxcb-shm0-dev \
    libfontconfig-dev libfreetype-dev libharfbuzz-dev libdbus-1-dev > /dev/null
d=$to/sys/dpkg; echo 1 > "$d/info/format"
for p in "$to"/debs/*.deb; do
    n=$(dpkg-deb -f "$p" Package); [ "$(dpkg-deb -f "$p" Multi-Arch)" != same ] || n=$n:arm64
    # The C library to link with is the cross compiler's own: this one's linker scripts name paths of an arm64 system.
    case $n in libc6-dev:*|libcrypt-dev:*) ;; *) dpkg-deb --fsys-tarfile "$p" | tar -xf - -C "$to/sys" --exclude='./etc' --exclude='./usr/share' --exclude='./usr/bin' --exclude='./usr/sbin' --exclude='./var' 2> /dev/null ;; esac
    c=$(mktemp -d); dpkg-deb -e "$p" "$c"
    for f in shlibs symbols; do [ ! -f "$c/$f" ] || cp "$c/$f" "$d/info/$n.$f"; done; rm -rf "$c"
    # Where its files lie here, since dpkg-shlibdeps asks for the package by the path at which it found a library.
    dpkg-deb --fsys-tarfile "$p" | tar -tf - | sed "s#^\.#$to/sys#; s#/\$##" > "$d/info/$n.list"
    { dpkg-deb -f "$p" | sed 's/^Package: .*/&\nStatus: install ok installed/'; echo; } >> "$d/status"
done
s=$to/sys/usr; l=$s/lib/aarch64-linux-gnu
cat > "$to/cc" <<C
#!/bin/sh
exec $clang --target=aarch64-linux-gnu -I$s/include -I$s/include/freetype2 -I$s/include/harfbuzz -I$s/include/dbus-1.0 -I$l/dbus-1.0/include -I$wgpu/include -Wno-unused-command-line-argument -L$l -Wl,-rpath-link,$l -L$wgpu/lib "\$@"
C
chmod +x "$to/cc"; ls "$to/debs"/*.deb | wc -l
