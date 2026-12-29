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
{
    echo 'namespace app.phone'
    sed -n '/^const WAKE:/p; /^const BESIDE:/p; /^const OVER:/p; /^pub fn wake_sheet(/p; /^pub fn beside(/p; /^pub fn over(/p; /^fn big(/p; /^pub fn wake(/,/^}/p; /^pub fn woke(/,/^}/p' "$here/../phone.blood" | sed 's/ needs { Java }//'
} > phone.blood
cp "$here/sheet_wake_tests.blood" "$here/phone_wake_tests.blood" .
blood test
# Exercise Phone.ask's WAKE arm against a recording Handler.
cat > Wake.java <<'JAVA'
import java.nio.ByteBuffer;
import java.util.Arrays;
class BloodView {
    int callbacks;
    byte[] last;
    boolean postEvent(int what, byte[] payload) {
        assert what == Wake.WOKE || what == Wake.DONE;
        last = payload;
        callbacks++;
        return true;
    }
}
class FillActivity {
    boolean finished;
    int delivered;
    boolean isFinishing() { return finished; }
    boolean isDestroyed() { return false; }
    void over(String[] parts) { assert parts.length == 1; delivered++; }
}
class Wake {
    static BloodView view;
    static long last, forgotten;
    static Wake beside = new Wake();
    static Runnable duringWork;
    static long blood(int what, long n, byte[] a) {
        if (what == FORGET) { forgotten = n; return 0; }
        assert what == RUN;
        if (duringWork != null) duringWork.run();
        return n + 10;
    }
    void execute(Runnable r) { next = r; }
    boolean post(Runnable r) { next = r; return true; }
    static String[] parts(byte[] b) { return new String[]{"synthetic"}; }
    static byte[] number(long n) { return ByteBuffer.allocate(8).putLong(n).array(); }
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
sed -n '/^    private static final int SAY =/p; /^    private static volatile FillActivity over;/,/^    private static volatile SheetTarget drawn;/p; /^    private static SheetTarget target(/,/^    }/p; /^    static void over(FillActivity /,/^    static void under(/p' "$src" >> Wake.java
echo '    static final int WAKE = 16, BESIDE = 43, OVER = 44; static byte[] ask(int what, byte[] a, byte[] b) { switch (what) {' >> Wake.java
sed -n '/^                case WAKE: {/,/^                }/p; /^                case BESIDE: {/,/^                }/p; /^                case OVER: {/,/^                }/p' "$src" >> Wake.java
cat >> Wake.java <<'JAVA'
        default: throw new AssertionError();
    } }
    public static void main(String[] args) {
        byte[] delay = number(400), sheet = {1};
        view = new BloodView();
        assert ask(WAKE, delay, sheet) == null;
        FillActivity a = new FillActivity(), b = new FillActivity(), c = new FillActivity();
        BloodView first = new BloodView(), second = new BloodView();
        over(a);
        sheet = number(draws(a, first));
        main.accepting = false;
        assert ask(WAKE, delay, sheet) == null;
        main.accepting = true;
        assert ask(WAKE, delay, sheet) != null;
        main.next.run();
        assert first.callbacks == 1 && first.last == null;
        assert ask(WAKE, delay, sheet) != null;
        Runnable timer = main.next;
        assert ask(OVER, sheet, new byte[0]) != null;
        assert ask(BESIDE, number(17), sheet) != null;
        over(b);
        assert draws(a, first) == 0;
        byte[] fresh = number(draws(b, second));
        under(a);
        timer.run();
        main.next.run();
        beside.next.run();
        assert forgotten == 17 && a.delivered == 0 && b.delivered == 0;
        assert first.callbacks == 1 && second.callbacks == 0;
        assert ask(WAKE, delay, sheet) == null;
        assert ask(BESIDE, number(18), sheet) == null;
        assert ask(OVER, sheet, new byte[0]) == null;
        assert ask(OVER, fresh, new byte[0]) != null;
        main.next.run();
        assert b.delivered == 1;
        assert ask(BESIDE, number(19), fresh) != null;
        beside.next.run();
        assert second.callbacks == 1 && ByteBuffer.wrap(second.last).getLong() == 29;
        assert ask(BESIDE, number(20), fresh) != null;
        duringWork = () -> over(c);
        beside.next.run();
        assert forgotten == 30 && second.callbacks == 1;
        byte[] active = number(draws(c, new BloodView()));
        assert ask(OVER, active, new byte[0]) != null;
        under(c);
        main.next.run();
        assert c.delivered == 0;
        long due = 0x0102030405060708L;
        byte[] packet = ByteBuffer.allocate(16).putLong(400).putLong(due).array();
        assert ask(WAKE, packet, new byte[0]) != null;
        Arrays.fill(packet, (byte) 0);
        main.next.run();
        assert view.last.length == 8 && ByteBuffer.wrap(view.last).getLong() == due;
        assert view.callbacks == 1 && first.callbacks == 1 && second.callbacks == 1;
        System.out.println("Wake delivery, rejection and view ownership passed");
    }
}
JAVA
java -m jdk.compiler/com.sun.tools.javac.Main -source 17 -target 17 -nowarn Wake.java
java -ea -cp . Wake
