# Sourced by the workspace and test APK scripts. Select the same Android
# toolkit for native code and Java, independent of the desktop UI pin.
: "${BLOOD_SRC:?a local clone of vultisig/blood}"
if [ -n "${UI_TREE:-}" ]; then
    # workspace.sh overlays pkg/ui on the dependencies of this checkout.
    UI_REV=HEAD
elif [ -z "${UI_REV:-}" ]; then
    # Keep source-only packaging and the older compiler on the legacy
    # toolkit. Only a detected 0.0.25 gets the rebased Android toolkit.
    UI_REV=ee1454eaf861a7956f04b145400d20c8ee45ae11
    if command -v blood >/dev/null 2>&1; then
        case "$(BLOOD_OFFLINE=1 BLOOD_TOOLCHAIN_AUTO=0 blood --version)" in
            "blood 0.0.25 "*) UI_REV=82aef3a46e9b10d407622b51706171f8a35984c3 ;;
            # From 0.0.27 on one toolkit serves every platform (vulti/ui-0.0.27).
            "blood 0.0.27 "*) UI_REV=cffac068afbd51520e9d6074653882e5aad1a80c ;;
        esac
    fi
fi
UI_REV=$(git -C "$BLOOD_SRC" rev-parse --verify "$UI_REV^{commit}")
export UI_REV
android_java=pkg/ui/android/java
clipboard=$android_java/org/bloodlang/ui/BloodClipboard.java
if [ -n "${UI_TREE:-}" ]; then
    test -f "$BLOOD_SRC/$clipboard" || { echo 'UI_TREE needs the Android toolkit' >&2; exit 1; }
elif ! git -C "$BLOOD_SRC" cat-file -e "$UI_REV:$clipboard" 2>/dev/null; then
    echo "UI_REV $UI_REV lacks the Android clipboard bridge" >&2
    exit 1
fi

# $1 is an empty staging folder. Do not compile the checkout's View against
# a native library assembled from a different revision.
stage_android_java() {
    if [ -n "${UI_TREE:-}" ]; then
        mkdir -p "$1/pkg/ui/android"
        cp -R "$BLOOD_SRC/$android_java" "$1/$android_java"
    else
        git -C "$BLOOD_SRC" archive "$UI_REV" "$android_java" | tar -xf - -C "$1"
    fi
    # The system's text size grows the app's whole window; workspace.sh gives the library's workspace the same.
    # `here` is ours or, for a check, our folder of them.
    if [ -f "$here/text-size.patch" ]; then grown=$here/text-size.patch; else grown=$here/../text-size.patch; fi
    patch -s -d "$1" -p1 < "$grown"
    test -f "$1/$clipboard"
}
