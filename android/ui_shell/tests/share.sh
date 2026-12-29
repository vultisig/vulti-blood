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
abstract class FillActivity {
    final Intent intent = new Intent();
    int started, finished;
    Intent getIntent() { return intent; }
    abstract String[] asks();
    abstract boolean elsewhere();
    void runOnUiThread(Runnable r) { r.run(); }
    void startActivity(Intent i) { started++; }
    void finish() { finished++; }
}
class Phone {
JAVA
sed -n '/static final int FILES =/p' "$src/Phone.java" >> Shares.java
cat >>Shares.java <<'JAVA'
    static List<Uri> got;
    static boolean files(ShareActivity a, List<Uri> all) { got=all; return true; }
    static Intent toMain(ShareActivity a) { return new Intent(); }
    static void beside(Runnable r) { r.run(); }
}
class Shares {
    public static void main(String[] args) {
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
        System.out.println("Share text, streams, ClipData, invalid and capped shares passed");
    }
}
JAVA
java -XX:ActiveProcessorCount=1 -m jdk.compiler/com.sun.tools.javac.Main Shares.java
java -ea -XX:ActiveProcessorCount=1 Shares
