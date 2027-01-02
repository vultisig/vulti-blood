#!/bin/sh
# arm64.sh FOLDER WGPU       what this x86-64 machine needs to build the Linux app for arm64: FOLDER/sys, Ubuntu 24.04's arm64 libraries unpacked and not
# installed, with a dpkg database of their own from which the package's dependencies are read; FOLDER/cc, the C compiler for BLOOD_CC.
# WGPU: wgpu-native's aarch64 archive, unpacked (release/pins). Needs clang (cc.sh), curl, gcc-aarch64-linux-gnu, binutils-aarch64-linux-gnu, libc6-dev-arm64-cross.
#   then: BLOOD_CC=FOLDER/cc ARCH=arm64 linux/ui_shell/build.sh ...; SYSROOT=FOLDER/sys ARCH=arm64 linux/pkg/build.sh ...
# The packages are those that arm64.debs names, each held to its SHA-256, from Ubuntu's archive as it was on the day in that file's first line.
#   arm64.sh --list FOLDER   writes arm64.debs anew: what apt takes from the archive today, signed by Ubuntu's key. Look at what changed, then commit it.
set -eu
here=$(cd "$(dirname "$0")" && pwd); list=$here/arm64.debs
die() { echo "arm64: $*" >&2; exit 1; }
if [ "$1" = --list ]; then
    mkdir -p "${2:?a folder for apt}"; a=$(cd "$2" && pwd)/apt; rm -rf "$a"; mkdir -p "$a/state/lists/partial" "$a/cache/archives/partial"; : > "$a/status"
    key=/usr/share/keyrings/ubuntu-archive-keyring.gpg
    for s in noble noble-updates noble-security; do echo "deb [arch=arm64 signed-by=$key] http://ports.ubuntu.com/ubuntu-ports $s main universe"; done > "$a/sources"
    cat > "$a/conf" <<C
APT::Architecture "arm64"; APT::Architectures { "arm64"; }; APT::Sandbox::User "root"; Dir::Etc::sourcelist "$a/sources"; Dir::Etc::sourceparts "-";
Dir::State "$a/state"; Dir::State::status "$a/status"; Dir::Cache "$a/cache";
C
    export APT_CONFIG="$a/conf"; apt-get update -qq; day=$(date -u +%Y%m%dT000000Z)
    apt-get install -y -qq -s --no-install-recommends libwayland-dev libxkbcommon-dev libxkbcommon-x11-dev libxcb1-dev libxcb-xkb-dev libxcb-randr0-dev libxcb-xfixes0-dev \
        libxcb-cursor-dev libxcb-shape0-dev libxcb-render0-dev libxcb-sync-dev libxcb-xinput-dev libxcb-keysyms1-dev libxcb-icccm4-dev libxcb-image0-dev libxcb-shm0-dev \
        libfontconfig-dev libfreetype-dev libharfbuzz-dev libdbus-1-dev | sed -n 's/^Inst \([^ :]*\)[^ ]* (\([^ ]*\) .*/\1=\2/p' > "$a/take"
    [ -s "$a/take" ] || die "apt names no package"
    echo "# https://snapshot.ubuntu.com/ubuntu/$day" > "$a/list"
    xargs apt-cache show < "$a/take" | awk '/^Filename: /{f=$2} /^SHA256: /{s=$2} /^$/{if (f && s) print s "  " f; f=s=""} END{if (f && s) print s "  " f}' | LC_ALL=C sort -u -k2 >> "$a/list"
    [ "$(grep -vc '^#' "$a/list")" = "$(wc -l < "$a/take")" ] || die "$(wc -l < "$a/take") packages, and another number of sums"
    cp "$a/list" "$list"; echo "$(grep -vc '^#' "$list") packages in $list"; exit 0
fi
mkdir -p "${1:?the folder to make}"; to=$(cd "$1" && pwd); wgpu=$(cd "${2:?the unpacked archive of wgpu-native for aarch64}" && pwd)
clang=$(sh "$here/cc.sh")
from=$(sed -n '1s/^# //p' "$list"); case $from in https://snapshot.ubuntu.com/ubuntu/2*Z) ;; *) die "$list does not begin with the archive's day" ;; esac
rm -rf "$to/sys"; mkdir -p "$to/debs" "$to/sys/dpkg/info" "$to/sys/dpkg/updates" "$to/sys/dpkg/triggers"
sum() { [ "$(sha256sum < "$1" | cut -c1-64)" = "$2" ]; }
sed 1d "$list" | while read -r want path; do
    p=$to/debs/$(basename "$path"); if [ -f "$p" ] && sum "$p" "$want"; then continue; fi
    curl -fsSL --retry 4 --proto '=https' -o "$p.part" "$from/$path" || die "$path did not come"
    sum "$p.part" "$want" || die "$path is not the package that arm64.debs names"
    mv "$p.part" "$p"
done
d=$to/sys/dpkg; echo 1 > "$d/info/format"
for p in $(sed 1d "$list" | sed 's#.*/##'); do
    p=$to/debs/$p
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
# The link by the lld that is pinned with it, as on x86-64: left alone, clang takes the cross binutils' for another machine.
# Blood asks for relocations that are not packed when it links for another machine, and for nothing on that machine, where clang packs them by itself. Asked for last they are packed here too: one
# commit gives one package, wherever it is made. Of a call that links: one that compiles ends with its file.
cat > "$to/cc" <<C
#!/bin/sh
last=-Wl,-z,pack-relative-relocs
case " \$* " in *" -c "*|*" -- "*|*" -E "*|*" -S "*) last= ;; esac
exec $clang --target=aarch64-linux-gnu -I$s/include -I$s/include/freetype2 -I$s/include/harfbuzz -I$s/include/dbus-1.0 -I$l/dbus-1.0/include -I$wgpu/include -Wno-unused-command-line-argument -fuse-ld=lld -L$l -Wl,-rpath-link,$l -L$wgpu/lib "\$@" \$last
C
chmod +x "$to/cc"; echo "$(sed 1d "$list" | wc -l) packages"
