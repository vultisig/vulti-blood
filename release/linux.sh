#!/bin/sh
# release/linux.sh ARCH OUT      the Linux app as .deb and .rpm (what the released app offers), ARCH amd64 or arm64. Called by release/build.sh.
# Needs: the pinned blood on the path with BLOOD_SRC and BLOOD_STD_STORE (release/README.md), clang, dpkg-dev, rpm, fakeroot, patchelf, desktop-file-utils,
# Wayland, xcb and xkbcommon headers; for arm64 also an aarch64 sysroot and binutils.
set -eu
here=$(cd "$(dirname "$0")" && pwd); vb_root=$here/..; VB_PACKAGED=yes; export VB_PACKAGED; . "$here/lib.sh"; . "$here/tools.sh"
arch=${1:?amd64 or arm64}; mkdir -p "${2:?the folder for the packages}"; out=$(cd "$2" && pwd)
case $arch in amd64) wgpu=AMD64 ;; arm64) wgpu=ARM64; vb_die "arm64: the Linux scripts build for x86-64 alone so far (linux/ui_shell/build.sh: BLOOD_CPU, host strip and objdump)" ;; *) vb_die "ARCH is $arch" ;; esac
w=$out/work; rm -rf "$w"; mkdir -p "$w/res" "$w/wgpu"
# The renderer's headers and library, from the pinned archive and from nowhere else on this machine.
unzip -q -o "$(vb_fetch WGPU_$wgpu)" 'include/*' lib/libwgpu_native.so -d "$w/wgpu"
# Blood hands the C compiler no search path of ours: a wrapper, as pkg/ui/README.md says.
# Which compiler and which linker, held to release/pins: linux/pkg/cc.sh.
cc=$(VB_CC_HELD=1 sh "$vb_root/linux/pkg/cc.sh")
if command -v vb_made_by > /dev/null && [ -n "${VB_PIN_LINUX_CC:-}" ]; then vb_made_by "$w" cc "$VB_PIN_LINUX_CC"; vb_made_by "$w" ld "$VB_PIN_LINUX_LD"; fi
vb_start_files "$w" "$VB_PIN_LINUX_START_SHA256" $cc
# -DUI_RELEASE: the toolkit (vulti/ui-0.0.27 from 263af0cc) leaves the switches of its tests and measurements out of its C; an older toolkit does not know it,
# and release/forbidden.tsv has their names. Blood does not see this flag: the build below has a folder and a cache of its own.
# Beside the package, in work/names: the same link with its functions' names in it (release/named-cc, checks/crash/where.py). Not for anyone: it stays here.
VB_NAMES=$w/names; export VB_NAMES
printf '#!/bin/sh\nexec %s -DUI_RELEASE -I"%s" -Wno-unused-command-line-argument -L"%s" "$@"\n' "$here/named-cc $cc" "$w/wgpu/include" "$w/wgpu/lib" > "$w/cc"; chmod +x "$w/cc"
BLOOD_CC=$w/cc sh "$vb_root/linux/ui_shell/build.sh" "$w/app"
# None of them hears the runtime's switches. The app ends by itself when it is told words it does not know, the helpers when nobody speaks to them.
# The renderer's library is beside it only once it is packed (linux/pkg/build.sh): without its folder here the app does not start, and nothing is asked.
LD_LIBRARY_PATH=$w/wgpu/lib python3 "$here/switches.py" --ends 2 "$w/app/vulti-blood" no such words
for h in vulti-mcp vulti-native-host; do python3 "$here/switches.py" --ends 0 "$w/app/helpers/$h"; done
for p in "$w/app/vulti-blood"; do n=$w/names/$(sha256sum < "$p" | cut -c1-16).named; [ -f "$n" ] || vb_die "no link with names of $p"; python3 "$vb_root/checks/crash/where.py" "$n" "$p"; mv "$n" "$w/names/$(basename "$p").named"; done; rm -f "$w"/names/????????????????.named
# The toolkit builds a program without a window when a header is missing, and says nothing: stop here, not at the package.
sh "$vb_root/linux/pkg/window.sh" "$w/app/vulti-blood"
# The words: the translators' tables of the released app, at the pinned commit.
words=$(vb_repo VULTI "$VB_PIN_VULTI_SRC")
mkdir -p "$w/words"; git -C "$words" archive "$VB_PIN_VULTI_SRC" i18n/words | tar -xf - -C "$w/words"
python3 -B "$vb_root/blood/ui_app/words.py" --tables "$w/words/i18n/words" > "$w/words.log" || { cat "$w/words.log" >&2; exit 1; }   # a text with no translation stops the build
mkdir "$w/res/words"; cp "$w/words/i18n/words/en.json" "$w/res/words/"
python3 -B "$vb_root/blood/i18n/pack.py" "$w/words/i18n/words" "$w/res/words.pack"
"$(vb_python)" -B "$vb_root/linux/ui_shell/symbols.py" "$vb_root/android/ui_shell/res/drawable" "$w/res/symbols.otf"
printf '%s\n' "$VB_VERSION" > "$w/res/version"
# The browser extension under the app's own name and host; linux/pkg/build.sh stops without it.
python3 -B "$vb_root/mac/ui-shell/extension/own.py" make "$w/res/extension"
PATH=$(dirname "$(vb_python)"):$PATH ARCH=$arch sh "$vb_root/linux/pkg/build.sh" "$w/app/vulti-blood" "$w/app/helpers" "$w/res" "$w/wgpu/lib/libwgpu_native.so" "$out" > "$w/pkg.log" 2>&1 || { tail -20 "$w/pkg.log" >&2; exit 1; }
