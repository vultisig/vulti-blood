#!/bin/sh
# Check the permission dispatch contract, with no Android runtime or actual prompt.
set -eu
src=$(cd "$(dirname "$0")/../java/com/vulti/blood" && pwd)
work=$(mktemp -d "${1:-${TMPDIR:-/tmp}}/notify.XXXXXXXX")
trap 'rm -rf "$work"' EXIT
cd "$work"
cat > Phone.java <<'JAVA'
class Build { static class VERSION { static int SDK_INT; } }
class Main {
    boolean shown = true, finishing, destroyed, refused;
    Runnable leave;
    int prompts;
    boolean isFinishing() { return finishing; }
    boolean isDestroyed() { return destroyed; }
    void requestPermissions(String[] which, int id) {
        assert which.length == 1 && which[0].equals("android.permission.POST_NOTIFICATIONS") && id == 1;
        if (refused) throw new SecurityException();
        prompts++;
    }
JAVA
sed -n '/^    boolean cameraVisible(/p; /^    void askToNotify(/p; /^    boolean askToNotify(/,/^    }/p' "$src/Main.java" >>Phone.java
cat >> Phone.java <<'JAVA'
}
class Phone {
    static Main front;
    static Queue main;
    static class Queue {
        Runnable pending;
        boolean blocked;
        boolean post(Runnable job) {
            if (blocked) return false;
            assert pending == null;
            pending = job;
            return true;
        }
    }
    static int answer;
    static boolean cancelled;
    static boolean abandoned(long n) { assert n == 99; return cancelled; }
    static void done(long n, byte[] a) {
        assert n == 99 && answer == 0 && a.length == 1 && !cancelled;
        answer = a[0];
    }
JAVA
sed -n '/^    private static final int OPEN =/p; /^    static final byte NO =/p; /^    private static final byte YES =/p; /^    private static byte\[\] said(byte what)/p; /^    static boolean hosts(/p' "$src/Phone.java" >>Phone.java
cat >> Phone.java <<'JAVA'
    static void dispatch(long n, int what) {
        switch (what) {
JAVA
sed -n '/^            case NOTIFY:/,/^            default:/{ /^            default:/!p; }' "$src/Phone.java" >>Phone.java
cat >> Phone.java <<'JAVA'
            default: throw new AssertionError();
        }
    }
    static void check(int api, int path) {
        Build.VERSION.SDK_INT = api;
        answer = 0;
        cancelled = false;
        main = new Queue();
        Main owner = new Main();
        front = path == 1 ? null : owner;
        main.blocked = path == 2;
        dispatch(99, NOTIFY);
        if (api < 33) {
            assert answer == YES && main.pending == null;
            return;
        }
        if (path == 1 || path == 2) {
            assert answer == FAILED && main.pending == null;
            return;
        }
        assert answer == 0 && main.pending != null;
        switch (path) {
            case 3: front = new Main(); break;
            case 4: owner.shown = false; break;
            case 5: owner.finishing = true; break;
            case 6: owner.destroyed = true; break;
            case 7: owner.leave = () -> {}; break;
            case 8: owner.refused = true; break;
            case 9: cancelled = true; break;
        }
        main.pending.run();
        assert answer == (path == 0 ? YES : cancelled ? 0 : FAILED);
        assert owner.prompts == (path == 0 ? 1 : 0);
        if (front != owner) assert front.prompts == 0;
    }
    public static void main(String[] args) {
        for (int api : new int[] {33, 36}) for (int path = 0; path <= 9; path++) check(api, path);
        check(31, 0);
        check(32, 1);
        System.out.println("22 Android notification dispatch cases passed");
    }
}
JAVA
java -XX:ActiveProcessorCount=1 -m jdk.compiler/com.sun.tools.javac.Main Phone.java
java -ea Phone
