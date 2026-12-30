# release/tools.sh: sourced after release/lib.sh. What a release build downloads, each by the URL and SHA-256 of release/pins and by nothing else.
# Kept in VB_TOOLS (default ~/.cache/vulti-blood-release), outside the checkout.
vb_tools=${VB_TOOLS:-$HOME/.cache/vulti-blood-release}; mkdir -p "$vb_tools/dl"
# vb_fetch NAME: the file of VB_PIN_<NAME>_URL, checked against VB_PIN_<NAME>_SHA256; its path.
vb_fetch() {
    eval "url=\${VB_PIN_$1_URL:-} sum=\${VB_PIN_$1_SHA256:-}"
    [ -n "$url" ] && [ -n "$sum" ] || vb_die "release/pins has no $1_URL and $1_SHA256"
    f=$vb_tools/dl/$sum-$(basename "$url")
    if [ ! -f "$f" ]; then curl -fsSL --retry 4 --proto '=https' -o "$f.part" "$url" || vb_die "$url did not come"; mv "$f.part" "$f"; fi
    [ "$(sha256sum < "$f" | cut -c1-64)" = "$sum" ] || { rm -f "$f"; vb_die "$url is not the file release/pins names ($sum)"; }
    printf '%s\n' "$f"
}
# vb_repo NAME: a clone of VB_PIN_<NAME>_REPO that has the commit VB_PIN_<NAME>... (the second argument); its path.
vb_repo() { # NAME COMMIT
    eval "url=\${VB_PIN_$1_REPO:-}"; d=$vb_tools/$(basename "$url")
    eval "given=\${$1_SRC:-}"
    if [ -n "$given" ] && git -C "$given" cat-file -e "$2^{commit}" 2> /dev/null; then printf '%s\n' "$given"; return; fi
    [ -d "$d/.git" ] || git clone -q "$url" "$d" || vb_die "$url could not be cloned"
    git -C "$d" cat-file -e "$2^{commit}" 2> /dev/null || git -C "$d" fetch -q origin "$2" || vb_die "$url has no $2"
    printf '%s\n' "$d"
}
# vb_python: a Python with the pinned fonttools and skia-pathops, each by its hash.
vb_python() {
    v=$vb_tools/python-$VB_PIN_FONTTOOLS-$VB_PIN_SKIA_PATHOPS
    if [ ! -x "$v/bin/python3" ]; then
        python3 -m venv "$v.part" && printf 'fonttools==%s --hash=sha256:%s --hash=sha256:%s\nskia-pathops==%s --hash=sha256:%s\n' "$VB_PIN_FONTTOOLS" "$VB_PIN_FONTTOOLS_SHA256" "$VB_PIN_FONTTOOLS_312_SHA256" "$VB_PIN_SKIA_PATHOPS" "$VB_PIN_SKIA_PATHOPS_SHA256" > "$v.part/req.txt" \
            && "$v.part/bin/pip" install -q --disable-pip-version-check --no-deps --only-binary :all: --require-hashes -r "$v.part/req.txt" >&2 || vb_die "the pinned fonttools could not be installed"
        mv "$v.part" "$v"; sed -i "s|$v.part|$v|g" "$v/bin/"* 2> /dev/null || true
    fi
    printf '%s\n' "$v/bin/python3"
}
# vb_unpacked NAME FOLDER: the pinned archive NAME unpacked once, its one top folder as $vb_tools/FOLDER; the path.
vb_unpacked() {
    eval "sum=\${VB_PIN_$1_SHA256:-}"; d=$vb_tools/$2-$(printf %s "$sum" | cut -c1-12)
    if [ ! -d "$d" ]; then
        z=$(vb_fetch "$1") || exit 64; rm -rf "$d.part"; mkdir -p "$d.part"
        unzip -q "$z" -d "$d.part" || vb_die "$z could not be unpacked"
        [ "$(ls "$d.part" | wc -l)" = 1 ] || vb_die "$z has more than one top folder"
        mv "$d.part"/* "$d"; rmdir "$d.part"
    fi
    printf '%s\n' "$d"
}
# vb_android: ANDROID_HOME and ANDROID_NDK_HOME of the pinned platform, build tools and NDK, and VB_BUNDLETOOL; whatever the environment had is not used.
vb_android() {
    p=$(vb_unpacked ANDROID_PLATFORM android-platform) || exit 64; b=$(vb_unpacked ANDROID_BUILD_TOOLS android-build-tools) || exit 64
    ANDROID_NDK_HOME=$(vb_unpacked ANDROID_NDK android-ndk) || exit 64
    ANDROID_HOME=$vb_tools/android-sdk-$(printf %s "$VB_PIN_ANDROID_PLATFORM_SHA256$VB_PIN_ANDROID_BUILD_TOOLS_SHA256" | sha256sum | cut -c1-12)
    if [ ! -d "$ANDROID_HOME" ]; then
        mkdir -p "$ANDROID_HOME.part/platforms" "$ANDROID_HOME.part/build-tools"
        ln -s "$p" "$ANDROID_HOME.part/platforms/$VB_PIN_ANDROID_PLATFORM"; ln -s "$b" "$ANDROID_HOME.part/build-tools/$VB_PIN_ANDROID_BUILD_TOOLS"
        mv "$ANDROID_HOME.part" "$ANDROID_HOME"
    fi
    VB_BUNDLETOOL=$(vb_fetch BUNDLETOOL) || exit 64
    export ANDROID_HOME ANDROID_NDK_HOME VB_BUNDLETOOL
}
