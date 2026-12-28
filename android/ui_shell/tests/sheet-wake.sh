#!/bin/sh
# A synthetic view drives the actual delayed callback policy without Android.
set -eu
here=$(cd "$(dirname "$0")" && pwd)
export BLOOD_OFFLINE=1 BLOOD_TOOLCHAIN_AUTO=0
out=$(mktemp -d "${1:-${TMPDIR:-/tmp}}/sheet-wake.XXXXXXXX")
trap 'rm -rf "$out"' EXIT
cd "$out"
echo 'Package { name: "app", src: ".", caps: [] }' > package.blood
{
    echo 'namespace app'
    sed -n '/^@derive(Copy, Eq) enum SheetWake /p; /^fn SheetWake.request(/,/^}/p' "$here/../sheet_host.blood"
} > wake.blood
cp "$here/sheet_wake_tests.blood" .
blood test
# Exercise Phone.ask's WAKE arm against a recording Handler.
cat > Wake.java <<'JAVA'
import java.nio.ByteBuffer;
class BloodView {
    int callbacks;
    boolean postEvent(int what, byte[] payload) {
        assert what == Wake.WOKE && payload == null;
        callbacks++;
        return true;
    }
}
class Wake {
    static BloodView view, drawn;
    static Wake main = new Wake();
    Runnable next;
    boolean accepting = true;
    boolean postDelayed(Runnable callback, long delay) {
        assert delay == 400;
        if (!accepting) return false;
        next = callback;
        return true;
    }
JAVA
src="$here/../java/com/vulti/blood/Phone.java"
sed -n '/^    static final int RANG =/p; /^    private static byte\[\] yes(/p; /^    private static ByteBuffer read(/p' "$src" >> Wake.java
echo '    static final int WAKE = 16; static byte[] ask(int what, byte[] a, byte[] b) { switch (what) {' >> Wake.java
sed -n '/^                case WAKE: {/,/^                }/p' "$src" >> Wake.java
cat >> Wake.java <<'JAVA'
        default: throw new AssertionError();
    } }
    public static void main(String[] args) {
        byte[] delay = ByteBuffer.allocate(8).putLong(400).array(), sheet = {1};
        view = new BloodView();
        assert ask(WAKE, delay, sheet) == null;
        BloodView first = drawn = new BloodView();
        main.accepting = false;
        assert ask(WAKE, delay, sheet) == null;
        main.accepting = true;
        assert ask(WAKE, delay, sheet) != null;
        drawn = new BloodView();
        main.next.run();
        assert first.callbacks == 1 && drawn.callbacks == 0 && view.callbacks == 0;
        assert ask(WAKE, delay, new byte[0]) != null;
        main.next.run();
        assert view.callbacks == 1 && first.callbacks == 1 && drawn.callbacks == 0;
        System.out.println("Wake delivery, rejection and view ownership passed");
    }
}
JAVA
java -m jdk.compiler/com.sun.tools.javac.Main -source 17 -target 17 -nowarn Wake.java
java -ea -cp . Wake
