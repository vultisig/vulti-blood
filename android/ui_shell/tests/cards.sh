#!/bin/sh
# Exercise the real card AutoFill callbacks with synthetic JVM forms and a
# recording view, and test the Blood side of the request protocol on Linux.
set -eu
here=$(cd "$(dirname "$0")" && pwd)
src=$here/../java/com/vulti/blood
tmp=$(mktemp -d "${1:-${TMPDIR:-/tmp}}/card-form.XXXXXXXX")
trap 'rm -rf "$tmp"' EXIT
export BLOOD_OFFLINE=1 BLOOD_TOOLCHAIN_AUTO=0
cd "$tmp"
cat >Cards.java <<'JAVA'
import java.nio.ByteBuffer;
import java.nio.charset.StandardCharsets;
import java.util.*;
import java.util.concurrent.CountDownLatch;

class Phone {
JAVA
sed -n '/^    static final int RANG =/p; /^    private static .*\(read(byte\|wipe(byte\|bytes(String\)/p; /^    private static byte\[\] frame(/,/^    }/p; /^    static String\[\] parts(/,/^    }/p; /^    private static final class CardRead/,/^    static boolean checked(/{ /^    static boolean checked(/!p; }' "$src/Phone.java" >> Cards.java
sed -n '/^    private static volatile FillActivity over;/p; /^    static boolean current(FillActivity /p; /^    private static byte\[\] yes(/p; /^    private static .*byte\[\] links;/p; /^    private static synchronized byte\[\] appLinks(/,/^    }/p' "$src/Phone.java" >> Cards.java
cat >>Cards.java <<'JAVA'
    static void own(FillActivity a) { over = a; }
    static byte[] linksCall(byte[] a) {
        final int LINKS = 1;
        switch (LINKS) {
JAVA
sed -n '/^ *case LINKS:/p' "$src/Phone.java" >> Cards.java
cat >>Cards.java <<'JAVA'
            default: throw new AssertionError();
        }
    }
    static void checkOwnership() {
        byte[] read = new byte[0], first = {1,2,3}, second = {4,5,6};
        assert linksCall(read) == null;
        byte[] request = first.clone(), result = linksCall(request);
        wipe(request);
        wipe(result);
        byte[] outstanding = linksCall(read);
        assert Arrays.equals(outstanding, first);
        wipe(linksCall(read));
        assert Arrays.equals(linksCall(read), first);
        byte[] old = links;
        wipe(linksCall(second));
        assert Arrays.equals(old, new byte[first.length]);
        assert Arrays.equals(outstanding, first);
        wipe(outstanding);
        assert Arrays.equals(linksCall(read), second);
    }
    static BloodView view;
    static boolean approved;
    static String[] words(Object c, String s) { return new String[]{s}; }
    static boolean checked(String s) { return approved; }
    static void beside(Runnable r) { r.run(); }
    static class BloodView {
        byte[] previous;
        int events;
        boolean reject, stall, detach;
        boolean postEvent(int what, byte[] request) {
            ++events;
            assert what == CARDS && request.length == 9;
            if (reject) return false;
            if (stall) { previous = request; return true; }
            if (previous != null) assert !cardAnswer(previous, frame("stale"));
            previous = request;
            assert cards(false).length == 0;
            assert cardAnswer(request, request[0] == 1 ? frame("demo", "1234", "sample", "test", "synthetic") : frame("1"));
            assert !cardAnswer(request, frame("duplicate"));
            if (detach) view = null;
            return true;
        }
    }
}
class AssistStructure { boolean card, bad; }
class Intent {
    AssistStructure form;
    boolean getBooleanExtra(String key, boolean absent) { return true; }
    AssistStructure getParcelableExtra(String key) { return form; }
    Intent putExtra(String key, Object o) { return this; }
}
class AutofillManager { static final String EXTRA_ASSIST_STRUCTURE = "", EXTRA_AUTHENTICATION_RESULT = ""; }
class Form {
    AssistStructure source;
    static Form of(Object context, AssistStructure s) {
        if (s.bad) throw new IllegalArgumentException();
        Form f = new Form(); f.source = s; return f;
    }
    boolean card() { return source.card; }
}
class Dataset {}
class FillResponse {
    static class Builder { void addDataset(Dataset d) {} FillResponse build() { return new FillResponse(); } }
}
class Fill {
    static Dataset card(Object context, Form f, String... fields) {
        assert f.source == ((FillActivity)context).intent.form;
        assert Arrays.equals(fields, new String[]{"demo", "1234", "sample", "test", "synthetic"});
        return new Dataset();
    }
}
class FillActivity {
    Intent intent = new Intent();
    Form form;
    static final int RESULT_OK = 1;
    boolean done, result, destroyed, delayed;
    Runnable waiting;
    Intent getIntent() { return intent; }
    static final String CARDS = "cards";
    String[] asks() { throw new AssertionError(); }
    void finish() { done = true; }
    boolean isFinishing() { return done; }
    boolean isDestroyed() { return destroyed; }
    void runOnUiThread(Runnable r) { if (delayed) waiting = r; else r.run(); }
    void setResult(int code, Intent i) { result = code == RESULT_OK; }
JAVA
sed -n '/^    private boolean cards(/p; /^    private boolean cardForm(/,/^    }/p; /^    private void carded(/,/^    }/p' "$src/FillActivity.java" >>Cards.java
echo '    void start() {' >>Cards.java
sed -n '/^        if (cards() ?/p' "$src/FillActivity.java" >>Cards.java
echo '        if (isFinishing()) return; Phone.own(this);' >>Cards.java
sed -n '/^        if (cards()) { Phone.beside/p' "$src/FillActivity.java" >>Cards.java
cat >>Cards.java <<'JAVA'
    }
    public static void main(String[] args) {
        Phone.checkOwnership();
        class ShareActivity extends FillActivity {}
        class PasskeyActivity extends FillActivity {}
        FillActivity share = new ShareActivity(), passkey = new PasskeyActivity();
        assert !share.cards() && !passkey.cards();
        Phone.BloodView v = Phone.view = new Phone.BloodView();
        for (int test = 0; test < 5; test++) {
            FillActivity c = new FillActivity();
            if (test != 0) {
                c.intent.form = new AssistStructure();
                c.intent.form.bad = test == 1;
                c.intent.form.card = test >= 3;
            }
            Phone.approved = test != 3;
            c.start();
            assert c.done && c.result == (test == 4);
            assert v.events == (test == 4 ? 1 : 0);
        }
        for (String mode : List.of("current", "closed", "destroyed", "replaced")) {
            FillActivity a = new FillActivity();
            a.intent.form = new AssistStructure();
            a.intent.form.card = true;
            a.delayed = true;
            a.start();
            assert a.waiting != null && !a.done && !a.result;
            if (mode.equals("closed")) a.finish();
            if (mode.equals("destroyed")) a.destroyed = true;
            if (mode.equals("replaced")) Phone.own(new FillActivity());
            a.waiting.run();
            assert a.done && a.result == mode.equals("current") : mode;
        }
        v.stall = true;
        assert Phone.cards(true).length == 0;
        v.stall = false;
        assert Arrays.equals(Phone.cards(false), new String[]{"1"});
        v.reject = true;
        assert Phone.cards(true).length == 0;
        v.reject = false;
        v.detach = true;
        assert Phone.cards(true).length == 0;
        assert Phone.cards(true).length == 0;
        System.out.println("JNI link ownership, card forms, cancellation, timeout, stale answers and view replacement passed");
    }
}
JAVA
java -XX:ActiveProcessorCount=1 -Xmx128m -m jdk.compiler/com.sun.tools.javac.Main -source 17 -target 17 -nowarn Cards.java
java -XX:ActiveProcessorCount=1 -Xmx64m -ea FillActivity
echo 'Package { name: "app", src: ".", caps: [] }' >package.blood
echo 'namespace app' >card.blood
sed -n '/^fn card_details(/,/^}/p' "$here/../entry.blood" >>card.blood
cat >card_tests.blood <<'BLOOD'
namespace app
test "card presence, detail and malformed requests remain distinct" {
    assert card_details([]) == .None
    assert card_details([1]) == .None
    assert card_details([1,0,0,0,0,0,0,1]) == .None
    assert card_details([2,0,0,0,0,0,0,0,1]) == .None
    assert card_details([0,0,0,0,0,0,0,0,1]) == .Some(false)
    assert card_details([1,0,0,0,0,0,0,0,2]) == .Some(true)
}
BLOOD
blood test
