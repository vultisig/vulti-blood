# Sourced by the workspace and test APK scripts. Select the same Android
# toolkit for native code and Java, independent of the desktop UI pin.
: "${BLOOD_SRC:?a local clone of vultisig/blood}"
if [ -n "${UI_TREE:-}" ]; then
    # workspace.sh overlays pkg/ui on the dependencies of this checkout.
    UI_REV=HEAD
else
    UI_REV=${UI_REV:-ee1454eaf861a7956f04b145400d20c8ee45ae11}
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
    test -f "$1/$clipboard"
}
