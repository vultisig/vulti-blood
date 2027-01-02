#!/bin/sh
# named-ndk.sh NDK NEWFOLDER      an NDK for Blood that is the real one in every file but its clang, which goes by release/named-cc: the library is linked twice, once more with
# its functions' names in it (VB_NAMES). Blood takes the NDK's clang by its place and no other word of ours. The tools that run are the pinned files themselves.
set -eu
ndk=$1 to=$2 by=$(cd "$(dirname "$0")" && pwd)/named-cc; p=toolchains/llvm/prebuilt/linux-x86_64; mkdir -p "$to/$p/bin"
for f in "$ndk"/*; do [ "$(basename "$f")" = toolchains ] || ln -s "$f" "$to/"; done
for f in "$ndk/$p"/*; do [ "$(basename "$f")" = bin ] || ln -s "$f" "$to/$p/"; done
for f in "$ndk/$p/bin"/*; do b=$(basename "$f"); case $b in
    clang|aarch64-linux-android*-clang|x86_64-linux-android*-clang) printf '#!/bin/sh\nexec "%s" "%s" "$@"\n' "$by" "$f" > "$to/$p/bin/$b"; chmod +x "$to/$p/bin/$b" ;;
    *) ln -s "$f" "$to/$p/bin/$b" ;; esac; done
