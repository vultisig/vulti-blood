package com.vulti.blood;

import android.Manifest;
import android.content.Context;
import android.content.pm.PackageManager;
import android.graphics.Canvas;
import android.graphics.ImageFormat;
import android.graphics.Matrix;
import android.graphics.Outline;
import android.graphics.Path;
import android.graphics.Rect;
import android.graphics.SurfaceTexture;
import android.graphics.drawable.GradientDrawable;
import android.hardware.camera2.CameraCaptureSession;
import android.hardware.camera2.CameraCharacteristics;
import android.hardware.camera2.CameraDevice;
import android.hardware.display.DisplayManager;
import android.hardware.camera2.CameraManager;
import android.hardware.camera2.CaptureRequest;
import android.media.Image;
import android.media.ImageReader;
import android.os.Handler;
import android.os.HandlerThread;
import android.util.Size;
import android.view.Surface;
import android.view.TextureView;
import android.view.View;
import android.view.ViewOutlineProvider;
import android.view.WindowInsets;
import android.widget.FrameLayout;

import java.nio.ByteBuffer;
import java.util.Arrays;
import java.util.List;
import java.util.function.Consumer;

/**
 * The camera for the scanner and Take Photo: the back one, its picture in a view over Blood's where Blood has left room, and its frames' brightness for
 * Blood to read a code from. Take Photo has a JPEG target instead, used only for a single explicit shutter press. No disk output.
 */
final class Eye {
    /** What {@link #open} came to. */
    interface Came { void with(byte what); }

    private final Main main;
    private final long ticket;
    private final HandlerThread thread = new HandlerThread("vulti-camera");
    private final Handler on;
    private final TextureView view;
    private final Over box;
    /** Under Android's own white signs, which a bright picture would swallow. */
    private final View shade;
    /** Over the whole screen: the picture fades in with its first frame, and out again. */
    private boolean whole;
    private final Came came;
    private CameraDevice device;
    private ImageReader frames;
    private final boolean photo;
    private volatile CameraCaptureSession session;
    private boolean frontFacing, drawn, fired;
    private volatile Consumer<byte[]> pending;
    private Surface preview;
    private volatile boolean streaming;
    private Size size = new Size(1280, 720);
    private int sensorDegrees = 90;
    private final DisplayManager.DisplayListener rotation = new DisplayManager.DisplayListener() {
        @Override public void onDisplayAdded(int id) {}
        @Override public void onDisplayRemoved(int id) {}
        @Override public void onDisplayChanged(int id) {
            if (!over && view.getDisplay() != null && view.getDisplay().getDisplayId() == id) turn();
        }
    };
    private float radius;
    private volatile boolean over;
    private boolean told;

    private static volatile Eye now;
    /** The last frame, for {@link #frame}; there is one at the most, and a newer takes its place. */
    private static byte[] last;
    /** Views of Blood that are gone, whose readers wait no more. */
    private static final java.util.HashSet<Long> gone = new java.util.HashSet<>();

    /** What the picture lies in, as large as Blood's view. Blood's own controls are left free, so they are seen and pressed where they are. */
    private static final class Over extends FrameLayout {
        private Path free;
        Over(Context c) { super(c); }
        void leave(Path p) { free = p; invalidate(); }
        @Override protected void dispatchDraw(Canvas c) {
            if (free == null) { super.dispatchDraw(c); return; }
            int n = c.save();
            c.clipOutPath(free);
            super.dispatchDraw(c);
            c.restoreToCount(n);
        }
    }

    private Eye(Main m, long ticket, boolean photo, Came c) {
        this.ticket = ticket;
        this.photo = photo;
        main = m;
        came = c;
        thread.start();
        on = new Handler(thread.getLooper());
        view = new TextureView(m);
        box = new Over(m);
        box.addView(view, new FrameLayout.LayoutParams(1, 1));
        shade = new View(m);
        shade.setBackground(new GradientDrawable(GradientDrawable.Orientation.TOP_BOTTOM, new int[] {0x80000000, 0}));
        shade.setImportantForAccessibility(View.IMPORTANT_FOR_ACCESSIBILITY_NO);
        shade.setAlpha(0);
        var insets = m.over.getRootWindowInsets();
        int top = insets == null ? 0 : insets.getInsets(WindowInsets.Type.statusBars()).top;
        box.addView(shade, new FrameLayout.LayoutParams(FrameLayout.LayoutParams.MATCH_PARENT, top * 2));
        view.setVisibility(View.INVISIBLE);
        view.setImportantForAccessibility(View.IMPORTANT_FOR_ACCESSIBILITY_NO);
        view.setClipToOutline(true);
        view.setOutlineProvider(new ViewOutlineProvider() { @Override public void getOutline(View v, Outline o) { o.setRoundRect(0, 0, v.getWidth(), v.getHeight(), radius); } });
    }

    /** On the main thread, the person's leave given. */
    static void open(Main m, long ticket, boolean photo, Came c) {
        stop();
        if (m.checkSelfPermission(Manifest.permission.CAMERA) != PackageManager.PERMISSION_GRANTED) { c.with(Phone.NO); return; }
        Eye e = now = new Eye(m, ticket, photo, c);
        m.over.addView(e.box, new FrameLayout.LayoutParams(FrameLayout.LayoutParams.MATCH_PARENT, FrameLayout.LayoutParams.MATCH_PARENT));
        e.view.setSurfaceTextureListener(new TextureView.SurfaceTextureListener() {
            @Override public void onSurfaceTextureAvailable(SurfaceTexture t, int w, int h) { e.on.post(() -> e.begin(t)); }
            @Override public void onSurfaceTextureSizeChanged(SurfaceTexture t, int w, int h) { e.turn(); }
            @Override public boolean onSurfaceTextureDestroyed(SurfaceTexture t) { return true; }
            @Override public void onSurfaceTextureUpdated(SurfaceTexture t) { e.came(); }
        });
        // A half-turn need not change the size of the view.
        m.getSystemService(DisplayManager.class).registerDisplayListener(e.rotation, null);
        e.view.setVisibility(View.VISIBLE);
        e.view.setAlpha(0);
    }

    private void tell(byte what) { if (!told) { told = true; came.with(what); } }
    private void failed() { streaming = false; tell(Phone.FAILED); main.runOnUiThread(this::end); }

    private void begin(SurfaceTexture t) {
        if (over) return;
        try {
            CameraManager all = main.getSystemService(CameraManager.class);
            String id = null;
            for (String x : all.getCameraIdList()) {
                Integer way = all.getCameraCharacteristics(x).get(CameraCharacteristics.LENS_FACING);
                if (id == null || (way != null && way == CameraCharacteristics.LENS_FACING_BACK)) { id = x; if (way != null && way == CameraCharacteristics.LENS_FACING_BACK) break; }
            }
            if (id == null) { failed(); return; }
            CameraCharacteristics c = all.getCameraCharacteristics(id);
            frontFacing = Integer.valueOf(CameraCharacteristics.LENS_FACING_FRONT).equals(c.get(CameraCharacteristics.LENS_FACING));
            Integer sensor = c.get(CameraCharacteristics.SENSOR_ORIENTATION);
            if (sensor != null) sensorDegrees = sensor;
            // Wide enough for the large codes of an emergency key, small enough for many a second.
            long best = Long.MAX_VALUE;
            var map = c.get(CameraCharacteristics.SCALER_STREAM_CONFIGURATION_MAP);
            for (Size s : photo ? map.getOutputSizes(SurfaceTexture.class) : map.getOutputSizes(ImageFormat.YUV_420_888)) {
                long off = Math.abs(1920L * 1080 - (long) s.getWidth() * s.getHeight());
                if (off < best) { best = off; size = s; }
            }
            t.setDefaultBufferSize(size.getWidth(), size.getHeight());
            main.runOnUiThread(this::turn);
            if (photo) {
                Size jpeg = null;
                long bestStill = Long.MAX_VALUE;
                for (Size s : map.getOutputSizes(ImageFormat.JPEG)) {
                    long off = Math.abs(3264L * 2448 - (long) s.getWidth() * s.getHeight());
                    if (off < bestStill) { bestStill = off; jpeg = s; }
                }
                if (jpeg == null) { failed(); return; }
                frames = ImageReader.newInstance(jpeg.getWidth(), jpeg.getHeight(), ImageFormat.JPEG, 2);
                frames.setOnImageAvailableListener(this::picture, on);
            } else {
                frames = ImageReader.newInstance(size.getWidth(), size.getHeight(), ImageFormat.YUV_420_888, 2);
                frames.setOnImageAvailableListener(r -> { try (Image i = r.acquireLatestImage()) { if (i != null) put(i); } catch (IllegalStateException e) { /* it is closing */ } }, on);
            }
            preview = new Surface(t);
            Surface seen = preview, read = frames.getSurface();
            int[] focus = c.get(CameraCharacteristics.CONTROL_AF_AVAILABLE_MODES);
            boolean follows = focus != null && Arrays.stream(focus).anyMatch(x -> x == CaptureRequest.CONTROL_AF_MODE_CONTINUOUS_PICTURE);
            all.openCamera(id, new CameraDevice.StateCallback() {
                @Override public void onOpened(CameraDevice d) {
                    if (over) { d.close(); return; }
                    device = d;
                    try {
                        d.createCaptureSession(List.of(seen, read), new CameraCaptureSession.StateCallback() {
                            @Override public void onConfigured(CameraCaptureSession s) {
                                if (over) { s.close(); return; }
                                try {
                                    CaptureRequest.Builder b = d.createCaptureRequest(CameraDevice.TEMPLATE_PREVIEW);
                                    b.addTarget(seen);
                                    if (!photo) b.addTarget(read);
                                    if (follows) b.set(CaptureRequest.CONTROL_AF_MODE, CaptureRequest.CONTROL_AF_MODE_CONTINUOUS_PICTURE);
                                    s.setRepeatingRequest(b.build(), null, on);
                                    session = s;
                                    streaming = true;
                                    tell(Phone.CAMERA_IS);
                                } catch (Exception e) { failed(); }
                            }
                            @Override public void onConfigureFailed(CameraCaptureSession s) { failed(); }
                        }, on);
                    } catch (Exception e) { failed(); }
                }
                @Override public void onDisconnected(CameraDevice d) { d.close(); failed(); }
                @Override public void onError(CameraDevice d, int code) { d.close(); failed(); }
            }, on);
        } catch (Exception e) { failed(); }
    }

    /** TextureView accounts for the sensor's native rotation. Undo its
     * stretch, then compensate for the display rotation around the center. */
    private static Matrix previewTransform(float w, float h, Size size, int sensor, int rotation) {
        boolean sideways = sensor == 90 || sensor == 270;
        float pw = sideways ? size.getHeight() : size.getWidth();
        float ph = sideways ? size.getWidth() : size.getHeight();
        boolean quarter = rotation == Surface.ROTATION_90 || rotation == Surface.ROTATION_270;
        float k = quarter ? Math.max(h / pw, w / ph) : Math.max(w / pw, h / ph);
        Matrix m = new Matrix();
        m.setScale(pw * k / w, ph * k / h, w / 2, h / 2);
        m.postRotate(-90f * rotation, w / 2, h / 2);
        return m;
    }

    private void turn() {
        int w = view.getWidth(), h = view.getHeight();
        if (over || w < 2 || h < 2 || view.getDisplay() == null) return;
        view.setTransform(previewTransform(w, h, size, sensorDegrees, view.getDisplay().getRotation()));
        view.invalidateOutline();
    }

    // One shutter per session. Main owns pending, timeout, and final delivery.
    static void shutter(Main owner, long ticket, Consumer<byte[]> reply) {
        Eye e = now;
        if (!Phone.hosts(owner) || e == null || e.main != owner || !owner.cameraVisible() || !current(ticket) ||
                !e.photo || e.fired || !e.drawn || !e.view.isShown() || e.view.getAlpha() <= 0 || e.view.getDisplay() == null) {
            reply.accept(null);
            return;
        }
        e.fired = true;
        e.pending = reply;
        int rotation = e.view.getDisplay().getRotation();
        if (!e.view.postDelayed(() -> e.settle(null), 10000) || !e.on.post(() -> e.capture(rotation))) e.settle(null);
    }

    private void capture(int rotation) {
        if (pending == null || !Phone.hosts(main) || !current(ticket)) { main.runOnUiThread(() -> settle(null)); return; }
        try {
            CaptureRequest.Builder b = device.createCaptureRequest(CameraDevice.TEMPLATE_STILL_CAPTURE);
            b.addTarget(frames.getSurface());
            int angle = sensorDegrees + (frontFacing ? 90 : -90) * rotation;
            b.set(CaptureRequest.JPEG_ORIENTATION, (angle + 360) % 360);
            session.capture(b.build(), null, on);
        } catch (Exception error) { main.runOnUiThread(() -> settle(null)); }
    }

    private void picture(ImageReader reader) {
        byte[] bytes = null;
        try (Image i = reader.acquireLatestImage()) {
            if (i != null && pending != null && Phone.hosts(main) && current(ticket)) {
                ByteBuffer jpeg = i.getPlanes()[0].getBuffer();
                if (jpeg.hasRemaining() && jpeg.remaining() <= 32 * 1024 * 1024) {
                    // Build the unnamed BYTES reply directly, without a second JPEG copy on main.
                    bytes = new byte[5 + jpeg.remaining()];
                    bytes[0] = Phone.BYTES;
                    jpeg.get(bytes, 5, bytes.length - 5);
                }
            }
        } catch (RuntimeException | OutOfMemoryError error) {
            if (bytes != null) Arrays.fill(bytes, (byte) 0);
            bytes = null;
        }
        byte[] result = bytes;
        main.runOnUiThread(() -> settle(result));
    }

    private void settle(byte[] bytes) {
        Consumer<byte[]> reply = pending;
        pending = null;
        if (reply == null || !Phone.hosts(main) || !current(ticket) || !main.cameraVisible()) {
            if (bytes != null) Arrays.fill(bytes, (byte) 0);
            bytes = null;
        }
        if (reply != null) reply.accept(bytes);
    }

    private void put(Image i) {
        if (over || !streaming || now != this) return;
        Image.Plane p = i.getPlanes()[0];
        ByteBuffer b = p.getBuffer();
        ByteBuffer out = ByteBuffer.allocate(20 + b.remaining());
        out.putInt(i.getWidth()).putInt(i.getHeight()).putInt(p.getRowStride()).putLong(ticket).put(b);
        publish(out.array());
    }

    /** A callback copying a frame may race with stop or a replacement session. */
    private void publish(byte[] out) {
        synchronized (Eye.class) {
            if (over || !streaming || now != this) { Arrays.fill(out, (byte) 0); return; }
            if (last != null) Arrays.fill(last, (byte) 0);
            last = out;
            Eye.class.notifyAll();
        }
    }

    /** Width, height, row length, open ticket and the brightness of each pixel. Waits for the next frame, as long as it takes; null once {@link #finish} was called for `reader`. */
    static synchronized byte[] frame(long reader) throws InterruptedException {
        while (last == null && !gone.contains(reader)) Eye.class.wait();
        if (gone.remove(reader)) return null;
        byte[] f = last;
        last = null;
        return f;
    }
    static synchronized void finish(long reader) { gone.add(reader); Eye.class.notifyAll(); }

    // Decode now. JNI wipes the request before the main callback runs.
    static Runnable placement(ByteBuffer data, float density) {
        long ticket = data.getLong();
        int x = Math.round(data.getFloat() * density), y = Math.round(data.getFloat() * density);
        int w = Math.round(data.getFloat() * density), h = Math.round(data.getFloat() * density);
        float radius = data.getFloat() * density;
        Rect clip = new Rect(Math.round(data.getFloat() * density), Math.round(data.getFloat() * density),
                Math.round(data.getFloat() * density), Math.round(data.getFloat() * density));
        float alpha = data.getFloat();
        float[] free = data.hasRemaining() ? new float[data.remaining() / 4] : null;
        for (int i = 0; free != null && i < free.length; i++) free[i] = data.getFloat() * density;
        return () -> place(ticket, x, y, w, h, radius, clip, alpha, free);
    }

    /** Where its picture lies, in pixels of the window; no width: nowhere. `free`, of a picture over the whole screen: what it leaves, each as left, top, width, height
     * and the radius of the corners. On the main thread. */
    static void place(long ticket, int x, int y, int w, int h, float radius, Rect clip, float alpha, float[] free) {
        Eye e = now;
        if (e == null || e.ticket != ticket || e.over) return;
        if (w <= 0 || h <= 0 || clip.isEmpty()) { e.show(0); return; }
        e.radius = radius;
        e.view.invalidateOutline();
        e.whole = free != null;
        e.leave(free);
        FrameLayout.LayoutParams p = new FrameLayout.LayoutParams(w, h);
        p.leftMargin = x;
        p.topMargin = y;
        e.view.setLayoutParams(p);
        e.view.setClipBounds(clip);
        e.show(alpha);
    }

    private static final int FADE_MS = 140;
    private float wanted;

    /** At once in a frame of Blood's; over the whole screen it comes with the first frame and fades, so that nothing turns black. */
    private void show(float alpha) {
        wanted = alpha;
        if (whole && alpha > 0 && !drawn) return;
        if (whole && (alpha <= 0) != (view.getAlpha() <= 0)) view.animate().alpha(alpha).setDuration(FADE_MS);
        else { view.animate().cancel(); view.setAlpha(alpha); }
        shade.animate().alpha(whole ? alpha : 0).setDuration(FADE_MS);
        // White signs of Android's over the picture, in the light appearance too.
        main.overPicture(whole && alpha > 0);
    }
    private void came() {
        if (drawn) return;
        drawn = true;
        if (whole && !over) show(wanted);
    }

    private void leave(float[] free) {
        Path p = free == null ? null : new Path();
        for (int i = 0; p != null && i + 4 < free.length; i += 5)
            if (free[i + 2] > 0 && free[i + 3] > 0) p.addRoundRect(free[i], free[i + 1], free[i] + free[i + 2], free[i + 1] + free[i + 3], free[i + 4], free[i + 4], Path.Direction.CW);
        box.leave(p);
    }

    // A decode may finish after Camera2 reported a disconnection but
    // before the main thread removed this preview.
    static boolean current(long ticket) {
        Eye active = now;
        return active != null && active.ticket == ticket && active.streaming && !active.over;
    }
    static void stop(Main owner) {
        Eye active = now;
        if (active != null && active.main == owner) { active.whole = false; active.end(); }
    }
    // Closing a previous scanner must not end its replacement.
    static void stop(long ticket) {
        Eye active = now;
        if (active != null && active.ticket == ticket) active.end();
    }
    static void stop() { if (now != null) now.end(); }
    private void end() {
        if (over) return;
        over = true;
        settle(null);
        if (now == this) now = null;
        main.getSystemService(DisplayManager.class).unregisterDisplayListener(rotation);
        // Its last picture fades over the page that follows. Nothing of it stays when the app leaves.
        boolean fades = whole && view.getAlpha() > 0;
        main.overPicture(false);
        if (fades) { view.animate().alpha(0).setDuration(FADE_MS); shade.animate().alpha(0).setDuration(FADE_MS); main.over.postDelayed(() -> main.over.removeView(box), FADE_MS + 40); }
        else main.over.removeView(box);
        on.post(() -> {
            tell(Phone.FAILED);
            if (device != null) device.close();
            if (frames != null) frames.close();
            if (preview != null) preview.release();
            thread.quitSafely();
        });
        synchronized (Eye.class) { if (last != null) Arrays.fill(last, (byte) 0); last = null; }
    }
}
