#!/bin/sh
# Android request and frame callbacks with synthetic permissions and byte arrays.
set -eu
here=$(cd "$(dirname "$0")" && pwd)
src=$here/../java/com/vulti/blood
d=$(mktemp -d "${1:-${TMPDIR:-/tmp}}/camera-life.XXXXXXXX")
trap 'rm -rf "$d"' EXIT
cd "$d"
cat >Test.java <<'JAVA'
import java.util.Arrays;
import java.nio.ByteBuffer;
record Size(int getWidth, int getHeight) {}
record Rect(int left, int top, int right, int bottom) {
    boolean isEmpty() { return right<=left || bottom<=top; }
}
class Surface { static final int ROTATION_90=1, ROTATION_270=3; }
class Matrix {
    float x, y, angle, cx, cy;
    void setScale(float x, float y, float cx, float cy) {
        this.x=x; this.y=y; this.cx=cx; this.cy=cy;
    }
    void postRotate(float angle, float cx, float cy) {
        assert this.cx==cx && this.cy==cy;
        this.angle=angle;
    }
}
class Image {
    static class Plane {
        ByteBuffer getBuffer() { return ByteBuffer.wrap(new byte[]{42}); }
        int getRowStride() { return 1; }
    }
    int getWidth() { return 1; }
    int getHeight() { return 1; }
    Plane[] getPlanes() { return new Plane[]{new Plane()}; }
}
class Main {
    boolean shown = true, finishing, destroyed;
    boolean isFinishing() { return finishing; }
    boolean isDestroyed() { return destroyed; }
    Runnable leave;
    boolean unavailable, granted;
    int checkSelfPermission(String permission) { return granted ? 0 : -1; }
    void requestPermissions(String[] permissions, int code) {
        assert permissions.length==1 && permissions[0].equals("android.permission.CAMERA") && code==2;
        if (unavailable) throw new SecurityException();
    }
    void answer() { Runnable r=leave; leave=null; r.run(); }
JAVA
sed -n '/^    boolean cameraVisible(/p; /^    boolean leaveForCamera(/,/^    }/{ s/android.content.pm.PackageManager.PERMISSION_GRANTED/0/g; p; }' "$src/Main.java" >>Test.java
cat >>Test.java <<'JAVA'
}
class FrameLayout {
    static class LayoutParams {
        int leftMargin, topMargin, width, height;
        LayoutParams(int w, int h) { width=w; height=h; }
    }
}
class Eye {
    static class View {
        FrameLayout.LayoutParams bounds;
        Rect clip;
        float alpha;
        int outlines;
        void setClipBounds(Rect r) { clip=r; }
        void setLayoutParams(FrameLayout.LayoutParams p) { bounds=p; }
        void invalidateOutline() { outlines++; }
        void setAlpha(float a) { alpha=a; }
    }
    final View view = new View();
    float radius;
    static int opened;
    static void open(Main m, long ticket, Came c) { opened++; now = new Eye(ticket, c); c.with(Phone.CAMERA_IS); }
    final Main main = new Main();
    final Came came;
    Eye(long ticket, Came callback) { this.ticket=ticket; came=callback; streaming=true; }
    private void end() { over=true; if (now == this) now=null; }
JAVA
sed -n '
    /^    private static Matrix previewTransform(/,/^    }/p
    /^    static Runnable placement(/,/^    }/p
    /^    static void place(long /,/^    }/p
    /^    private volatile boolean streaming;/p
    /^    static boolean current(long /,/^    }/p
    /^    static void stop(Main /,/^    }/p
    /^    private final long ticket;/p
    /^    static void stop(long /,/^    }/p
    /^    private void put(Image /,/^    }/p
    /^    interface Came /p
    /^    private volatile boolean over;/p
    /^    private boolean told;/p
    /^    private static volatile Eye now;/p
    /^    private static byte\[\] last;/p
    /^    private void tell(/p
    /^    private void publish(/,/^    }/p
' "$src/Eye.java" >>Test.java
cat >>Test.java <<'JAVA'
    static void rotations() {
        Size sensorSize = new Size(1920, 1080);
        for (int sensor : new int[]{0,90,180,270}) for (int rotation=0;rotation<4;rotation++) {
            for (int[] view : new int[][]{{360,640},{640,360},{373,373},{301,601}}) {
                int w=view[0], h=view[1];
                Matrix m=previewTransform(w,h,sensorSize,sensor,rotation);
                assert m.cx==w/2f && m.cy==h/2f && m.angle==-90*rotation;
                float width=rotation%2==0 ? w*m.x : h*m.y;
                float height=rotation%2==0 ? h*m.y : w*m.x;
                boolean portrait=(sensor/90+rotation)%2==1;
                assert Math.abs(width/height-(portrait ? 9f/16 : 16f/9))<0.0001;
                assert width+0.001>=w && height+0.001>=h;
                assert Math.abs(width-w)<0.001 || Math.abs(height-h)<0.001;
            }
        }
    }
    static void frames() {
        byte[] first = {1}, next = {2}, stale = {3}, late = {4};
        int[] replies={0};
        Eye before=now=new Eye(7L, b -> replies[0]++);
        before.publish(first);
        before.publish(next);
        assert first[0]==0 && next==last;
        Eye after=now=new Eye(4294967303L, b -> replies[0]++);
        before.publish(stale);
        assert stale[0]==0 && next==last && next[0]==2;
        Rect clip=new Rect(0,0,240,400);
        place(7, 1, 2, 3, 4, 5f, clip, 1);
        assert after.view.bounds == null && after.view.alpha == 0;
        place(4294967303L, 10, 12, 240, 400, 5f, clip, 1);
        assert after.view.alpha == 1 && after.view.outlines == 1 && after.radius == 5f;
        assert after.view.bounds.leftMargin == 10 && after.view.bounds.topMargin == 12;
        assert after.view.bounds.width == 240 && after.view.bounds.height == 400;
        place(7, 0, 0, 0, 0, 0f, clip, 0);
        assert after.view.alpha == 1;
        ByteBuffer data=ByteBuffer.allocate(48).putLong(4294967303L);
        for (float f : new float[]{-8,-30,120,200,12,13,45,73,165,0.25f}) data.putFloat(f);
        Runnable update=placement(data.rewind(), 2);
        Arrays.fill(data.array(),(byte)0);
        update.run();
        assert after.view.alpha==0.25f && after.radius==24;
        assert after.view.bounds.leftMargin==-16 && after.view.bounds.topMargin==-60;
        assert after.view.bounds.width==240 && after.view.bounds.height==400;
        assert after.view.clip.equals(new Rect(26,90,146,330));
        place(4294967303L, 0, 0, 0, 0, 0f, clip, 0);
        assert after.view.alpha == 0;
        stop(before.main);
        assert current(4294967303L) && !current(7);
        stop(7);
        assert now==after && !after.over;
        after.put(new Image());
        assert Arrays.equals(last, new byte[]{0,0,0,1, 0,0,0,1, 0,0,0,1, 0,0,0,1, 0,0,0,7, 42});
        assert next[0]==0;
        byte[] current=last;
        after.streaming=false;
        assert !current(4294967303L);
        byte[] offline={11};
        after.publish(offline);
        assert offline[0]==0 && last==current;
        stop(4294967303L);
        assert now==null && after.over;
        after.publish(late);
        assert late[0]==0 && current==last;
        before.tell(Phone.CAMERA_IS);
        before.tell(Phone.FAILED);
        assert replies[0]==1;
        Eye latest=now=new Eye(31, b -> {});
        stop(latest.main);
        assert now==null && latest.over && !current(31);
    }
}
class Phone {
    static final byte FAILED=1, CAMERA_IS=2;
    static Main front;
    static long left;
    static int failed, opened;
    static boolean abandoned(long n) { return n==left; }
    static byte[] said(byte b) { return new byte[]{b}; }
    static void done(long n, byte[] b) { if (b[0]==FAILED) failed++; else opened++; }
JAVA
sed -n '/^    private static void requestCamera(/,/^    }/p' "$src/Phone.java" >>Test.java
cat >>Test.java <<'JAVA'
    static void requests() {
        Main m=front=new Main();
        left=1;
        requestCamera(m,1);
        assert m.leave==null;
        requestCamera(m,2);
        left=2;
        m.answer();
        assert Eye.opened==0 && failed==0;
        requestCamera(m,3);
        m.shown=false;
        m.answer();
        assert Eye.opened==0 && failed==1;
        m.shown=true;
        requestCamera(m,4);
        front=new Main();
        m.answer();
        assert Eye.opened==0 && failed==2;
        m=front;
        requestCamera(m,5);
        requestCamera(m,6);
        m.answer();
        assert Eye.opened==1 && opened==1 && failed==3;
        m.finishing=true;
        requestCamera(m,7);
        m.finishing=false;
        m.destroyed=true;
        requestCamera(m,8);
        assert m.leave==null && failed==5;
        m.destroyed=false;
        m.unavailable=true;
        requestCamera(m,9);
        assert m.leave==null && m.cameraVisible() && failed==6;
        m.unavailable=false;
        requestCamera(m,10);
        m.answer();
        assert opened==2 && m.leave==null;
        m.granted=true;
        requestCamera(m,11);
        assert opened==3 && m.leave==null;
    }
}
class Test {
    public static void main(String[] args) {
        Phone.requests();
        Eye.frames();
        Eye.rotations();
        System.out.println("Camera permission, ownership, cancellation and 64 preview orientations passed");
    }
}
JAVA
java -XX:ActiveProcessorCount=1 -m jdk.compiler/com.sun.tools.javac.Main Test.java
java -XX:ActiveProcessorCount=1 -ea Test
