#!/bin/sh
# state.sh      What the screen of another app said, which had this one's place before the update, is nothing to Main: read at once, as Android 12 does, or piece by piece.
set -eu
here=$(cd "$(dirname "$0")" && pwd); main=$here/../java/com/vulti/blood/Main.java
d=$(mktemp -d "${1:-${TMPDIR:-/tmp}}/state.XXXXXXXX"); trap 'rm -rf "$d"' EXIT
# Before Android's own onCreate, which looks into it.
sed -n '/^    @Override protected void onCreate(Bundle state) {/,/^        super.onCreate(state);/p' "$main" | tr -d '\n ' | grep -q 'onCreate(Bundlestate){empty(state);super.onCreate(state);' || { echo "onCreate gives Android the state as it came" >&2; exit 1; }
cat > "$d/State.java" <<'J'
import java.util.*;
public class State {
    /** As Android 12's: all is read at the first touch, whatever it is; what cannot be read throws, and then nothing unread is left, but what came before it. */
    static class Bundle { boolean unread; final Map<String, Object> map = new HashMap<>(); int throwsMore;
        void touch() { if (unread) { unread = false; map.put("half", 1); throw new RuntimeException("ClassNotFoundException when unmarshalling"); } }
        void clear() { touch(); map.clear(); } Object get(String k) { touch(); return map.get(k); } boolean isEmpty() { touch(); return map.isEmpty(); } }
J
sed -n '/^    static void empty(Bundle state) {/,/^    }/p' "$main" >> "$d/State.java"
cat >> "$d/State.java" <<'J'
    static void ok(boolean b, String what) { if (!b) throw new AssertionError(what); System.out.println("PASS " + what); }
    public static void main(String[] a) {
        empty(null); ok(true, "no state");
        Bundle b = new Bundle(); b.map.put("x", 1); empty(b); ok(b.isEmpty(), "a state that reads: nothing of it is left");
        b = new Bundle(); b.unread = true; empty(b); ok(b.get("android:viewHierarchyState") == null && b.isEmpty(), "a state that cannot be read: Android finds an empty one");
    }
}
J
javac -d "$d" "$d/State.java" && java -ea -cp "$d" State
