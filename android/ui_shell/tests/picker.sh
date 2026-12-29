#!/bin/sh
# Exercise the live Android picker ticket routing with in-memory callbacks.
set -eu
here=$(cd "$(dirname "$0")" && pwd)
src=$here/../java/com/vulti/blood/Phone.java
d=$(mktemp -d "${1:-${TMPDIR:-/tmp}}/picker.XXXXXXXX")
trap 'rm -rf "$d"' EXIT
cd "$d"
cat >Phone.java <<'JAVA'
import java.nio.ByteBuffer;
import java.nio.charset.StandardCharsets;
import java.util.*;
class Phone {
    static class Queue {
        ArrayDeque<Runnable> tasks = new ArrayDeque<>();
        boolean reject;
        boolean post(Runnable r) { if (reject) return false; tasks.add(r); return true; }
        void execute(Runnable r) { if (!post(r)) throw new IllegalStateException(); }
        void run() { while (!tasks.isEmpty()) tasks.remove().run(); }
    }
    static final Queue main = new Queue(), beside = new Queue();
    static class Eye {
        static long active;
        static void stop(long ticket) { if (active == ticket) active = 0; }
    }
    static class Activity { static final int RESULT_OK = 1; }
    static class Main {
        int code, closed;
        boolean reject, ending;
        void startActivityForResult(Intent i, int n) {
            if (reject) throw new SecurityException();
            code = n;
        }
        void finishActivity(int n) { closed = n; }
        boolean isFinishing() { return ending; }
    }
    static class Intent {
        static final String ACTION_CREATE_DOCUMENT = "create", CATEGORY_OPENABLE = "open", EXTRA_TITLE = "title";
        Intent(String ignored) {}
        Intent addCategory(String c) { return this; }
        Intent setType(String type) { return this; }
        Intent putExtra(String key, String text) { return this; }
        Object getData() { return this; }
    }
    static Main front;
    static Object view;
    static String text(byte[] b) { return "sample.txt"; }
    static String called(Object u) { return "sample.txt"; }
    static final byte SAVE = 2;
    static int writes;
    static void write(Object u, byte[] b) { assert b[0] == 7; writes++; }
    static void tell(int code) {}
JAVA
sed -n '/^    static final byte NO =/p; /^    static final int RANG =/p; /^    private static final byte YES =/p; /^    static void end(Main /p; /^    private static void wipe(/p; /^    private static byte\[\] bytes(/p; /^    private static final HashMap<Long, byte\[\]> came/,/^    private interface Work /p; /^    private interface Then /,/^    private static void pick(long /{ /^    private static void pick(long /!p; }' "$src" >>Phone.java
echo '    static void save(long n, byte[] b) { byte[] a = {}; switch (SAVE) {' >>Phone.java
sed -n '/^            case SAVE: {/,/^            }/p' "$src" >>Phone.java
cat >>Phone.java <<'JAVA'
    } }
    public static void main(String[] args) {
        Eye.active = 42;
        done(42, said(CAMERA_IS));
        leave(42);
        Eye.active = 43;
        main.run();
        assert Eye.active == 43;
        leave(43);
        main.run();
        done(43, said(CAMERA_IS));
        assert Eye.active == 0 && left.isEmpty() && answer(43) == null;
        Eye.active = 44;
        done(44, said(CAMERA_IS));
        leave(44);
        main.run();
        assert Eye.active == 0 && answer(44) == null;
        Intent result = new Intent("answer");
        for (String mode : List.of("ok", "back", "abandon", "before", "after", "owner", "replaced", "destroyed", "failed", "finish", "worker", "post", "missing")) {
            Main a = new Main(), b = new Main();
            front = mode.equals("missing") ? null : a;
            main.reject = mode.equals("post");
            beside.reject = mode.equals("worker");
            a.reject = mode.equals("failed");
            a.ending = mode.equals("finish");
            writes = 0;
            byte[] payload = {7, 8, 9};
            long n = ++last;
            save(n, payload);
            if (mode.equals("before")) leave(n);
            main.run();
            if (mode.equals("owner")) {
                back(b, a.code, 1, result);
                assert picking(a) && !picking(b) && payload[0] == 7;
            }
            if (mode.equals("abandon")) { leave(n); main.run(); assert a.closed == a.code && a.code != 0; }
            if (mode.equals("destroyed")) end(a);
            back(a, a.code, mode.equals("back") ? 0 : 1, result);
            back(a, a.code, 1, result);
            if (mode.equals("after")) leave(n);
            if (mode.equals("replaced")) front = b;
            beside.run();
            main.run();
            assert writes == (mode.equals("ok") || mode.equals("owner") ? 1 : 0) : mode;
            assert Arrays.equals(payload, new byte[3]) && !picking(a) && left.isEmpty() : mode;
            byte[] answer = answer(n);
            if (Set.of("before", "abandon", "after").contains(mode)) assert answer == null;
            else if (writes > 0) assert answer[0] == SAVED;
            else assert answer[0] == CANCELLED || answer[0] == FAILED;
        }
        main.reject = beside.reject = false;
        Main owner = front = new Main();
        save(30, new byte[]{7});
        main.run();
        int first = owner.code;
        save(31, new byte[]{7});
        main.run();
        int second = owner.code;
        leave(30);
        main.run();
        assert first != second && owner.closed == first && picking(owner);
        back(owner, first, 1, result);
        back(owner, second, 1, result);
        beside.run();
        assert !picking(owner) && answer(30) == null && answer(31)[0] == SAVED;
        System.out.println("Android chooser passed 13 lifecycle cases and two independent tickets");
    }
}
JAVA
java -XX:ActiveProcessorCount=1 -Xmx128m -m jdk.compiler/com.sun.tools.javac.Main -source 17 -target 17 -nowarn Phone.java
java -XX:ActiveProcessorCount=1 -Xmx64m -ea Phone
