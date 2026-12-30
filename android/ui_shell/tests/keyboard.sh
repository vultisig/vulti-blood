#!/bin/sh
# Record the OS visibility request for the keyboard of a Blood-drawn field.
set -eu
src=$(cd "$(dirname "$0")/../java/com/vulti/blood" && pwd)/Phone.java
here=$(cd "$(dirname "$0")/.." && pwd)
op=$(sed -n 's/^const KEYBOARD: i32 = //p' "$here/phone.blood")
test -n "$op" && grep -q "KEYBOARD = $op[,;]" "$src" || { echo 'Keyboard bridge opcode mismatch' >&2; exit 1; }
ws=$(cd "${1:?workspace made by android/ui_shell/workspace.sh}" && pwd)
tmp=$(mktemp -d "${2:-${TMPDIR:-/tmp}}/keyboard.XXXXXXXX")
trap 'rm -rf "$tmp"' EXIT
cd "$tmp"
cat > Keyboard.java <<'JAVA'
class android {
    static class view {
        static class WindowInsets {
            static class Type { static int ime() { return 8; } }
            boolean visible;
            boolean isVisible(int type) { assert type == 8; return visible; }
        }
        static class inputmethod {
            static class InputMethodManager {
                int shows;
                void restartInput(Object v) {}
                void hideSoftInputFromWindow(Object token, int flags) {}
                void showSoftInput(Object v, int flags) { shows++; }
            }
        }
    }
}
class Main {
    boolean shown=true, finishing, destroyed;
    long displayTurn;
    boolean isFinishing() { return finishing; }
    boolean isDestroyed() { return destroyed; }
    android.view.inputmethod.InputMethodManager ime = new android.view.inputmethod.InputMethodManager();
    android.view.inputmethod.InputMethodManager getSystemService(Class<?> c) { return ime; }
}
class BloodView {
    int typing;
    String composing;
    BloodView editor = this;
    boolean focused = true, active = true;
    android.view.WindowInsets edges = new android.view.WindowInsets();
    Main owner = Keyboard.front;
    Main getContext() { return owner; }
    android.view.WindowInsets getRootWindowInsets() { return edges; }
    Object getWindowToken() { return null; }
    boolean hasWindowFocus() { return active; }
    boolean isFocused() { return focused; }
    void requestFocus() { focused = true; }
    long fieldId() { return 0; }
    void post(Runnable callback) { callback.run(); }
JAVA
sed -n '/^    private void typeInto(/,/^    }/p; /^    @Override public boolean onCheckIsTextEditor()/p' "$ws/pkg/ui/android/java/org/bloodlang/ui/BloodView.java" | sed 's/@Override //; s/private void typeInto/void typeInto/' >>Keyboard.java
cat >>Keyboard.java <<'JAVA'
}
class Keyboard {
    static Keyboard main = new Keyboard();
    static BloodView view;
    static Main front;
JAVA
sed -n '/^    static boolean hosts(/p; /^    private static boolean visible(/,/^    }/p' "$src" >>Keyboard.java
cat >>Keyboard.java <<'JAVA'
    Runnable next;
    boolean post(Runnable callback) { next = callback; return true; }
    static byte[] yes(boolean ok) { return ok ? new byte[0] : null; }
    static byte[] request() {
        final int KEYBOARD = 50;
        switch (KEYBOARD) {
JAVA
sed -n '/^                case KEYBOARD: {/,/^                }/p' "$src" >>Keyboard.java
cat >>Keyboard.java <<'JAVA'
            default: throw new AssertionError();
        }
    }
    public static void main(String[] args) {
        assert request() == null;
        for (String state : new String[]{"hidden", "shown", "replaced", "blur", "background", "stopped", "detached",
                                         "owner", "other", "hiddenActivity", "resumed", "finishing", "destroyed"}) {
            Main m = front = new Main();
            BloodView v = view = new BloodView();
            v.typeInto(1);
            v.typeInto(1);
            assert m.ime.shows == 1;
            assert request() != null;
            switch (state) {
                case "shown": v.edges.visible = true; break;
                case "replaced": view = new BloodView(); break;
                case "blur": v.focused = false; break;
                case "background": v.active = false; break;
                case "stopped": v.typeInto(0); break;
                case "owner": front = new Main(); break;
                case "other": v.owner = new Main(); break;
                case "hiddenActivity": m.shown = false; break;
                case "resumed": m.shown = false; m.displayTurn++; m.shown = true; break;
                case "finishing": m.finishing = true; break;
                case "destroyed": m.destroyed = true; break;
                case "detached": v.edges = null; break;
            }
            main.next.run();
            if (v.owner != m) assert v.owner.ime.shows == 0;
            assert m.ime.shows == (state.equals("hidden") ? 2 : 1) : state;
        }
        System.out.println("Android keyboard repeat tap and twelve stale or unnecessary requests passed");
    }
}
JAVA
java -XX:ActiveProcessorCount=1 -m jdk.compiler/com.sun.tools.javac.Main Keyboard.java
java -ea Keyboard
