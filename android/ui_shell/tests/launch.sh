#!/bin/sh
# Run Main's handoff callbacks with a recording BloodView on JDK 17, no SDK or JNI.
set -eu
here=$(cd "$(dirname "$0")" && pwd)
src=$here/../java/com/vulti/blood
find_code=$(sed -n 's/^pub const FIND: i32 = //p' "$here/../phone.blood")
test -n "$find_code" && grep -Eq " FIND = $find_code[,;]" "$src/Phone.java" || { echo 'Find shortcut opcode mismatch' >&2; exit 1; }
d=$(mktemp -d)
trap 'rm -rf "$d"' EXIT
cat > "$d/Launch.java" <<'JAVA'
class View {
    interface OnAttachStateChangeListener {
        void onViewAttachedToWindow(View v);
        void onViewDetachedFromWindow(View v);
    }
}
class BloodView extends View {
    private OnAttachStateChangeListener listener;
    private boolean attached;
    int hands, finds, last;
    void addOnAttachStateChangeListener(OnAttachStateChangeListener l) { listener = l; }
    void attach() {
        attached = true;
        if (listener != null) listener.onViewAttachedToWindow(this);
    }
    void detach() {
        attached = false;
        if (listener != null) listener.onViewDetachedFromWindow(this);
    }
    boolean postEvent(int code, byte[] data) {
        if (!attached) return false;
        last = code;
        if (code == Phone.HANDS) hands++;
        if (code == Phone.FIND) finds++;
        return true;
    }
}
class Phone {
    static boolean picks;
    static boolean picking(Main m) { return picks; }
    static BloodView view;
    static Main front;
    static void hand(String... parts) { throw new AssertionError(); }
JAVA
sed -n '/^    static boolean hosts(/p; /^    static final int RANG =/p; /^    static void shows(/p; /^    static .* tell(int what)/p' "$src/Phone.java" >> "$d/Launch.java"
cat >> "$d/Launch.java" <<'JAVA'
}
class Intent {
    static final String ACTION_VIEW = "VIEW";
    boolean handed = true;
    String getAction() { return null; }
    Uri getData() { return null; }
    void setData(Uri unused) {}
    boolean getBooleanExtra(String key, boolean fallback) { return handed; }
    void removeExtra(String key) { handed = false; }
}
class Uri {}
class KeyEvent {
    static final int ACTION_DOWN=0, KEYCODE_F=34, META_CTRL_ON=4096, META_META_ON=65536;
    int mods, action, repeats;
    boolean cancelled;
    int getAction() { return action; }
    int getRepeatCount() { return repeats; }
    boolean isCanceled() { return cancelled; }
    boolean hasModifiers(int value) { return mods == value; }
}
class Activity {
    boolean claimed, finishing, destroyed, focus = true;
    boolean isFinishing() { return finishing; }
    boolean isDestroyed() { return destroyed; }
    boolean hasWindowFocus() { return focus; }
    public boolean onKeyShortcut(int key, KeyEvent event) { return claimed; }
    protected void onStart() {}
    protected void onStop() {}
    protected void onNewIntent(Intent i) {}
    boolean isChangingConfigurations() { return false; }
}
class Eye { static void stop(Main owner) {} }
class Main extends Activity {
    volatile boolean shown;
    volatile long displayTurn;
    void awake(boolean on) { assert !on; }
    Runnable leave;
    Main(BloodView view) {
JAVA
sed -n '/^        view.addOnAttachStateChangeListener(/,/^        });/p; /^        Phone.shows(view);/p' "$src/Main.java" >> "$d/Launch.java"
echo '        takes(new Intent()); }' >> "$d/Launch.java"
sed -n '/^    @Override public boolean onKeyShortcut(/,/^    }/p; /^    @Override protected void onNewIntent(/,/^        super.onStop();/p' "$src/Main.java" | sed 's/android.net.Uri/Uri/' >> "$d/Launch.java"
cat >> "$d/Launch.java" <<'JAVA'
    }
}
class Launch {
    public static void main(String[] args) {
        BloodView cold = new BloodView();
        Main a = new Main(cold);
        a.onStart();
        assert cold.hands == 0;
        cold.attach();
        assert cold.hands == 1 : "cold start lost the pending handoff";
        cold.detach();
        cold.attach();
        assert cold.hands == 1;
        Intent next = new Intent();
        a.onNewIntent(next);
        a.onNewIntent(next);
        assert cold.hands == 2;
        a.onStop();
        assert cold.last == 3 : "leaving the app was not told";
        // Blood hears of a picker of the app's own too: no frame comes under it, and the idle timer has to go on.
        Phone.picks = true;
        a.onStart();
        a.onStop();
        assert cold.last == 11 : "a picker over the app was not told: " + cold.last;
        Phone.picks = false;
        a.leave = () -> {};
        a.onStart();
        a.onStop();
        assert cold.last == 11 : "a question of Android's was not told: " + cold.last;
        a.leave = null;
        BloodView early = new BloodView();
        Main b = new Main(early);
        early.attach();
        assert early.hands == 0;
        b.onStart();
        assert early.hands == 1;
        early.detach();
        b.onNewIntent(new Intent());
        b.onStop();
        early.attach();
        assert early.hands == 1;
        b.onStart();
        assert early.hands == 2;
        for (int mod : new int[]{KeyEvent.META_CTRL_ON, KeyEvent.META_META_ON}) {
            for (int n = 0; n < 14; n++) {
                BloodView view = new BloodView();
                Main m = Phone.front = new Main(view);
                if (n != 1) view.attach();
                if (n != 2) m.onStart();
                if (n == 3) Phone.front = b;
                if (n == 4) m.focus = false;
                if (n == 5) m.finishing = true;
                if (n == 6) m.destroyed = true;
                if (n == 7) m.claimed = true;
                KeyEvent e = new KeyEvent();
                e.mods = mod;
                if (n == 8) e.repeats = 1;
                if (n == 9) e.action = 1;
                if (n == 10) e.cancelled = true;
                if (n == 11) e.mods |= 1;
                if (n == 12) e.mods = 0;
                boolean handled = m.onKeyShortcut(n == 13 ? 35 : KeyEvent.KEYCODE_F, e);
                assert handled == (n == 0 || n == 7);
                assert view.finds == (n == 0 ? 1 : 0);
            }
        }
        System.out.println("28 Android shortcut callbacks passed");
        System.out.println("Launch handoff passed both attachment orders, stop, resume and replay");
    }
}
JAVA
java -m jdk.compiler/com.sun.tools.javac.Main -source 17 -target 17 -nowarn -d "$d" "$d/Launch.java"
java -ea -cp "$d" Launch
