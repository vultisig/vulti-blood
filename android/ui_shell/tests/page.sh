#!/bin/sh
# Exercise the actual Android PDF shim with synthetic descriptors and pixels.
set -eu
here=$(cd "$(dirname "$0")" && pwd)
out=$(mktemp -d "${1:-${TMPDIR:-/tmp}}/page.XXXXXXXX")
trap 'rm -rf "$out"' EXIT
cd "$out"
cat > PageTest.java <<'JAVA'
import java.io.*;
import java.nio.ByteBuffer;
import java.util.Arrays;
class PageTest {
    static int written, mode, raw, copies, pages, pixels;
    static class OsConstants { static int MFD_CLOEXEC, SEEK_SET; }
    static class Os {
        static FileDescriptor memfd_create(String name, int flags) { raw++; return new FileDescriptor(); }
        static int write(FileDescriptor fd, byte[] data, int at, int n) {
            assert at == written && n == data.length - written;
            if (mode == 1) return 0;
            written++;
            return 1;
        }
        static void lseek(FileDescriptor fd, int offset, int origin) { assert written == 3 && offset == 0; }
        static void close(FileDescriptor fd) { raw--; }
    }
    static class ParcelFileDescriptor implements AutoCloseable {
        boolean open = true;
        static ParcelFileDescriptor dup(FileDescriptor fd) { copies++; return new ParcelFileDescriptor(); }
        public void close() { if (open) copies--; open = false; }
    }
    static int[] lastRow;
    static byte[] abandoned;
    static byte[] said(byte tag) { return new byte[]{tag}; }
    static void wipe(byte[] b) { if (b != null) { Arrays.fill(b, (byte)0); abandoned = b; } }
    static class Bitmap {
        int getWidth() { return mode == 8 ? 16385 : 2; }
        int getHeight() { return 2; }
        void getPixels(int[] row, int offset, int stride, int x, int y, int w, int h) {
            assert offset == 0 && stride == 2 && x == 0 && w == 2 && h == 1;
            lastRow = row;
            row[0] = y == 0 ? 0xff0c2238 : 0x80007fff;
            if (mode == 7 && y == 1) throw new IllegalStateException();
            row[1] = y == 0 ? 0x00090807 : 0x0100feff;
        }
        enum Config { ARGB_8888 }
        static Bitmap createBitmap(int width, int height, Config config) {
            assert width == 1024 && height == 2048;
            pixels++;
            return new Bitmap();
        }
        void recycle() { pixels--; }
    }
    static class PdfRenderer implements AutoCloseable {
        ParcelFileDescriptor file;
        PdfRenderer(ParcelFileDescriptor fd) throws IOException {
            if (mode == 2) throw new IOException();
            file = fd;
        }
        Page openPage(int n) {
            assert n == 0;
            if (mode == 3) throw new IllegalArgumentException();
            pages++;
            return new Page();
        }
        public void close() { file.close(); }
        static class Page implements AutoCloseable {
            static int RENDER_MODE_FOR_DISPLAY;
            int getWidth() { return 100; }
            int getHeight() { return 200; }
            void render(Bitmap m, Object clip, Object transform, int display) {
                if (mode == 4) throw new IllegalStateException();
                if (mode == 5) throw new OutOfMemoryError();
            }
            public void close() { pages--; }
        }
    }
JAVA
sed -n '/^    static final byte NO =/p; /^    private static final byte YES =/p; /^    private static byte\[\] plain(/,/^    }/p; /^    private static Bitmap page(/,/^    }/p' "$here/../java/com/vulti/blood/Phone.java" >> PageTest.java
cat >> PageTest.java <<'JAVA'
    public static void main(String[] args) throws Exception {
        for (mode = 0; mode <= 5; mode++) {
            written = 0;
            try {
                Bitmap m = page(new byte[3], 2048);
                assert mode == 0 && pixels == 1;
                m.recycle();
            } catch (IOException e) { assert mode == 1 || mode == 2; }
              catch (IllegalArgumentException e) { assert mode == 3; }
              catch (IllegalStateException e) { assert mode == 4; }
              catch (OutOfMemoryError e) { assert mode == 5; }
            assert raw == 0 && copies == 0 && pages == 0 && pixels == 0 : mode;
        }
        for (mode = 6; mode <= 8; mode++) {
            pixels++;
            try {
                byte[] b = plain(new Bitmap());
                if (mode == 8) assert Arrays.equals(b, new byte[]{NO});
                else {
                    assert mode == 6;
                    assert Arrays.equals(b, new byte[]{14,0,0,0,2,0,0,0,2, -1,12,34,56, 0,9,8,7, -128,0,127,-1, 1,0,-2,-1});
                }
            } catch (IllegalStateException e) {
                assert mode == 7;
                assert Arrays.equals(abandoned, new byte[25]);
            }
            assert pixels == 0 && Arrays.equals(lastRow, new int[2]);
        }
        System.out.println("Android PDF shim passed 6 synthetic cases and 3 ARGB transfers");
    }
}
JAVA
java -XX:ActiveProcessorCount=1 -Xmx128m -m jdk.compiler/com.sun.tools.javac.Main -source 17 -target 17 -nowarn PageTest.java
timeout 15 java -XX:ActiveProcessorCount=1 -Xmx64m -ea PageTest
