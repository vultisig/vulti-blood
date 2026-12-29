#!/bin/sh
# Real ShareActivity callbacks against synthetic senders, without Android or file access.
set -eu
here=$(cd "$(dirname "$0")" && pwd)
src=$here/../java/com/vulti/blood
d=$(mktemp -d "${1:-${TMPDIR:-/tmp}}/share.XXXXXXXX")
trap 'rm -rf "$d"' EXIT
cd "$d"
sed '/^package /d; /^import android\./d; s/^public final class ShareActivity/final class ShareActivity/' "$src/ShareActivity.java" > Shares.java
cat >>Shares.java <<'JAVA'
record Uri(String getScheme) {}
record Item(Uri getUri, CharSequence getText) {}
record ClipData(Item... items) {
    int getItemCount() { return items.length; }
    Item getItemAt(int n) { return items[n]; }
}
class Intent {
    static final String ACTION_SEND="send", ACTION_SEND_MULTIPLE="multi", ACTION_VIEW="view", EXTRA_TEXT="text", EXTRA_STREAM="stream";
    String action;
    CharSequence text;
    Object stream;
    List<?> streams;
    ClipData clip;
    Uri data;
    boolean broken;
    String getAction() { return action; }
    Object getParcelableExtra(String key) { if (broken) throw new IllegalArgumentException(); return stream; }
    List<?> getParcelableArrayListExtra(String key) { return streams; }
    CharSequence getCharSequenceExtra(String key) { return text; }
    ClipData getClipData() { return clip; }
    Uri getData() { return data; }
}
class Context {}
abstract class FillActivity extends Context {
    final Intent intent = new Intent();
    int started, finished;
    boolean closing, destroyed;
    boolean isFinishing() { return closing; }
    boolean isDestroyed() { return destroyed; }
    Intent getIntent() { return intent; }
    abstract String[] asks();
    abstract boolean elsewhere();
    void runOnUiThread(Runnable r) { r.run(); }
    void startActivity(Intent i) { started++; }
    void finish() { finished++; }
}
class Phone {
JAVA
sed -n '/AtomicReference<byte\[\]> handed/p; /^    static void hand(/,/^    }/p; /^    private static final .* lent =/,/^    private static SharedFiles readFiles(/{ p; }; /^    private static SharedFiles readFiles(/,/^    }/{ /^    private static SharedFiles readFiles(/!p; }' "$src/Phone.java" >> Shares.java
cat >>Shares.java <<'JAVA'
    static List<Uri> got;
    static long last;
    static byte[] read;
    static boolean failed;
    static final Phone main=new Phone();
    static List<Runnable> deadlines=new ArrayList<>();
    void postDelayed(Runnable r,int delay) { deadlines.add(r); }
    static void ready(Context c) { got=new ArrayList<>(); }
    static String called(Uri u) {
        assert Thread.holdsLock(SharedFiles.class) && !Thread.holdsLock(Phone.class);
        return "sample";
    }
    static byte[] whole(Uri u,long limit) throws Exception {
        assert Thread.holdsLock(SharedFiles.class) && !Thread.holdsLock(Phone.class);
        if (failed) throw new Exception();
        got.add(u);
        return read=new byte[]{42};
    }
    static void wipe(byte[] b) { if (b!=null) java.util.Arrays.fill(b,(byte)0); }
    static byte[] frame(String... a) { return a[0].getBytes(); }
    static byte[] take() { return handed.getAndSet(null); }
    static int retained() { return lent.size(); }
    static void readBeforeExpiry() throws Exception {
        byte[] original = {1, 2, 3};
        lent.put(-1L, original);
        lent.put(-2L, tooLong);
        lent.put(-3L, new byte[0]);
        assert java.nio.ByteBuffer.wrap(sharedFile(-1, true)).getLong() == 3;
        assert java.nio.ByteBuffer.wrap(sharedFile(-2, true)).getLong() == Long.MAX_VALUE;
        assert java.nio.ByteBuffer.wrap(sharedFile(-3, true)).getLong() == 0;
        assert sharedFile(-2, false) == null && sharedFile(-3, false).length == 0;
        byte[] copy;
        Thread expiry = new Thread(() -> releaseFile(-1));
        synchronized (lent) {
            expiry.start();
            long deadline = System.nanoTime() + 3_000_000_000L;
            while (expiry.getState() != Thread.State.BLOCKED && expiry.isAlive() && System.nanoTime() < deadline) Thread.sleep(1);
            assert expiry.getState() == Thread.State.BLOCKED;
            copy = sharedFile(-1, false);
        }
        expiry.join(3000);
        assert !expiry.isAlive() && sharedFile(-1, false) == null && sharedFile(-1, true) == null;
        assert java.util.Arrays.equals(original, new byte[3]);
        assert java.util.Arrays.equals(copy, new byte[]{1, 2, 3});
        releaseFile(-2);
        releaseFile(-3);
    }
    static Intent toMain(ShareActivity a) { return new Intent(); }
    static void beside(Runnable r) { r.run(); }
}
class Shares {
    public static void main(String[] args) throws Exception {
        Phone.readBeforeExpiry();
        ShareActivity s = new ShareActivity();
        Intent i=s.intent;
        Uri one=new Uri("content"), two=new Uri("content"), local=new Uri("file");
        i.action="send";
        i.clip=new ClipData(new Item(null, new StringBuilder("https://example.test/")));
        assert !s.elsewhere() && s.asks()[1].equals("https://example.test/");
        i.text=new StringBuilder("styled");
        assert s.asks()[1].equals("styled");
        i.text="x".repeat(65537);
        assert s.asks()[1].length()==65536;
        i.clip=new ClipData(new Item(local,null),new Item(one,null),new Item(two,null));
        assert s.elsewhere() && Phone.got.size()==1 && Phone.got.get(0)==one;
        i.stream=two;
        assert s.elsewhere() && Phone.got.size()==1 && Phone.got.get(0)==two;
        i.broken=true;
        assert !s.elsewhere();
        i.action="multi";
        assert s.elsewhere() && Phone.got.size()==2 && Phone.got.get(1)==two;
        i.streams=List.of(two,"bad",local,one);
        assert s.elsewhere() && Phone.got.size()==2 && Phone.got.get(0)==two;
        i.streams=java.util.Collections.nCopies(25,one);
        assert s.elsewhere() && Phone.got.size()==20;
        i.action="view";
        i.data=local;
        assert !s.elsewhere();
        i.data=one;
        assert s.elsewhere() && Phone.got.size()==1 && Phone.got.get(0)==one;
        i.action="other";
        assert !s.elsewhere() && s.started==6 && s.finished==6;
        byte[] taken=Phone.take();
        assert new String(taken).equals("files");
        for (Runnable r : Phone.deadlines) r.run();
        assert taken[0]!=0 && Phone.retained()==0 && Phone.read[0]==0;
        Phone.hand("link");
        i.action="view";
        s.closing=true;
        assert s.elsewhere() && Phone.retained()==0 && Phone.read[0]==0;
        s.closing=false;
        s.destroyed=true;
        assert s.elsewhere() && Phone.retained()==0 && Phone.read[0]==0;
        s.destroyed=false;
        Phone.failed=true;
        assert s.elsewhere() && s.started==6 && s.finished==7;
        assert new String(Phone.take()).equals("link") && Phone.take()==null;
        System.out.println("Shares passed, including late cancellation, expiry and one-shot handoff");
    }
}
JAVA
java -XX:ActiveProcessorCount=1 -m jdk.compiler/com.sun.tools.javac.Main Shares.java
java -ea -XX:ActiveProcessorCount=1 Shares
