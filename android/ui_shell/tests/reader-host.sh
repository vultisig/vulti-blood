#!/bin/sh
# Exercise the SDK boundary before either host receives initial content.
set -eu
src=$(cd "$(dirname "$0")/../java/com/vulti/blood" && pwd)
tmp=$(mktemp -d "${1:-${TMPDIR:-/tmp}}/reader-host.XXXXXXXX")
trap 'rm -rf "$tmp"' EXIT
cd "$tmp"
cat > Check.java <<'JAVA'
class Build { static class VERSION { static int SDK_INT; } }
class View {
    static final int ACCESSIBILITY_DATA_SENSITIVE_YES = 1;
    boolean marked;
    void setAccessibilityDataSensitive(int mode) {
        assert Build.VERSION.SDK_INT >= 34 && mode == ACCESSIBILITY_DATA_SENSITIVE_YES;
        marked = true;
    }
}
class BloodView extends View {
    View[] children = {new View(), new View()};
    int getChildCount() { return children.length; }
    View getChildAt(int n) { return children[n]; }
}
class Phone {
JAVA
sed -n '/^    static void protectReader(/,/^    }/p' "$src/Phone.java" >> Check.java
cat >> Check.java <<'JAVA'
}
class Check {
    public static void main(String[] args) {
        for (int api = 31; api <= 36; api++) {
            Build.VERSION.SDK_INT = api;
            BloodView host = new BloodView();
            Phone.protectReader(host);
            assert host.marked == (api >= 34);
            for (View child : host.children) assert child.marked == host.marked;
        }
    }
}
JAVA
for activity in Main FillActivity; do
    awk '/ = new BloodView\(/ { name=$2; made++ }
        /Phone.protectReader\(/ { if (made != 1 || !index($0, "(" name ")") || given) exit 1; guard++ }
        /\.setInitialSnapshot\(/ { if (guard != 1) exit 1; given++ }
        END { if (made != 1 || guard != 1 || given != 1) exit 1 }' "$src/$activity.java"
done
java -XX:ActiveProcessorCount=1 -m jdk.compiler/com.sun.tools.javac.Main Check.java
java -XX:ActiveProcessorCount=1 -ea Check
echo "Main and FillActivity guard order and sensitive views at API 31 through 36 passed"

# Optional second argument is an absolute path to the assembled .25 workspace.
if test -n "${2:-}"; then
    projection=$2/pkg/ui/android/java/org/bloodlang/ui/BloodAccessibility.java
    cat > Projection.java <<'JAVA'
class Projection {
    boolean sensitive;
    boolean isAccessibilityDataSensitive() {
        if (Build.VERSION.SDK_INT < 34) throw new AssertionError();
        return sensitive;
    }
    void setAccessibilityDataSensitive(boolean value) {
        if (Build.VERSION.SDK_INT < 34) throw new AssertionError();
        sensitive = value;
    }
    public static void main(String[] args) {
        for (int api = 31; api <= 36; api++) for (int bit = 0; bit < 2; bit++) {
            Build.VERSION.SDK_INT = api;
            Projection host = new Projection();
            host.sensitive = bit != 0;
            Projection root = new Projection(), info = new Projection(), e = new Projection();
JAVA
    sed -n '/host.isAccessibilityDataSensitive()/p' "$projection" >> Projection.java
    cat >> Projection.java <<'JAVA'
            boolean expected = api >= 34 && bit != 0;
            assert root.sensitive == expected && info.sensitive == expected && e.sensitive == expected;
        }
    }
}
JAVA
    java -XX:ActiveProcessorCount=1 -m jdk.compiler/com.sun.tools.javac.Main Projection.java
    java -XX:ActiveProcessorCount=1 -ea Projection
    echo "Root, virtual descendants and events follow host sensitivity at API 31 through 36"
fi
