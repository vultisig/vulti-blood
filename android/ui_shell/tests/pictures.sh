#!/bin/sh
# pictures.sh [scratch-parent]      the screens may be pictured and recorded in every build but one that takes the released app's place: the switch
# (release/capture), the app's own reading of the manifest (the real `Phone.pictured`), and that no window is closed to pictures but by it.
set -eu
here=$(cd "$(dirname "$0")" && pwd); root=$here/../../..
tmp=$(mktemp -d "${1:-${TMPDIR:-/tmp}}/pictures.XXXXXXXX")
trap 'rm -rf "$tmp"' EXIT
mkdir -p "$tmp/blood/ui_app/core"; cp -R "$root/release" "$tmp/release"; cp "$root/blood/ui_app/core/own_name.blood" "$tmp/blood/ui_app/core/"
says() { sed "s/^CAPTURE=.*/CAPTURE=$1/" "$root/release/capture" > "$tmp/release/capture"; shift; env -u REPLACES_RELEASED -u VB_KIND "$@" python3 "$tmp/release/names.py" --say CAPTURE 2>/dev/null || echo refused; }
[ "$(says allowed A=1)" = allowed ] && [ "$(says blocked A=1)" = blocked ] && [ "$(says perhaps A=1)" = refused ]
[ "$(says allowed REPLACES_RELEASED=yes VULTI_APP_NAME=Vulti VULTI_BUNDLE_ID=org.vulti.app VULTI_HOST_NAME=org.vulti.app.host)" = allowed ] && [ "$(says blocked REPLACES_RELEASED=yes VULTI_APP_NAME=Vulti VULTI_BUNDLE_ID=org.vulti.app VULTI_HOST_NAME=org.vulti.app.host)" = blocked ]
# Each window that is closed is closed by `pictured` alone.
flat=$(cat "$here"/../java/com/vulti/blood/*.java | tr -s ' \n' ' ')
all=$(printf %s "$flat" | grep -o 'FLAG_SECURE\|setSecure' | wc -l)
by=$(printf %s "$flat" | grep -o 'if (!Phone.pictured(this)) getWindow().addFlags(WindowManager.LayoutParams.FLAG_SECURE)' | wc -l)
[ "$all" = 2 ] && [ "$by" = 2 ] || { echo "a window is closed to pictures otherwise: $all, $by" >&2; exit 1; }
# The app switcher's own picture is no screenshot: nobody asked for it, and it stays when the vault is locked. The app's one window there gives none, where
# Android can be told so (13 on); the sheets over another app are not in the switcher (`excludeFromRecents`).
printf %s "$flat" | grep -q 'super.onCreate(state); [^}]*if (android.os.Build.VERSION.SDK_INT >= 33) setRecentsScreenshotEnabled(false);' || { echo "the app switcher keeps a picture of the vault" >&2; exit 1; }
[ "$(printf %s "$flat" | grep -o 'setRecentsScreenshotEnabled' | wc -l)" = 1 ]
{
    cat <<'JAVA'
class Bundle { String v; Bundle(String v) { this.v = v; } String getString(String k) { return k.equals("com.vulti.blood.capture") ? v : null; } }
class ApplicationInfo { Bundle metaData; }
class PackageManager { static final int GET_META_DATA = 128; static class NameNotFoundException extends Exception { }
    ApplicationInfo i; ApplicationInfo getApplicationInfo(String n, int f) throws NameNotFoundException { assert f == 128; if (i == null) throw new NameNotFoundException(); return i; } }
class Context { PackageManager p = new PackageManager(); PackageManager getPackageManager() { return p; } String getPackageName() { return "x"; } }
class Pictures {
JAVA
    sed -n '/^    static boolean pictured(Context c)/,/^    }/p' "$here/../java/com/vulti/blood/Phone.java" | sed 's/android\.os\.Bundle/Bundle/'
    cat <<'JAVA'
    static boolean of(boolean there, Bundle b) { Context c = new Context(); if (there) { c.p.i = new ApplicationInfo(); c.p.i.metaData = b; } return pictured(c); }
    public static void main(String[] a) {
        assert of(true, new Bundle("allowed"));
        assert !of(true, new Bundle("blocked")) && !of(true, new Bundle(null)) && !of(true, null) && !of(false, null);
        System.out.println("Pictures of the screens: allowed where the package says so, and there alone");
    }
}
JAVA
} > "$tmp/Pictures.java"
cd "$tmp"; javac -nowarn Pictures.java; java -ea Pictures
