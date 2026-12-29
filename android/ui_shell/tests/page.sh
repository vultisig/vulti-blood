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
    static int written, mode, raw, copies, pages, pixels, opened;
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
        enum CompressFormat { JPEG, PNG }
        static ByteArrayOutputStream encoded;
        static boolean erased;
        void copyPixelsFromBuffer(ByteBuffer rgba) {
            assert rgba.remaining() == 4;
            if (mode == 14) throw new IllegalArgumentException();
        }
        boolean isMutable() { return mode != 13; }
        void eraseColor(int color) { assert color == 0 && isMutable(); erased = true; }
        boolean compress(CompressFormat format, int quality, ByteArrayOutputStream out) {
            assert format == (mode == 13 ? CompressFormat.JPEG : CompressFormat.PNG);
            assert quality == (mode == 13 ? 85 : 90);
            encoded = out;
            if (mode != 11) out.write(42);
            if (mode == 12) throw new OutOfMemoryError("synthetic");
            return mode != 10;
        }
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
        int getPageCount() { return 3; }
        Page openPage(int n) {
            assert n >= 0 && n < 3;
            opened = n;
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
sed -n '/^    static final byte NO =/p; /^    private static final byte YES =/p; /^    private static byte\[\] packed(/,/^    }/p; /^    private static byte\[\] plain(/,/^    }/p; /^    private static byte\[\] page(/,/^    }/p' "$here/../java/com/vulti/blood/Phone.java" >> PageTest.java
cat >> PageTest.java <<'JAVA'
    public static void main(String[] args) throws Exception {
        for (mode = 0; mode <= 5; mode++) {
            written = 0;
            try {
                byte[] result = page(new byte[3], 2048, 0);
                assert mode == 0 && pixels == 0 && opened == 0;
                assert result.length == 29 && result[0] == 15;
                assert ByteBuffer.wrap(result).getInt(9) == 3;
            } catch (IOException e) { assert mode == 1 || mode == 2; }
              catch (IllegalArgumentException e) { assert mode == 3; }
              catch (IllegalStateException e) { assert mode == 4; }
              catch (OutOfMemoryError e) { assert mode == 5; }
            assert raw == 0 && copies == 0 && pages == 0 && pixels == 0 : mode;
        }
        mode = 0;
        for (int index : new int[]{1, 2, 3, -1}) {
            opened = -1;
            written = 0;
            byte[] result = page(new byte[3], 2048, index);
            if (index < 0 || index >= 3) {
                assert opened == -1 && Arrays.equals(result, new byte[]{NO});
            } else {
                assert index == opened && result[0] == PAGE_ARGB;
                assert ByteBuffer.wrap(result).getInt(9) == 3;
                assert ByteBuffer.wrap(result).getInt(13) == 0xff0c2238;
            }
            assert raw == 0 && copies == 0 && pages == 0 && pixels == 0;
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
        for (mode = 9; mode <= 14; mode++) {
            pixels++;
            Bitmap.encoded = null;
            Bitmap.erased = false;
            try {
                byte[] b = mode == 13 ? packed(new Bitmap(), null, Bitmap.CompressFormat.JPEG, 85)
                    : packed(new Bitmap(), new byte[4], Bitmap.CompressFormat.PNG, 90);
                assert (mode == 9 || mode == 13) && Arrays.equals(b, new byte[]{42});
            } catch (IOException e) { assert mode == 10 || mode == 11; }
              catch (OutOfMemoryError e) { assert mode == 12; }
              catch (IllegalArgumentException e) { assert mode == 14; }
            assert pixels == 0 && Bitmap.erased == (mode != 13);
            if (mode == 14) assert Bitmap.encoded == null;
            else assert Arrays.equals(Bitmap.encoded.toByteArray(), new byte[Bitmap.encoded.size()]);
        }
        System.out.println("Android host passed 10 PDF cases, 3 ARGB transfers and 6 image encodes");
    }
}
JAVA
java -XX:ActiveProcessorCount=1 -Xmx128m -m jdk.compiler/com.sun.tools.javac.Main -source 17 -target 17 -nowarn PageTest.java
timeout 15 java -XX:ActiveProcessorCount=1 -Xmx64m -ea PageTest
