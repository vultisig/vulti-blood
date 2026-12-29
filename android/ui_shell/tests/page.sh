#!/bin/sh
# Exercise the actual Android PDF shim with synthetic descriptors and pixels.
set -eu
here=$(cd "$(dirname "$0")" && pwd)
out=$(mktemp -d "${1:-${TMPDIR:-/tmp}}/page.XXXXXXXX")
trap 'rm -rf "$out"' EXIT
cd "$out"
cat > PageTest.java <<'JAVA'
import java.io.*;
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
    static class Bitmap {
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
sed -n '/^    private static Bitmap page(/,/^    }/p' "$here/../java/com/vulti/blood/Phone.java" >> PageTest.java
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
        System.out.println("Android PDF shim passed 6 synthetic cases");
    }
}
JAVA
java -XX:ActiveProcessorCount=1 -Xmx128m -m jdk.compiler/com.sun.tools.javac.Main -source 17 -target 17 -nowarn PageTest.java
timeout 15 java -XX:ActiveProcessorCount=1 -Xmx64m -ea PageTest
