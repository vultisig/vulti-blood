#!/bin/sh
# Record the Android settings Intent and the null vs empty reply used by Blood.
set -eu
here=$(cd "$(dirname "$0")/.." && pwd)
src=$here/java/com/vulti/blood/Phone.java
settings=$(sed -n 's/^const SETTINGS: i32 = //p' "$here/phone.blood")
test -n "$settings"
grep -q " SETTINGS = $settings," "$src"
grep -Fq '.CameraSettings | .AppSettings => yes(asked(SETTINGS, [], []).is_some())' "$here/phone.blood"
out=$(mktemp -d "${1:-${TMPDIR:-/tmp}}/settings.XXXXXXXX")
trap 'rm -rf "$out"' EXIT
cd "$out"
cat >Phone.java <<'JAVA'
class ActivityNotFoundException extends RuntimeException {}
class Settings { static final String ACTION_APPLICATION_DETAILS_SETTINGS = "details"; }
record Uri(String scheme, String name) {
    static Uri fromParts(String scheme, String name, String fragment) {
        assert fragment == null;
        return new Uri(scheme, name);
    }
}
record Intent(String action, Uri uri) {}
class Main {
    int calls, outcome;
    String getPackageName() { return "synthetic.preview"; }
    void startActivity(Intent page) {
        calls++;
        assert page.equals(new Intent("details", new Uri("package", getPackageName())));
        if (outcome == 1) throw new ActivityNotFoundException();
        if (outcome == 2) throw new SecurityException();
    }
}
class Phone {
    static Main front, app = new Main();
JAVA
sed -n '/^    private static boolean go(Intent i)/,/^    }/p; /^    private static byte\[\] yes(/p' "$src" >>Phone.java
echo "    static byte[] ask(int what) { final int SETTINGS=$settings; switch (what) {" >>Phone.java
sed -n '/^                case SETTINGS:/p' "$src" >>Phone.java
cat >>Phone.java <<'JAVA'
        default: throw new AssertionError();
    }}
    public static void main(String[] args) {
        int settings = Integer.parseInt(args[0]);
        assert ask(settings) == null;
        for (int outcome : new int[]{1, 2}) {
            front = new Main();
            front.outcome = outcome;
            assert ask(settings) == null && front.calls == 1;
            front.outcome = 0;
            assert ask(settings).length == 0 && front.calls == 2;
        }
        System.out.println("Android settings: missing Activity, two launch failures and two retries passed");
    }
}
JAVA
java -XX:ActiveProcessorCount=1 -m jdk.compiler/com.sun.tools.javac.Main Phone.java
java -ea Phone "$settings"
