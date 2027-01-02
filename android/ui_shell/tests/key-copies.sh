#!/bin/sh
# A saved copy of the emergency key's picture counts once it was read back, and two are two documents that are both there. Synthetic providers and bytes alone.
set -eu
here=$(cd "$(dirname "$0")" && pwd)
src=$here/../java/com/vulti/blood/Phone.java
d=$(mktemp -d "${1:-${TMPDIR:-/tmp}}/key-copies.XXXXXXXX")
trap 'rm -rf "$d"' EXIT
cd "$d"
cat >Copies.java <<'JAVA'
import java.io.*;
import java.nio.ByteBuffer;
import java.nio.charset.StandardCharsets;
import java.util.*;
class Copies {
    /** An address; the same document may have several. */
    record Uri(String authority, String document, String path) { String getAuthority() { return authority; } String getPath() { return path; } }
    static class DocumentsContract { static String getDocumentId(Uri u) { if (u.document==null) throw new IllegalArgumentException(); return u.document; }
        static boolean deleteDocument(Object r, Uri u) { if (stuck) return false; if (!lies) files.remove(key(u)); return true; } }
    static boolean stuck, lies;
    static final Map<String,byte[]> files=new HashMap<>();
    static final Set<String> shut=new HashSet<>();
    static String key(Uri u) { return u.authority+"/"+(u.document==null ? u.path : u.document); }
    static class Resolver { InputStream openInputStream(Uri u) throws IOException {
        if (shut.contains(key(u))) throw new SecurityException();
        byte[] b=files.get(key(u)); if (b==null) throw new FileNotFoundException(); return new ByteArrayInputStream(b); } }
    static class App { Resolver getContentResolver() { return new Resolver(); } }
    static final App app=new App();
    static String called(Uri u) { return "Picture.png"; }
    static long size;
    static long size(Uri u) { return size; }
    static byte[] bytes(String s) { return s.getBytes(StandardCharsets.UTF_8); }
    static void wipe(byte[] b) { if (b!=null) Arrays.fill(b,(byte)0); }
JAVA
sed -n '/^    private static final byte YES =/p; /^    private static byte\[\] said(byte what, String/,/^    }/p; /^    private static byte\[\] whole(InputStream/,/^    }/p; /^    private static final java.util.LinkedHashMap<String, Uri> keys/p; /^    private static byte\[\] keyKept(Uri/p; /^    private static synchronized byte\[\] keyKept(/,/^    }/p; /^    private static String known(/,/^    }/p; /^    private static boolean same(/,/^    }/p; /^    private static boolean taken(/,/^    }/p; /^    private static final java.util.regex.Pattern ONLY =/p; /^    private static final HashMap<String, Uri> lists/p; /^    private static String listed(/,/^    }/p; /^    private static boolean deleted(/,/^    }/p' "$src" >>Copies.java
cat >>Copies.java <<'JAVA'
    static String save(Uri u, byte[] b, boolean writes) {
        if (writes) files.put(key(u), b.clone());
        ByteBuffer r=ByteBuffer.wrap(keyKept(u, b));
        byte what=r.get(); byte[] n=new byte[r.getInt()]; r.get(n); byte[] rest=new byte[r.remaining()]; r.get(rest);
        return (what==CHECKED ? "checked " : what==SAVED ? "saved " : "? ")+new String(n)+"|"+new String(rest).replace("\n",",");
    }
    static void is(String got, String want) { assert got.equals(want) : got; }
    public static void main(String[] a) throws Exception {
        byte[] key={1,2,3,4}, other={9,9,9};
        Uri one=new Uri("files","root:a/Picture.png","/document/1"), again=new Uri("files","root:a/Picture.png","/tree/x/document/1"), two=new Uri("files","root:a/Picture (1).png","/document/2"),
            cloud=new Uri("cloud","77","/document/77"), bare=new Uri("odd",null,"/some/where");
        is(save(one,key,true), "checked files/root:a/Picture.png|");
        // The same file chosen once more, under another address too: the same name for it, which Blood has counted.
        is(save(one,key,true), "checked files/root:a/Picture.png|");
        is(save(again,key,true), "checked files/root:a/Picture.png|");
        // Two files in one folder are two; so is one at another provider, and one whose provider has no name for it.
        is(save(two,key,true), "checked files/root:a/Picture (1).png|");
        is(save(cloud,key,true), "checked cloud/77|");
        is(save(bare,key,true), "checked odd//some/where|");
        // The first was deleted, the second written over: both are told.
        files.remove("files/root:a/Picture.png"); files.put("files/root:a/Picture (1).png", other);
        is(save(cloud,key,true), "checked cloud/77|files/root:a/Picture.png,files/root:a/Picture (1).png");
        is(save(cloud,key,true), "checked cloud/77|");
        // One that gives no read access, one that kept something else, one that kept more, and one that is no more: saved, and no copy.
        for (String how : new String[]{"shut","other","longer","none"}) {
            Uri u=new Uri("way",how,"/"+how);
            if (how.equals("shut")) shut.add(key(u));
            if (how.equals("other")) files.put(key(u), other);
            if (how.equals("longer")) files.put(key(u), new byte[]{1,2,3,4,5});
            is(save(u,key,how.equals("shut")), "saved Picture.png|");
        }
        // Another key's picture: the earlier one's copies are none of it.
        is(save(one,other,true), "checked files/root:a/Picture.png|cloud/77,odd//some/where");
        // Before it is written: a new document is empty or cannot be read; the same key may be there; anything else is left alone.
        Uri fresh=new Uri("files","new","/new");
        assert !taken(fresh,key); files.put(key(fresh), new byte[0]); assert !taken(fresh,key);
        files.put(key(fresh), key.clone()); assert !taken(fresh,key);
        for (byte[] had : new byte[][]{other, {1,2,3}, {1,2,3,4,5}, {1,2,3,5}}) { files.put(key(fresh), had); assert taken(fresh,key); }
        // Nobody may read it: what its provider says of its size.
        shut.add(key(fresh)); assert !taken(fresh,key); size=7; assert taken(fresh,key); size=0; shut.remove(key(fresh));
        for (String n : new String[]{"Picture 4821.png","Picture.png","Picture 0000.jpg","Emergency code 4821.png","Emergency code.png","Vulti backup 2026-01-01 4821.vultibackup"}) assert ONLY.matcher(n).matches() : n;
        for (String n : new String[]{"Picture 482.png","Picture 48210.png","My Picture 4821.png","Picture 4821.png.png","Vulti passwords 2026-01-01.csv"}) assert !ONLY.matcher(n).matches() : n;
        // A list of passwords: deleted by what the app was told, and only if it is gone.
        Uri list=new Uri("files","list","/list"), other2=new Uri("files","list2","/list2");
        files.put(key(list), key); files.put(key(other2), key);
        String said1=listed(list), said2=listed(other2);
        assert !said1.equals(said2) && said1.endsWith("/Picture.png");
        assert !deleted("Picture.png") && !deleted("") && files.containsKey(key(list));
        stuck=true; assert !deleted(said1); stuck=false; lies=true; assert !deleted(said1); lies=false;
        assert deleted(said1) && !files.containsKey(key(list)) && files.containsKey(key(other2)) && !deleted(said1);
        System.out.println("Copies of a key: the same file twice, written over, two in a folder, no read access, deleted and another key passed");
    }
}
JAVA
java -XX:ActiveProcessorCount=1 -Xmx128m -m jdk.compiler/com.sun.tools.javac.Main -source 17 -target 17 -nowarn Copies.java
timeout 15 java -XX:ActiveProcessorCount=1 -Xmx64m -ea Copies
