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
import java.util.function.Consumer;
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
class ImageReader {
    Image acquireLatestImage() { return new Image(); }
    Object getSurface() { return this; }
}
class CaptureRequest {
    static final int JPEG_ORIENTATION = 1;
    static class Builder {
        int angle;
        void set(int key, int value) { assert key==JPEG_ORIENTATION; angle=value; }
        void addTarget(Object target) { assert target instanceof ImageReader; }
        Builder build() { return this; }
    }
}
class CameraDevice {
    static final int TEMPLATE_STILL_CAPTURE=2;
    CaptureRequest.Builder createCaptureRequest(int template) {
        assert template==TEMPLATE_STILL_CAPTURE;
        return new CaptureRequest.Builder();
    }
}
class Image implements AutoCloseable {
    @Override public void close() {}
    static class Plane {
        ByteBuffer getBuffer() { return ByteBuffer.wrap(new byte[]{42}); }
        int getRowStride() { return 1; }
    }
    int getWidth() { return 1; }
    int getHeight() { return 1; }
    Plane[] getPlanes() { return new Plane[]{new Plane()}; }
}
class Main {
    void runOnUiThread(Runnable r) { r.run(); }
    boolean shown = true, finishing, destroyed;
    boolean isFinishing() { return finishing; }
    boolean isDestroyed() { return destroyed; }
    boolean overPicture;
    void overPicture(boolean on) { overPicture=on; }
    Runnable leave;
    boolean unavailable, granted;
    int checkSelfPermission(String permission) { return granted ? 0 : -1; }
    void requestPermissions(String[] permissions, int code) {
        assert permissions.length==1 && permissions[0].equals("android.permission.CAMERA") && code==2;
        if (unavailable) throw new SecurityException();
    }
    void answer() { Runnable r=leave; leave=null; r.run(); }
JAVA
sed -n '/^    boolean cameraVisible(/p; s/android.content.pm.PackageManager.PERMISSION_GRANTED/0/g; /^    boolean leaveForCamera(/,/^    }/p; /^    private boolean leaveFor(/,/^    }/p' "$src/Main.java" >>Test.java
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
        boolean shown=true;
        Runnable timeout;
        float getAlpha() { return alpha; }
        boolean isShown() { return shown; }
        View getDisplay() { return this; }
        int rotation;
        int getRotation() { return rotation; }
        boolean postDelayed(Runnable r, int delay) { assert delay==10000; timeout=r; return true; }
        int outlines;
        void setClipBounds(Rect r) { clip=r; }
        void setLayoutParams(FrameLayout.LayoutParams p) { bounds=p; }
        void invalidateOutline() { outlines++; }
        void setAlpha(float a) { alpha=a; }
        // A fade, told apart from a change at once.
        int fades, stopped;
        View animate() { return this; }
        View alpha(float a) { alpha=a; fades++; return this; }
        void setDuration(int ms) { assert ms==FADE_MS; }
        void cancel() { stopped++; }
    }
    final View view = new View(), shade = new View();
    private boolean whole;
    float[] freed;
    void leave(float[] free) { freed=free; }
    float radius;
    static int opened;
    static void open(Main m, long ticket, boolean photo, Came c) { opened++; now = new Eye(ticket, c); now.photo=photo; c.with(Phone.CAMERA_IS); }
    final Main main = new Main();
    final Came came;
    Eye(long ticket, Came callback) { this.ticket=ticket; came=callback; streaming=true; }
    final ImageReader frames = new ImageReader();
    final CameraDevice device = new CameraDevice();
    final Eye session=this, on=this;
    boolean photo;
    int sensorDegrees=90, captures, angle;
    Runnable queued;
    boolean post(Runnable r) { queued=r; return true; }
    void capture(CaptureRequest.Builder b, Object ignored, Eye on) {
        assert on==this;
        captures++;
        angle=b.angle;
    }
    private void end() { over=true; settle(null); if (now == this) now=null; }
JAVA
sed -n '
    /^    private static Matrix previewTransform(/,/^    }/p
    /^    static Runnable placement(/,/^    }/p
    /^    static void place(long /,/^    }/p
    /^    private static final int FADE_MS/p
    /^    private float wanted;/p
    /^    private void show(float/,/^    }/p
    /^    private void came(/,/^    }/p
    /^    private volatile boolean streaming;/p
    /^    static boolean current(long /,/^    }/p
    /^    static void stop(Main /,/^    }/p
    /^    private final long ticket;/p
    /^    static void stop(long /,/^    }/p
    /^    private boolean frontFacing,/p
    /^    private volatile Consumer<byte\[\]> pending;/p
    /^    static void shutter(/,/^    }/p
    /^    private void capture(/,/^    }/p
    /^    private void picture(/,/^    }/p
    /^    private void settle(/,/^    }/p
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
    static boolean nowPhoto() { return now.photo; }
    static void shots() {
        long ticket = 4294967310L;
        Eye e = now = new Eye(ticket, b -> {});
        java.util.List<byte[]> answers = new java.util.ArrayList<>();
        Phone.front=e.main;
        e.view.alpha=1;
        shutter(e.main,ticket,answers::add); // scanner
        e.photo=true;
        shutter(e.main,ticket,answers::add); // first preview hasn't arrived
        e.drawn=true;
        shutter(e.main,14L,answers::add);
        shutter(new Main(),ticket,answers::add);
        e.main.shown=false;
        shutter(e.main,ticket,answers::add);
        e.main.shown=true;
        e.view.alpha=0;
        shutter(e.main,ticket,answers::add);
        assert !e.fired && e.queued==null && answers.size()==6 && answers.stream().allMatch(a -> a==null);
        e.view.alpha=1;
        shutter(e.main,ticket,answers::add);
        shutter(e.main,ticket,answers::add); // only one shot in a session
        assert e.fired && answers.size()==7 && e.captures==0;
        e.queued.run();
        assert e.captures==1 && e.angle==90;
        e.picture(e.frames);
        e.view.timeout.run();
        assert answers.size()==8 && Arrays.equals(answers.get(7), new byte[]{10,0,0,0,0,42});
        for (int n=0;n<8;n++) {
            e=now=new Eye(ticket+n,b -> {});
            Phone.front=e.main;
            e.view.rotation=3;
            e.photo=e.drawn=true;
            e.view.alpha=1;
            shutter(e.main,e.ticket,answers::add);
            if (n==0) e.view.timeout.run();
            if (n==6) Phone.front=new Main(); // replacement before Camera2 dequeues
            e.queued.run();
            if (n==0 || n==6) assert e.captures==0;
            else assert e.captures==1 && e.angle==180;
            if (n==1) e.view.timeout.run();
            if (n==2) e.end();
            if (n==3) e.main.shown=false;
            if (n==4) now=new Eye(50,b -> {});
            if (n==5) e.streaming=false;
            if (n==7) Phone.front=new Main(); // replacement before delivery
            byte[] late={10,0,0,0,0,9};
            e.settle(late);
            assert Arrays.equals(late,new byte[6]) && answers.size()==9+n && answers.get(8+n)==null;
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
        place(7, 1, 2, 3, 4, 5f, clip, 1, null);
        assert after.view.bounds == null && after.view.alpha == 0;
        place(4294967303L, 10, 12, 240, 400, 5f, clip, 1, null);
        assert after.view.alpha == 1 && after.view.outlines == 1 && after.radius == 5f;
        assert after.view.bounds.leftMargin == 10 && after.view.bounds.topMargin == 12;
        assert after.view.bounds.width == 240 && after.view.bounds.height == 400;
        place(7, 0, 0, 0, 0, 0f, clip, 0, null);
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
        place(4294967303L, 0, 0, 0, 0, 0f, clip, 0, null);
        assert after.view.alpha == 0 && after.view.fades == 0 && !after.main.overPicture;
        // Over the whole screen it waits for the first frame, fades in once, and out again; what it leaves free comes behind its place.
        data=ByteBuffer.allocate(48+2*20).putLong(4294967303L);
        for (float f : new float[]{0,0,411,914,0,0,0,411,914,1, 16,64,48,48,24, 76,64,300,52,24}) data.putFloat(f);
        update=placement(data.rewind(), 2);
        Arrays.fill(data.array(),(byte)0);
        update.run();
        assert after.view.alpha==0 && after.view.fades==0 && !after.main.overPicture;
        assert Arrays.equals(after.freed, new float[]{32,128,96,96,48, 152,128,600,104,48});
        after.came();
        after.came();
        assert after.view.alpha==1 && after.view.fades==1 && after.main.overPicture;
        update.run();
        assert after.view.alpha==1 && after.view.fades==1;
        place(4294967303L, 0, 0, 0, 0, 0f, clip, 0, null);
        assert after.view.alpha==0 && after.view.fades==2 && !after.main.overPicture;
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
    static final byte FAILED=1, CAMERA_IS=2, BYTES=10;
    static Main front;
    static long left;
    static int failed, opened;
    static boolean abandoned(long n) { return n==left; }
    static byte[] said(byte b) { return new byte[]{b}; }
    static void done(long n, byte[] b) { if (b[0]==FAILED) failed++; else opened++; }
JAVA
sed -n '/^    static boolean hosts(/p; /^    private static void requestCamera(/,/^    }/p' "$src/Phone.java" >>Test.java
cat >>Test.java <<'JAVA'
    static void requests() {
        Main m=front=new Main();
        left=1;
        requestCamera(m,1,false);
        assert m.leave==null;
        requestCamera(m,2,false);
        left=2;
        m.answer();
        assert Eye.opened==0 && failed==0;
        requestCamera(m,3,false);
        m.shown=false;
        m.answer();
        assert Eye.opened==0 && failed==1;
        m.shown=true;
        requestCamera(m,4,false);
        front=new Main();
        m.answer();
        assert Eye.opened==0 && failed==2;
        m=front;
        requestCamera(m,5,false);
        requestCamera(m,6,false);
        m.answer();
        assert Eye.opened==1 && opened==1 && failed==3;
        m.finishing=true;
        requestCamera(m,7,false);
        m.finishing=false;
        m.destroyed=true;
        requestCamera(m,8,false);
        assert m.leave==null && failed==5;
        m.destroyed=false;
        m.unavailable=true;
        requestCamera(m,9,false);
        assert m.leave==null && m.cameraVisible() && failed==6;
        m.unavailable=false;
        requestCamera(m,10,false);
        m.answer();
        assert opened==2 && m.leave==null;
        m.granted=true;
        requestCamera(m,11,false);
        assert opened==3 && m.leave==null && !Eye.nowPhoto();
        requestCamera(m,12,true);
        assert opened==4 && Eye.nowPhoto();
    }
}
class Test {
    public static void main(String[] args) {
        Phone.requests();
        Eye.frames();
        Eye.shots();
        Eye.rotations();
        System.out.println("Camera permission, ownership, cancellation, single-shot JPEG and 64 preview orientations passed");
    }
}
JAVA
java -XX:ActiveProcessorCount=1 -m jdk.compiler/com.sun.tools.javac.Main Test.java
java -XX:ActiveProcessorCount=1 -ea Test
