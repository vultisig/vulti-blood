#!/bin/sh
# text-whole.sh ASSEMBLED_ANDROID      how many pixels a point is when the system's text size grows the whole window: BloodView's own function, by numbers.
set -eu
here=$(cd "$(dirname "$0")" && pwd); ws=$(cd "${1:?assembled Android workspace}" && pwd); tmp=$(mktemp -d "${TMPDIR:-/tmp}/text-whole.XXXXXXXX"); trap 'rm -rf "$tmp"' EXIT
v=$ws/pkg/ui/android/java/org/bloodlang/ui/BloodView.java
{
    echo 'class Whole {'
    sed -n '/^    static float wholeScale(/,/^    }/p' "$v"
    cat <<'JAVA'
    static void is(float got, float want) { if (Math.abs(got - want) > 0.001f) throw new AssertionError(got + " is not " + want); }
    public static void main(String[] a) {
        is(wholeScale(2.625f, 17 * 2.625f, 1080), 2.625f);              // 100 %: as it was
        is(wholeScale(2.625f, 17 * 2.625f * 1.3f, 1080), 3.4125f);      // 130 %
        is(wholeScale(2.625f, 17 * 2.625f * 0.85f, 1080), 2.23125f);    // 85 %
        is(wholeScale(2.625f, 17 * 2.625f * 2f, 720), 720 / 195f);      // never narrower than 195 points
        is(wholeScale(2f, 17 * 2f * 2f, 360), 2f);                      // a window that is narrower already is not enlarged
        is(wholeScale(2f, 17 * 2f * 0.85f, 360), 1.7f);
        for (float t : new float[] { 0f, -1f, Float.NaN, Float.POSITIVE_INFINITY }) is(wholeScale(2f, t, 1080), 2f);
    }
}
JAVA
} > "$tmp/Whole.java"
cd "$tmp"; java -XX:ActiveProcessorCount=1 -Xmx128m -ea Whole.java
# The sheets have a curve of their own and must not ask for it; the app must, once.
java=$here/../java/com/vulti/blood
[ "$(grep -l 'growWhole()' "$java"/*.java | xargs -n1 basename)" = Main.java ] || { echo "growWhole is asked for elsewhere than in Main.java"; exit 1; }
echo "a point under the system's text size: ok"
