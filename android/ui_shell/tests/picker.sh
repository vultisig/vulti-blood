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
import java.io.IOException;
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
        int code, closed, launches;
        Intent launched;
        boolean noImages, noDocuments, noWifi;
        boolean reject, ending;
        void startActivityForResult(Intent i, int n) {
            launches++;
            if (reject) throw new SecurityException();
            if (noWifi) throw new ActivityNotFoundException();
            if (noImages && MediaStore.ACTION_PICK_IMAGES.equals(i.getAction())) {
                code = n;
                throw new ActivityNotFoundException();
            }
            if (noDocuments && Intent.ACTION_OPEN_DOCUMENT.equals(i.getAction())) throw new ActivityNotFoundException();
            if (noImages && launches == 2) assert code == n;
            launched = i;
            code = n;
        }
        void finishActivity(int n) { closed = n; }
        boolean isFinishing() { return ending; }
    }
    static class Intent {
        static final String ACTION_CREATE_DOCUMENT = "create", CATEGORY_OPENABLE = "open", EXTRA_TITLE = "title";
        static final String ACTION_OPEN_DOCUMENT = "files", EXTRA_ALLOW_MULTIPLE = "many";
        String action, category, mime;
        Map<String,Object> extras = new HashMap<>();
        Intent(String action) { this.action = action; }
        String getAction() { return action; }
        boolean hasExtra(String key) { return extras.containsKey(key); }
        Intent addCategory(String c) { category = c; return this; }
        Intent setType(String type) { mime = type; return this; }
        Intent putExtra(String key, Object value) { extras.put(key, value); return this; }
        Uri getData() { return new Uri(); }
        ArrayList<?> sent; ArrayList<Integer> results;
        Intent putParcelableArrayListExtra(String k, ArrayList<?> v) { assert k.equals("list"); sent = v; return this; }
        ArrayList<Integer> getIntegerArrayListExtra(String k) { assert k.equals("results"); return results; }
        ClipData getClipData() { return new ClipData(); }
    }
    static class ActivityNotFoundException extends RuntimeException {}
    static class Build { static class VERSION { static int SDK_INT; } }
    static class MediaStore {
        static final String ACTION_PICK_IMAGES = "photos", EXTRA_PICK_IMAGES_MAX = "limit";
        static int getPickImagesMaxLimit() { assert Build.VERSION.SDK_INT >= 33; return 3; }
    }
    static class Settings { static final String ACTION_WIFI_ADD_NETWORKS = "wifi", EXTRA_WIFI_NETWORK_LIST = "list", EXTRA_WIFI_NETWORK_RESULT_LIST = "results"; static final int ADD_WIFI_RESULT_SUCCESS = 0, ADD_WIFI_RESULT_ADD_OR_UPDATE_FAILED = 1, ADD_WIFI_RESULT_ALREADY_EXISTS = 2; }
    record WifiNetworkSuggestion(String ssid, String pass) { static class Builder { String s, p; Builder setSsid(String x) { s = x; return this; } Builder setWpa2Passphrase(String x) { if (!StandardCharsets.US_ASCII.newEncoder().canEncode(x)) throw new IllegalArgumentException(); p = x; return this; } WifiNetworkSuggestion build() { return new WifiNetworkSuggestion(s, p); } } }
    static class Uri { Uri getUri() { return this; } }
    static class ClipData {
        int getItemCount() { return 7; }
        Uri getItemAt(int k) { return new Uri(); }
    }
    static byte[] photoBatch(List<Uri> all, long room) {
        return new byte[]{(byte) all.size()};
    }
    static Main front;
    static Object view;
    static String text(byte[] b) { return b.length == 0 ? "sample.txt" : new String(b, StandardCharsets.UTF_8); }
    static String called(Object u) { return "sample.txt"; }
    static final byte SAVE = 2;
    static int writes;
    static void fill(Object u, byte[] b) throws IOException { assert b[0] == 7; writes++; }
    // Whether a key's copy counts is key-copies.sh's.
    static boolean taken(Uri u, byte[] b) { return false; }
    static boolean same(Uri u, byte[] b) { return false; }
    // What can be deleted, and when, is key-copies.sh's.
    static String listed(Uri u) { return "1/sample.csv"; }
    static byte[] keyKept(Uri u, byte[] b) { return said(SAVED, "", new byte[0]); }
    static void tell(int code) {}
JAVA
sed -n '/^    private static final java.util.regex.Pattern ONLY =/p; /^    static final byte NO =/p; /^    static final int RANG =/p; /^    private static final byte YES =/p; /^    static void end(Main /p; /^    private static void wipe(/p; /^    private static byte\[\] bytes(/p; /^    private static final HashMap<Long, byte\[\]> came/,/^    private interface Work /p; /^    private interface Then /,/^    private static void pick(long /{ /^    private static void pick(long /!p; }' "$src" >>Phone.java
sed -n '/^    private static Intent imageDocuments(/,/^    private static byte.* photoBatch(/{ /^    private static byte.* photoBatch(/!p; }' "$src" >> Phone.java
sed -n '/^    private static void join(long /,/^    }/p; /^    private static boolean joined(int /p' "$src" | sed 's/android\.net\.wifi\.//g' >> Phone.java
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
        // Join: what Android's page gets and what its answer means; nobody's word is said of a no, and the password's bytes are wiped.
        for (String mode : List.of("saved", "there", "failed", "no list", "no", "none of them", "open", "odd")) {
            Main m = front = new Main();
            m.noWifi = mode.equals("none of them");
            byte[] pass = mode.equals("open") ? new byte[0] : bytes(mode.equals("odd") ? "é" : "made up words");
            long n = ++last;
            join(n, "Test net", pass);
            for (byte b : pass) assert b == 0;
            main.run();
            if (!mode.equals("odd")) {
                assert m.noWifi || m.launched.action.equals("wifi") && ((WifiNetworkSuggestion) m.launched.sent.get(0)).equals(new WifiNetworkSuggestion("Test net", mode.equals("open") ? null : "made up words"));
                Intent r = new Intent("answer");
                if (!mode.equals("no list")) r.results = new ArrayList<>(List.of(mode.equals("there") ? 2 : mode.equals("failed") ? 1 : 0));
                if (!m.noWifi) back(m, m.code, mode.equals("no") ? 0 : 1, r);
                beside.run();
            }
            byte[] a = answer(n);
            byte want = switch (mode) { case "saved", "there", "open" -> YES; case "failed", "odd" -> NO; case "none of them" -> TEXT; default -> CANCELLED; };
            assert a[0] == want && !picking(m) : mode;
            if (want == TEXT) assert new String(a, 5, a.length - 5, StandardCharsets.UTF_8).equals("This phone can't add networks from apps");
        }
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
        long id = 100;
        for (int api : new int[]{31, 33}) for (int most : new int[]{1, 3, 4}) {
            Build.VERSION.SDK_INT = api;
            for (boolean absent : new boolean[]{false, true}) {
                Main m = front = new Main();
                m.noImages = absent;
                photos(++id, most);
                main.run();
                boolean supported = api >= 33 && most <= 3;
                boolean system = supported && !absent;
                assert m.launches == (supported && absent ? 2 : 1);
                Intent launched = m.launched;
                assert launched.mime.equals("image/*");
                if (system) {
                    assert launched.action.equals(MediaStore.ACTION_PICK_IMAGES);
                    assert launched.extras.equals(most == 1 ? Map.of() : Map.of("limit", most));
                } else {
                    assert launched.action.equals(Intent.ACTION_OPEN_DOCUMENT) && launched.category.equals(Intent.CATEGORY_OPENABLE);
                    assert launched.extras.equals(most == 1 ? Map.of() : Map.of("many", true));
                }
                back(m, m.code, 1, result);
                beside.run();
                assert answer(id)[0] == most && !picking(m);
            }
        }
        for (boolean denied : new boolean[]{false, true}) {
            Main m = front = new Main();
            m.noImages = m.noDocuments = true;
            m.reject = denied;
            photos(++id, 1);
            main.run();
            assert m.launches == (denied ? 1 : 2);
            assert answer(id)[0] == FAILED && !picking(m);
        }
        System.out.println("Android chooser passed 13 lifecycle cases, two independent tickets and 14 photo paths");
    }
}
JAVA
java -XX:ActiveProcessorCount=1 -Xmx128m -m jdk.compiler/com.sun.tools.javac.Main -source 17 -target 17 -nowarn Phone.java
java -XX:ActiveProcessorCount=1 -Xmx64m -ea Phone
