#!/bin/sh
# Test the Android import reader with in-memory streams only.
set -eu
here=$(cd "$(dirname "$0")" && pwd)
src=$here/../java/com/vulti/blood/Phone.java
d=$(mktemp -d "${1:-${TMPDIR:-/tmp}}/phone-streams.XXXXXXXX")
trap 'rm -rf "$d"' EXIT
cd "$d"
cat >Streams.java <<'JAVA'
import java.io.*;
import java.util.*;
import java.nio.ByteBuffer;
class Streams {
JAVA
sed -n '/^    private static byte\[\] photoBatch(/,/^    }/p; /^    private static void wipe(byte/p; /^    private static byte\[\] whole(InputStream/,/^    }/p' "$src" >>Streams.java
cat >>Streams.java <<'JAVA'
    static final byte PHOTOS_ARE = 12;
    record Uri(int size) {}
    static final List<byte[]> opened = new ArrayList<>();
    static final List<Long> limits = new ArrayList<>();
    static byte[] whole(Uri u, long limit) throws IOException {
        limits.add(limit);
        if (u.size == -1) throw new IOException();
        if (u.size == -2) throw new SecurityException();
        if (u.size == -3) throw new OutOfMemoryError("synthetic");
        if (u.size > limit) return null;
        byte[] bytes = new byte[u.size];
        Arrays.fill(bytes, (byte)u.size);
        opened.add(bytes);
        return bytes;
    }
    static void batches() {
        Uri a = new Uri(5), b = new Uri(1);
        // A large item between two that fit should not lose either neighbor.
        byte[] result = photoBatch(Arrays.asList(a, new Uri(2), null, b, a), 3 * 19);
        assert limits.equals(List.of(10L, 1L, 1L));
        assert Arrays.equals(result, new byte[]{12,0,0,0,3, 0,0,0,5,5,5,5,5,5, 0,0,0,1,1});
        limits.clear();
        assert Arrays.equals(photoBatch(List.of(a,b), 0), new byte[]{12,0,0,0,2});
        assert limits.isEmpty();
        assert Arrays.equals(photoBatch(List.of(), 100), new byte[]{12,0,0,0,0});
        assert Arrays.equals(photoBatch(List.of(new Uri(-1), new Uri(-2), new Uri(0), b), Long.MAX_VALUE),
            new byte[]{12,0,0,0,3, 0,0,0,1,1});
        for (long n : limits) assert n == (256L << 20);
        try { photoBatch(List.of(a, new Uri(-3)), 100); throw new AssertionError(); }
        catch (OutOfMemoryError expected) { assert expected.getMessage().equals("synthetic"); }
        assert opened.size() == 5;
        for (byte[] bytes : opened) assert Arrays.equals(bytes, new byte[bytes.length]);
        System.out.println("Photo batches passed aggregate limits, partial replies, denial and cleanup");
    }
    static class Recording extends ByteArrayInputStream {
        List<byte[]> seen = new ArrayList<>();
        int stall;
        Recording(byte[] in) { super(in); }
        public int read(byte[] b, int at, int count) {
            seen.add(b);
            if (stall == 1) { Arrays.fill(b, (byte)42); return 0; }
            if (stall == 2) { Arrays.fill(b, (byte)42); throw new IllegalStateException(); }
            return super.read(b, at, count);
        }
        void check(byte[] result, int limit) {
            for (byte[] b : seen) {
                assert b.length <= limit;
                if (b != result) assert Arrays.equals(b, new byte[b.length]);
            }
        }
    }
    public static void main(String[] args) throws Exception {
        batches();
        for (int cap : new int[]{0, 1, 255, 65536, 65537, 133133, 262144}) {
            for (int n : new int[]{0, Math.max(0, cap - 1), cap, cap + 1, cap * 2}) {
                byte[] bytes = new byte[n];
                for (int i = 0; i < n; i++) bytes[i] = (byte)(31 * i + 1);
                Recording in = new Recording(bytes);
                byte[] result = whole(in, cap, Long.MAX_VALUE);
                if (n > cap) assert result == null;
                else assert Arrays.equals(result, bytes);
                if (n == cap && cap > 0) {
                    byte[] last = in.seen.get(in.seen.size() - 1);
                    // The probe can supply the last byte before a bulk read sees the final buffer.
                    if (last.length == cap) assert result == last;
                    else assert last.length + 1 == cap;
                }
                in.check(result, cap);
            }
        }
        for (int how : new int[]{0, 1, 2}) {
            Recording in = new Recording(new byte[1]);
            in.stall = how;
            try { whole(in, 20, how == 0 ? Long.MIN_VALUE : Long.MAX_VALUE); throw new AssertionError(); }
            catch (IOException e) { assert how < 2; }
            catch (IllegalStateException e) { assert how == 2; }
            if (how == 0) assert in.seen.isEmpty();
            in.check(null, 20);
        }
        System.out.println("Import streams passed 35 size cases, deadline, stall and failed read");
    }
}
JAVA
java -XX:ActiveProcessorCount=1 -Xmx128m -m jdk.compiler/com.sun.tools.javac.Main -source 17 -target 17 -nowarn Streams.java
java -XX:ActiveProcessorCount=1 -Xmx64m -ea Streams
