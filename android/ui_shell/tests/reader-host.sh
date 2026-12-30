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
