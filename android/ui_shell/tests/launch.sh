#!/bin/sh
# Run Main's handoff callbacks with a recording BloodView on JDK 17, no SDK or JNI.
set -eu
here=$(cd "$(dirname "$0")" && pwd)
src=$here/../java/com/vulti/blood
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
    int hands;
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
        if (code == Phone.HANDS) hands++;
        return true;
    }
}
class Phone {
    static boolean picking(Main m) { return false; }
    static BloodView view;
    static void hand(String... parts) { throw new AssertionError(); }
JAVA
sed -n '/^    static final int RANG =/p; /^    static void shows(/p; /^    static .* tell(int what)/p' "$src/Phone.java" >> "$d/Launch.java"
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
class Activity {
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
sed -n '/^    @Override protected void onNewIntent(/,/^        super.onStop();/p' "$src/Main.java" | sed 's/android.net.Uri/Uri/' >> "$d/Launch.java"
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
        System.out.println("Launch handoff passed both attachment orders, stop, resume and replay");
    }
}
JAVA
java -m jdk.compiler/com.sun.tools.javac.Main -source 17 -target 17 -nowarn -d "$d" "$d/Launch.java"
java -ea -cp "$d" Launch
