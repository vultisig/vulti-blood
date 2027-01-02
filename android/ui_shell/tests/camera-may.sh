#!/bin/sh
# camera-may.sh [FOLDER]      whether the camera may be used is looked up and not asked for: Phone.java's own line, over a made-up app whose leave is given or not.
set -eu
here=$(cd "$(dirname "$0")/.." && pwd)
src=$here/java/com/vulti/blood/Phone.java
n=$(sed -n 's/^const CAMERA_MAY: i32 = //p' "$here/phone.blood")
test -n "$n"
grep -Eq "[ ,]CAMERA_MAY = $n[,;]" "$src"
grep -Fq '.CameraMay => yes(asked(CAMERA_MAY, [], []).is_some())' "$here/phone.blood"
out=$(mktemp -d "${1:-${TMPDIR:-/tmp}}/camera-may.XXXXXXXX")
trap 'rm -rf "$out"' EXIT
mkdir -p "$out/android/content/pm"
echo 'package android; public class Manifest { public static class permission { public static final String CAMERA = "the camera"; } }' > "$out/android/Manifest.java"
echo 'package android.content.pm; public class PackageManager { public static final int PERMISSION_GRANTED = 0, PERMISSION_DENIED = -1; }' > "$out/android/content/pm/PackageManager.java"
cat > "$out/Phone.java" <<'JAVA'
class App {
    int has, looked;
    int checkSelfPermission(String of) { looked++; assert of.equals("the camera"); return has; }
    // Anything that asks the person: none is called.
    void requestPermissions(String[] all, int n) { throw new AssertionError("asked"); }
}
class Phone {
    static App app = new App();
JAVA
sed -n '/^    private static byte\[\] yes(/p' "$src" >> "$out/Phone.java"
echo "    static byte[] ask(int what) { final int CAMERA_MAY = $n; switch (what) {" >> "$out/Phone.java"
sed -n '/^                case CAMERA_MAY:/p' "$src" >> "$out/Phone.java"
cat >> "$out/Phone.java" <<'JAVA'
        default: throw new AssertionError();
    }}
    public static void main(String[] args) {
        int n = Integer.parseInt(args[0]);
        app.has = 0;
        assert ask(n).length == 0 && app.looked == 1;
        app.has = -1;
        assert ask(n) == null && app.looked == 2;
        System.out.println("camera-may: given is yes, not given is no, and nobody was asked");
    }
}
JAVA
cd "$out"
java -XX:ActiveProcessorCount=1 -m jdk.compiler/com.sun.tools.javac.Main Phone.java
java -ea Phone "$n"
