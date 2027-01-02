package com.vulti.blood;

import android.app.Activity;
import android.content.ActivityNotFoundException;
import android.content.ContentResolver;
import android.content.ContentValues;
import android.content.Context;
import android.content.Intent;
import android.content.pm.PackageManager;
import android.database.Cursor;
import android.graphics.Bitmap;
import android.graphics.ColorSpace;
import android.graphics.ImageDecoder;
import android.graphics.pdf.PdfRenderer;
import android.hardware.biometrics.BiometricManager;
import android.hardware.biometrics.BiometricPrompt;
import android.net.Uri;
import android.os.Build;
import android.os.CancellationSignal;
import android.os.Handler;
import android.os.Looper;
import android.os.ParcelFileDescriptor;
import android.provider.DocumentsContract;
import android.provider.MediaStore;
import android.provider.OpenableColumns;
import android.provider.Settings;
import android.system.Os;
import android.system.OsConstants;
import android.text.format.DateUtils;
import android.text.format.Formatter;

import java.io.ByteArrayOutputStream;
import java.io.File;
import java.io.IOException;
import java.io.InputStream;
import java.io.OutputStream;
import java.net.HttpURLConnection;
import java.net.URL;
import java.nio.ByteBuffer;
import java.nio.charset.StandardCharsets;
import java.text.DateFormat;
import java.text.NumberFormat;
import java.util.ArrayList;
import java.util.Arrays;
import java.util.Date;
import java.util.HashMap;
import java.util.List;
import java.util.Locale;
import java.util.concurrent.CountDownLatch;
import java.util.concurrent.ExecutorService;
import java.util.concurrent.Executors;

import android.view.HapticFeedbackConstants;
import org.bloodlang.ui.BloodView;

/**
 * What Blood asks of the phone: {@link #ask} answers at once, or takes a job whose answer is fetched once {@link #RANG} was told to
 * the view. phone.c calls it, from any thread, and phone.blood has the same numbers. Bytes that came in are wiped by phone.c after the
 * call, so what is kept is a copy, wiped here. Nothing here writes a log.
 */
final class Phone {
    private Phone() {}

    // What `ask` is asked. phone.blood: `Op`.
    private static final int KEYS = 1, AGREE = 2, SIGN = 3, PERSON = 4, QUICK = 5, SITE = 7, MAIL = 8, WHEN = 9, SIZE = 10, NUMBER = 11, NAME = 12, REMIND = 13, VERSION = 14,
            WAKE = 16, RING = 17, SETTINGS = 18, START = 20, ANSWER = 21, LEAVE = 22, AWAKE = 23, ASSET = 24, FRAME = 25, PLACE = 26, PASSKEY = 27, FINISH = 28, ANNOUNCE = 30, LOOK = 31, NEXT = 32, END = 33, CHANGES = 34, GIVE = 40, LINKS = 41, FILE_OF = 42, BESIDE = 43, OVER = 44, HANDED = 45, LENT = 46, CARDS_ARE = 47, FELT = 48, CAMERA_CURRENT = 49, KEYBOARD = 50, NETWORK = 51, NETWORK_KEEP = 52, UPDATED = 53, BELL = 54, PERMITS = 55, HOLD = 56, LOOKS = 57, WATCH = 60, GUARD = 62, INHERIT = 63, LET_GO = 64, ORPHANED = 65, UNLOCKED = 66;
    // The jobs of START. phone.blood: `start`.
    private static final int OPEN = 1, SAVE = 2, FOLDER = 3, PHOTOS = 4, SHARE = 5, PIXELS = 6, PAGE = 7, PNG = 8, JPEG = 9, PHOTO = 10, WRITE = 11, WHERE = 12, FETCH = 13, RANGE = 14, NOTIFY = 15, CODE = 16, CAMERA = 17, CAMERA_STOP = 18, AUTOFILL = 19, PHOTO_CAMERA = 20, SHUTTER = 21, GALLERY = 22, ALLOW = 23, DELETE = 24, JOIN = 25, READ_OCR = 26;
    // What an answer begins with. phone.blood: `answered`.
    static final byte NO = 2, FAILED = 4, CAMERA_IS = 13, BYTES = 10;
    private static final byte YES = 1, CANCELLED = 3, TOO_LARGE = 5, SAVED = 6, FILE = 7, FOLDER_IS = 8, TEXT = 9, PHOTOS_ARE = 12, ARGB = 14, PAGE_ARGB = 15, CHECKED = 16, TAKEN = 17, COPIED = 18;
    /** Events for the view (`EV_EXTERNAL`). phone.blood has them too. */
    static final int RANG = 1, WOKE = 2, HIDDEN = 3, SHOWN = 4, HANDS = 5, DONE = 6, CARDS = 7, NIGHT = 8, DAY = 9, FIND = 10, COVERED = 11, NEWS = 12, UNFOCUSED = 13, WRIST = 40, LOCKED = 41, DARK = 42;

    private static final Handler main = new Handler(Looper.getMainLooper());
    private static final ExecutorService beside = Executors.newCachedThreadPool();
    private static volatile Context app;
    private static volatile Main front;
    private static volatile BloodView view;

    /** Before the view is made: Blood asks for its words as it begins. */
    static void begin(Main a) { app = a.getApplicationContext(); front = a; Guard.begin(app); }
    // Android 14 can limit accessibility data to declared tools. Protect
    // the surface and editor too. This does not enable virtual vault rows.
    static void protectReader(BloodView v) {
        if (Build.VERSION.SDK_INT < 34) return;
        v.setAccessibilityDataSensitive(BloodView.ACCESSIBILITY_DATA_SENSITIVE_YES);
        for (int i = 0; i < v.getChildCount(); i++)
            v.getChildAt(i).setAccessibilityDataSensitive(BloodView.ACCESSIBILITY_DATA_SENSITIVE_YES);
    }

    static void appearance(BloodView v, boolean dark) {
        if (v == null) return;
        v.setDarkStatusBarIcons(!dark);
        v.postEvent(dark ? NIGHT : DAY, null);
    }

    static boolean hosts(Main owner) { return owner != null && owner == front; }
    private static boolean visible(Main owner, long turn) {
        return hosts(owner) && owner.shown && owner.displayTurn == turn && !owner.isFinishing() && !owner.isDestroyed();
    }
    static void shows(BloodView v) { view = v; }
    static void end(Main a) { if (front == a) { front = null; view = null; } cancelPickers(0, a); }
    /** The app is asked to look for news (Looks). Why it cannot, or null. */
    static String look() { Main m = front; return m == null || view == null ? "not in memory" : m.shown ? "in front" : tell(NEWS) ? null : "no view"; }
    static boolean tell(int what) { BloodView v = view; return v != null && v.postEvent(what, null); }

    private static String text(byte[] b) { return new String(b, StandardCharsets.UTF_8); }
    private static byte[] bytes(String s) { return s == null ? null : s.getBytes(StandardCharsets.UTF_8); }
    private static byte[] yes(boolean b) { return b ? new byte[0] : null; }
    private static void wipe(byte[] b) { if (b != null) Arrays.fill(b, (byte) 0); }
    private static ByteBuffer read(byte[] b) { return ByteBuffer.wrap(b); }

    // Use the framework preference checks, with no override flags.
    private static boolean feel(byte[] code) {
        Main owner = front;
        BloodView target = view;
        if (owner == null || target == null || code.length != 1) return false;
        long turn = owner.displayTurn;
        if (!owner.shown) return false;
        final int effect;
        switch (code[0]) {
            case 0: effect = HapticFeedbackConstants.LONG_PRESS; break;
            case 1: effect = HapticFeedbackConstants.VIRTUAL_KEY; break;
            case 2: effect = HapticFeedbackConstants.CONFIRM; break;
            case 3: effect = HapticFeedbackConstants.CONTEXT_CLICK; break;
            case 4: effect = HapticFeedbackConstants.REJECT; break;
            default: return false;
        }
        return main.post(() -> {
            if (!visible(owner, turn) || target != view || target.getContext() != owner ||
                    !target.isAttachedToWindow() ||
                    !target.hasWindowFocus() || !target.isShown() || !target.isHapticFeedbackEnabled()) return;
            target.performHapticFeedback(effect);
        });
    }

    /** Null: no, or it could not. Called by phone.c. */
    static byte[] ask(int what, byte[] a, byte[] b) {
        try {
            switch (what) {
                case KEYS: return DeviceKeys.begin(app, a[0] != 0, b);
                case ORPHANED: return new byte[] {(byte) (DeviceKeys.orphaned(app) ? 1 : 0)};
                case AGREE: return DeviceKeys.agree(a, b != null && b.length != 0);
                case SIGN: return DeviceKeys.sign(a);
                case QUICK: return DeviceKeys.quietly(app);
                case NETWORK: return DeviceKeys.network(app, a.length != 0);
                case NETWORK_KEEP: DeviceKeys.network(app, b.length != 0, a); return yes(true);
                case PERSON: { int how = asks(text(a)); return how == 0 ? null : how == BODY ? new byte[] {1} : new byte[0]; }
                case SITE: return yes(go(new Intent(Intent.ACTION_VIEW, Uri.parse(text(a))).addCategory(Intent.CATEGORY_BROWSABLE)));
                case MAIL: return yes(go(new Intent(Intent.ACTION_SENDTO, Uri.parse(text(a)))));
                case WHEN: { ByteBuffer r = read(a); return bytes(when(r.get(), r.getLong(), r.getLong())); }
                case SIZE: return bytes(Formatter.formatShortFileSize(app, read(a).getLong()));
                case NUMBER: return bytes(NumberFormat.getIntegerInstance(b.length == 0 ? Locale.getDefault() : Locale.forLanguageTag(text(b))).format(read(a).getLong()));
                case NAME: {
                    String said = Settings.Global.getString(app.getContentResolver(), Settings.Global.DEVICE_NAME);
                    return bytes(said == null || said.isBlank() ? Build.MODEL : said);
                }
                case REMIND: Reminder.set(app, read(a).getLong(), text(b)); return yes(true);
                // The phone has no PIN, pattern or password: an answer. Else none.
                case UNLOCKED: return yes(!app.getSystemService(android.app.KeyguardManager.class).isDeviceSecure());
                case LET_GO: synchronized (lists) { lists.clear(); } return yes(true);
                case UPDATED: return yes(ran && updated());
                case VERSION: return bytes(app.getPackageManager().getPackageInfo(app.getPackageName(), 0).versionName);
                // The first run's rows: the check of the person, and filling in, which Android asks about itself; with passkeys from Android 14 on.
                case PERMITS: return bytes(Build.VERSION.SDK_INT >= 34 ? "person fill asks" : "person fill asks passwords");
                case WAKE: {
                    // Whoever asks is woken: the app's own view, or the sheet over another app.
                    SheetTarget target = target(b);
                    BloodView v = b.length == 0 ? view : target == null ? null : target.view;
                    // JNI wipes the request on return. Only the main view sends a deadline.
                    byte[] stamp = a.length == 16 ? Arrays.copyOfRange(a, 8, 16) : null;
                    return yes(v != null && main.postDelayed(() -> { if (target == null || drawn == target) v.postEvent(WOKE, stamp); }, read(a).getLong()));
                }
                case KEYBOARD: {
                    Main owner = front;
                    BloodView v = view;
                    if (owner == null || v == null) return null;
                    long turn = owner.displayTurn;
                    return yes(owner.shown && main.post(() -> {
                        if (!visible(owner, turn) || v != view || v.getContext() != owner ||
                                !v.hasWindowFocus() || !v.isFocused() || !v.onCheckIsTextEditor()) return;
                        android.view.WindowInsets e = v.getRootWindowInsets();
                        if (e != null && !e.isVisible(android.view.WindowInsets.Type.ime()))
                            v.getContext().getSystemService(android.view.inputmethod.InputMethodManager.class).showSoftInput(v, 0);
                    }));
                }
                case RING: tell(RANG); return yes(true);
                case SETTINGS:
                    // Without the permission for it Android has no question to ask: then its page.
                    if (a.length == 1 && a[0] == 1 && go(new Intent(android.bluetooth.BluetoothAdapter.ACTION_REQUEST_ENABLE))) return yes(true);
                    if (a.length == 1) return yes(go(new Intent(Settings.ACTION_BLUETOOTH_SETTINGS)));
                    return yes(go(new Intent(Settings.ACTION_APPLICATION_DETAILS_SETTINGS, Uri.fromParts("package", app.getPackageName(), null))));
                case AWAKE: {
                    Main m = front;
                    if (m == null || a.length != 1 || (a[0] != 0 && a[0] != 1)) return null;
                    long turn = m.displayTurn;
                    if (!m.shown) return null;
                    boolean on = a[0] == 1;
                    return yes(main.post(() -> {
                        if (visible(m, turn)) m.awake(on);
                    }));
                }
                case HOLD: return yes(a.length == 1 && Leaving.hold(app, a[0] == 1));
                // Nothing: the app was left, and may look from now on. Four bytes: what a look came to.
                case LOOKS: if (a.length == 4) return yes(Looks.done(read(a).getInt())); Looks.line(app, "left"); return yes(Looks.next(app));
                case INHERIT: return Place.released(app) ? frame(released()) : null;
                case GUARD: return yes(Guard.at(app, read(a).getLong()));
                case FELT: return yes(feel(a));
                case WATCH: return Wrist.ask(app, front, a, b);
                case ASSET:
                    if (text(a).startsWith("ocr/")) return models().asset(text(a));
                    try (InputStream in = app.getAssets().open(text(a))) { return whole(in, 16 << 20, Long.MAX_VALUE); }
                case CAMERA_CURRENT: return yes(Eye.current(read(a).getLong()));
                case FRAME: return Eye.frame(read(a).getLong());
                case FINISH: Eye.finish(read(a).getLong()); return yes(true);
                case PLACE: return yes(main.post(Eye.placement(read(a), view == null ? app.getResources().getDisplayMetrics().density : view.pointScale())));
                // To whoever makes passkeys here, as the camera app does; with nobody for it, the camera app itself (QrScanner.kt).
                case PASSKEY: return yes(go(new Intent(Intent.ACTION_VIEW, Uri.parse(text(a)))) || go(new Intent(android.provider.MediaStore.INTENT_ACTION_STILL_IMAGE_CAMERA)));
                case ANNOUNCE: {
                    ByteBuffer r = read(a);
                    int port = r.getShort() & 0xffff;
                    byte[] name = new byte[r.getShort()], kind = new byte[r.remaining() - name.length];
                    r.get(name).get(kind);
                    return ByteBuffer.allocate(8).putLong(Nearby.announce(app, text(name), text(kind), port, b)).array();
                }
                case LOOK: return ByteBuffer.allocate(8).putLong(Nearby.look(app, text(a))).array();
                case NEXT: return Nearby.next(read(a).getLong());
                case BELL: return Nearby.bell(read(a).getLong());
                case END: Nearby.end(read(a).getLong()); return yes(true);
                case CHANGES: return Nearby.changes(app, a);
                case GIVE: given.set(a.clone()); return yes(true);
                case LINKS: return appLinks(a);
                case FILE_OF: return siteFile(text(a));
                case BESIDE: {
                    long n = read(a).getLong();
                    SheetTarget target = target(b);
                    if (target == null) return null;
                    beside.execute(() -> {
                        if (drawn != target) { blood(FORGET, n, null); return; }
                        long got = blood(RUN, n, null);
                        if (drawn != target || !target.view.postEvent(DONE, ByteBuffer.allocate(8).putLong(got).array())) blood(FORGET, got, null);
                    });
                    return yes(true);
                }
                case OVER: {
                    SheetTarget target = target(a);
                    if (target == null) return null;
                    String[] p = parts(b);
                    return yes(main.post(() -> { if (drawn == target && current(target.owner)) target.owner.over(p); }));
                }
                case HANDED: return handed.getAndSet(null);
                case CARDS_ARE: return yes(cardAnswer(a, b));
                case LENT: return sharedFile(read(a).getLong(), b.length == 0);
                case START: return start(a[0], Arrays.copyOfRange(a, 1, a.length), b.clone());
                case ANSWER: return answer(read(a).getLong());
                case LEAVE: leave(read(a).getLong()); return yes(true);
                default: return null;
            }
        } catch (Exception e) { return null; }
    }

    // ------------------------------------------------------------- the person

    private static final int STRONG = BiometricManager.Authenticators.BIOMETRIC_STRONG | BiometricManager.Authenticators.DEVICE_CREDENTIAL;
    private static final int BODY = 2;
    private static boolean locks() { return app.getSystemService(BiometricManager.class).canAuthenticate(STRONG) == BiometricManager.BIOMETRIC_SUCCESS; }
    /** Vulti fills, and from Android 14 on it is asked for passkeys as well. */
    private static boolean fills() {
        android.view.autofill.AutofillManager m = app.getSystemService(android.view.autofill.AutofillManager.class);
        if (m == null || !m.hasEnabledAutofillServices()) return false;
        if (Build.VERSION.SDK_INT < 34) return true;
        android.credentials.CredentialManager c = app.getSystemService(android.credentials.CredentialManager.class);
        // Android 14 can throw here, over an entry of its own list that is empty. Then nothing is claimed: it is asked again at the next look.
        try { return c != null && c.isEnabledCredentialProviderService(passkeys()); } catch (RuntimeException e) { return false; }
    }
    /** The passkey service by the name this package declares: a build that takes the released app's place has the released name (apk.sh). */
    private static android.content.ComponentName passkeys() {
        for (android.content.pm.ResolveInfo r : app.getPackageManager().queryIntentServices(new Intent("android.service.credentials.CredentialProviderService").setPackage(app.getPackageName()), 0))
            return new android.content.ComponentName(r.serviceInfo.packageName, r.serviceInfo.name);
        return new android.content.ComponentName(app, Passkeys.class);
    }
    /** From Android 14 on the page where one choice is for passwords and passkeys: Android's question for AutoFill alone leaves passkeys off. */
    private static Intent fillPage() {
        return new Intent(Build.VERSION.SDK_INT >= 34 ? Settings.ACTION_CREDENTIAL_PROVIDER : Settings.ACTION_REQUEST_SET_AUTOFILL_SERVICE, Uri.parse("package:" + app.getPackageName()));
    }
    /**
     * A strong biometric or the phone's own lock, as the app's Biometrics.kt asks: a face passes without a tap, and no CryptoObject, for the
     * quick key opens for some seconds after it. Waits; never on the main thread. A finger that did not match may try again.
     */
    private static boolean person(String title) throws InterruptedException { return asks(title) != 0; }
    /** The same, and how: 0 no, {@link #BODY} a yes that Android says was the face or the finger, 1 any other yes: the PIN, the pattern, the password, or one it says nothing of. */
    private static int asks(String title) throws InterruptedException {
        if (Looper.getMainLooper().isCurrentThread()) return 0;
        FillActivity o = over;
        Activity m = o != null ? o : front;
        if (m == null || !locks()) return 0;
        int[] ok = {0};
        CountDownLatch said = new CountDownLatch(1);
        main.post(() -> {
            // An Activity that is stopped would have it cancelled without a word.
            if (m.isFinishing() || (m instanceof Main && !((Main) m).shown)) { said.countDown(); return; }
            try {
                new BiometricPrompt.Builder(m).setTitle(title).setAllowedAuthenticators(STRONG).setConfirmationRequired(false).build()
                    .authenticate(new CancellationSignal(), m.getMainExecutor(), new BiometricPrompt.AuthenticationCallback() {
                        @Override public void onAuthenticationSucceeded(BiometricPrompt.AuthenticationResult r) { ok[0] = r != null && r.getAuthenticationType() == BiometricPrompt.AUTHENTICATION_RESULT_TYPE_BIOMETRIC ? BODY : 1; said.countDown(); }
                        @Override public void onAuthenticationError(int code, CharSequence why) { said.countDown(); }
                    });
            } catch (RuntimeException e) { said.countDown(); }
        });
        said.await();
        return ok[0];
    }

    // ------------------------------------------------------------- over another app

    // What `blood` is asked. sheet_host.blood has the same numbers.
    private static final int SAY = 1, SERVES = 2, ASK = 3, RUN = 4, FORGET = 5, LISTS = 6;
    /** To Blood, never on the main thread; what there is to say of it is in `given`, on the same thread. phone.c. */
    private static native long blood(int what, long n, byte[] a);
    private static native void quiet();

    static boolean debuggable(Context c) { return (c.getApplicationInfo().flags & android.content.pm.ApplicationInfo.FLAG_DEBUGGABLE) != 0; }
    /** Whether the screens may be pictured and recorded: the package says `allowed` (release/capture). One that says nothing may not. */
    static boolean pictured(Context c) {
        try {
            android.os.Bundle said = c.getPackageManager().getApplicationInfo(c.getPackageName(), PackageManager.GET_META_DATA).metaData;
            return said != null && "allowed".equals(said.getString("com.vulti.blood.capture"));
        } catch (PackageManager.NameNotFoundException e) { return false; }
    }
    /** The library; and in an app that is given out nothing is left behind by a crash. */
    static void load() {
        if (!looked) { looked = true; ran = holds(app.getNoBackupFilesDir()) || holds(app.getFilesDir()) || holds(new File(app.getDataDir(), "shared_prefs")) || DeviceKeys.any(); }
        System.loadLibrary("app");
        if (debuggable(app)) return;
        quiet();
        Thread.setDefaultUncaughtExceptionHandler((t, e) -> Runtime.getRuntime().halt(1));
    }
    /** Before anything of ours is written: the app, this one or the one before it, has run here. A store may update an app that nobody opened yet. */
    private static boolean looked, ran;
    private static boolean holds(File folder) {
        File[] all = folder.listFiles();
        // An empty file is no trace of a run.
        return all != null && Arrays.stream(all).anyMatch(f -> f.isDirectory() || f.length() != 0);
    }
    private static boolean updated() throws Exception {
        android.content.pm.PackageInfo p = app.getPackageManager().getPackageInfo(app.getPackageName(), 0);
        return p.firstInstallTime != p.lastUpdateTime;
    }
    private static final ThreadLocal<byte[]> given = new ThreadLocal<>();
    static byte[] given() { byte[] b = given.get(); given.remove(); return b == null ? new byte[0] : b; }

    private static volatile FillActivity over;
    // Separate from the native box handle, which is consumed on open.
    private static final class SheetTarget {
        final FillActivity owner;
        final BloodView view;
        final long ticket;
        SheetTarget(FillActivity owner, BloodView view, long ticket) {
            this.owner = owner;
            this.view = view;
            this.ticket = ticket;
        }
    }
    private static volatile SheetTarget drawn;
    private static SheetTarget target(byte[] token) {
        SheetTarget t = drawn;
        return t != null && token.length == 8 && read(token).getLong() == t.ticket ? t : null;
    }
    /** `app.fill`'s links of apps, for as long as the process lives. */
    private static byte[] links;
    // JNI wipes both the input and the returned array after each call.
    private static synchronized byte[] appLinks(byte[] a) {
        if (a.length == 0) return links == null ? null : links.clone();
        byte[] next = a.clone();
        wipe(links);
        links = next;
        return yes(true);
    }
    /** What came for the app: a login, a link or files, the last one, until the app takes it. SECRET. */
    private static final java.util.concurrent.atomic.AtomicReference<byte[]> handed = new java.util.concurrent.atomic.AtomicReference<>();
    private static final HashMap<String, String[]> said = new HashMap<>();

    static void beside(Runnable r) { beside.execute(r); }
    static void over(FillActivity a) { drawn = null; over = a; }
    static boolean current(FillActivity a) { return over == a && !a.isFinishing() && !a.isDestroyed(); }
    static synchronized long draws(FillActivity a, BloodView v) {
        if (!current(a)) return 0;
        drawn = new SheetTarget(a, v, ++last);
        return last;
    }
    static void under(FillActivity a) { if (over == a) { over = null; drawn = null; } }
    static void forget(long n) { blood(FORGET, n, null); }

    private static synchronized void ready(Context c) { if (app == null) app = c.getApplicationContext(); load(); }
    private static String folder(Context c) { return Place.files(c).getPath(); }
    private static String tongues(Context c) { return c.getResources().getConfiguration().getLocales().toLanguageTags(); }

    private static byte[] frame(String... all) {
        byte[][] each = new byte[all.length][];
        int n = 0;
        for (int i = 0; i < all.length; i++) { each[i] = bytes(all[i]); n += 4 + each[i].length; }
        ByteBuffer out = ByteBuffer.allocate(n);
        for (byte[] b : each) { out.putInt(b.length).put(b); wipe(b); }
        return out.array();
    }
    /** What the released app kept in its preferences and this app goes on with (inherit.blood): a name and what it holds, one after the other. Read alone. */
    private static String[] released() {
        ArrayList<String> out = new ArrayList<>();
        for (String file : new String[] {"throttle", "settings", "generator", "saveTo", "help"})
            for (var e : app.getSharedPreferences(file, Context.MODE_PRIVATE).getAll().entrySet()) {
                String name = file + "/" + e.getKey();
                boolean ours = switch (file) { case "throttle" -> name.equals("throttle/get"); case "settings" -> name.equals("settings/breach_check") || name.equals("settings/remind_unsynced"); default -> true; };
                if (ours && e.getValue() != null) { out.add(name); out.add(String.valueOf(e.getValue())); }
            }
        return out.toArray(new String[0]);
    }
    /** `b` is wiped. */
    static String[] parts(byte[] b) {
        ArrayList<String> out = new ArrayList<>();
        ByteBuffer r = read(b);
        while (r.remaining() >= 4) { int n = r.getInt(); out.add(new String(b, r.position(), n, StandardCharsets.UTF_8)); r.position(r.position() + n); }
        wipe(b);
        return out.toArray(new String[0]);
    }

    /** The app's words in the person's language. */
    static String[] words(Context c, String... of) {
        String key = tongues(c) + "\n" + String.join("\n", of);
        synchronized (said) { String[] had = said.get(key); if (had != null) return had; }
        ready(c);
        String[] a = new String[of.length + 1];
        a[0] = tongues(c);
        System.arraycopy(of, 0, a, 1, of.length);
        String[] got = blood(SAY, 0, frame(a)) == 0 ? of : parts(given());
        synchronized (said) { said.put(key, got); }
        return got;
    }
    /** Whether there is a vault ("1" or ""), the site an app is linked to, the site its name says, and the page it shows: "-", where that is not one site's. */
    static String[] serves(Context c, Form f) {
        ready(c);
        String[] p = blood(SERVES, 0, frame(folder(c), f.app, f.signers, f.past, f.page, "")) == 0 ? null : parts(given());
        return p == null || p.length != 4 ? null : p;
    }
    /** The passkeys for a page, before any check: of each its id, its name and its site. */
    static String[] offered(Context c, String origin, String json) { ready(c); return blood(LISTS, 0, frame(folder(c), origin, json)) == 0 ? new String[0] : parts(given()); }
    /** 0: it is over, and `given` has its end. */
    static long sheet(FillActivity a, String[] lines) {
        ready(a);
        String[] all = new String[lines.length + 3];
        all[0] = folder(a);
        all[1] = tongues(a);
        all[2] = FillActivity.dark(a) ? "dark" : "light";
        System.arraycopy(lines, 0, all, 3, lines.length);
        return blood(ASK, 0, frame(all));
    }
    /** The app itself, with a login for its form. What it is stays here: another app may start Main too. */
    static Intent saving(Context c, String site, String user, String password, String page) { hand("login", site, user, password, page); return toMain(c); }
    static Intent toMain(Context c) { return new Intent(c, Main.class).putExtra("handed", true).addFlags(Intent.FLAG_ACTIVITY_NEW_TASK); }
    static void hand(String... parts) { offer(frame(parts)); }
    private static void offer(byte[] mine) {
        wipe(handed.getAndSet(mine));
        main.postDelayed(() -> { if (handed.compareAndSet(mine, null)) wipe(mine); }, 300_000);
    }

    /** What the open vault has for a card's form: `all` of it, SECRET, or only whether it has any. Nothing where none is open, or the app is busy for 3 seconds. */
    private static final class CardRead {
        final CountDownLatch ready = new CountDownLatch(1);
        final byte[] request;
        byte[] result;
        CardRead(boolean all, long id) { request = ByteBuffer.allocate(9).put((byte) (all ? 1 : 0)).putLong(id).array(); }
    }
    private static long sequence;
    private static CardRead pending;

    /** A timed-out response must never go to a later form or presence check. */
    private static boolean cardAnswer(byte[] request, byte[] reply) {
        synchronized (CardRead.class) {
            if (pending == null || pending.result != null || !Arrays.equals(request, pending.request)) return false;
            pending.result = reply.clone();
            pending.ready.countDown();
            return true;
        }
    }
    static String[] cards(boolean all) {
        BloodView v = view;
        CardRead read;
        synchronized (CardRead.class) {
            if (v == null || pending != null) return new String[0];
            pending = read = new CardRead(all, ++sequence);
        }
        try {
            if (!v.postEvent(CARDS, read.request) || !read.ready.await(3, java.util.concurrent.TimeUnit.SECONDS) || v != view) return new String[0];
            return parts(read.result);
        } catch (InterruptedException e) {
            Thread.currentThread().interrupt();
            return new String[0];
        } finally {
            synchronized (CardRead.class) { pending = null; wipe(read.result); }
        }
    }
    static boolean checked(String title) { try { return person(title); } catch (InterruptedException e) { return false; } }

    /** Files of other apps, by number, for as long as the app may read them. In memory alone. SECRET. */
    private static final java.util.HashMap<Long, byte[]> lent = new java.util.HashMap<>();
    private static final byte[] tooLong = new byte[0];

    // A timed expiry must not wipe an array while a read is copying it.
    // No provider I/O or wiping holds the table lock.
    private static byte[] sharedFile(long n, boolean size) {
        synchronized (lent) {
            byte[] f = lent.get(n);
            if (f == null) return null;
            if (size) return java.nio.ByteBuffer.allocate(8).putLong(f == tooLong ? Long.MAX_VALUE : f.length).array();
            return f == tooLong ? null : f.clone();
        }
    }

    private static void releaseFile(long n) {
        byte[] f;
        synchronized (lent) { f = lent.remove(n); }
        wipe(f);
    }

    /** At most this many at once (`SHARE_LIMIT`), and of one as much as any vault takes. */
    static final int FILES = 20;
    private static final long FILE_MOST = 256L << 20;
    static final class SharedFiles {
        private final ArrayList<Long> mine = new ArrayList<>(FILES);
        private byte[] message;
        void discard() {
            wipe(message);
            for (long n : mine) releaseFile(n);
        }
        void publish() {
            offer(message);
            message = null;
            main.postDelayed(() -> beside(this::discard), 600_000);
        }
    }

    /** Only the original share activity can send these to the app once the provider returns. */
    static SharedFiles files(Context c, List<Uri> all) {
        ready(c);
        // Serialize large shares without blocking UI replies or cancellation on Phone.class.
        synchronized (SharedFiles.class) { return readFiles(all); }
    }

    private static SharedFiles readFiles(List<Uri> all) {
        SharedFiles batch = new SharedFiles();
        ArrayList<String> out = new ArrayList<>(FILES + 1);
        out.add("files");
        for (Uri u : all.subList(0, Math.min(FILES, all.size()))) {
            byte[] b = null;
            Long n;
            synchronized (Phone.class) { n = ++last; }
            try {
                String name = called(u).replace('/', '_');
                String path = "/lent/" + n + "/" + (name.isBlank() ? "file" : name);
                b = whole(u, FILE_MOST);
                synchronized (lent) { lent.put(n, b == null ? tooLong : b); }
                b = null; // owned by the table
                batch.mine.add(n);
                out.add(path);
            } catch (Exception | OutOfMemoryError e) {
                wipe(b);
                releaseFile(n);
            }
        }
        if (batch.mine.isEmpty()) return null;
        try {
            batch.message = frame(out.toArray(new String[0]));
            return batch;
        } catch (OutOfMemoryError e) { batch.discard(); return null; }
    }

    /** AppLinks.kt: empty, it has none; null: no answer. Nothing says which app or login it is about. */
    private static byte[] siteFile(String host) throws IOException {
        HttpURLConnection c = (HttpURLConnection) new URL("https://" + host + "/.well-known/assetlinks.json").openConnection();
        try {
            c.setConnectTimeout(4_000);
            c.setReadTimeout(4_000);
            c.setUseCaches(false);
            c.setInstanceFollowRedirects(false);
            c.setRequestProperty("User-Agent", "Vulti");
            int code = c.getResponseCode();
            if (code >= 300 && code < 500) return new byte[0];
            if (code != 200) return null;
            return whole(c.getInputStream(), 1 << 20, System.nanoTime() + 12_000_000_000L);
        } finally { c.disconnect(); }
    }

    private static boolean go(Intent i) {
        Main m = front;
        if (m == null) return false;
        try { m.startActivity(i); return true; } catch (ActivityNotFoundException | SecurityException e) { return false; }
    }

    /** As the app's screens say them. 0: how long ago; 1: the day; 2: day and time; 3: the time; 4: today or yesterday. */
    private static String when(byte how, long at, long now) {
        Date d = new Date(at * 1000);
        switch (how) {
            case 0: return DateUtils.getRelativeTimeSpanString(at * 1000, now * 1000, DateUtils.MINUTE_IN_MILLIS).toString();
            case 1: return DateFormat.getDateInstance(DateFormat.MEDIUM).format(d);
            case 2: return DateUtils.formatDateTime(app, at * 1000, DateUtils.FORMAT_SHOW_DATE | DateUtils.FORMAT_SHOW_TIME | DateUtils.FORMAT_ABBREV_MONTH);
            case 3: return android.text.format.DateFormat.getTimeFormat(app).format(d);
            case 5: return Long.toString(java.time.Instant.ofEpochSecond(at).atZone(java.time.ZoneId.systemDefault()).toLocalDate().toEpochDay());
            default:
                java.time.ZoneId here = java.time.ZoneId.systemDefault();
                java.time.LocalDate day = java.time.Instant.ofEpochSecond(at).atZone(here).toLocalDate(), today = java.time.Instant.ofEpochSecond(now).atZone(here).toLocalDate();
                return day.equals(today) ? "today" : day.equals(today.minusDays(1)) ? "yesterday" : null;
        }
    }

    // ------------------------------------------------------------- jobs

    private static final HashMap<Long, byte[]> came = new HashMap<>();
    private static final ArrayList<Long> left = new ArrayList<>();
    private static long last;

    private static synchronized byte[] answer(long n) { return came.remove(n); }
    private static synchronized void leave(long n) {
        byte[] had = came.remove(n);
        if (had != null) {
            if (had.length == 1 && had[0] == CAMERA_IS) main.post(() -> Eye.stop(n));
            wipe(had);
            return;
        }
        left.add(n);
        main.post(() -> { Eye.stop(n); cancelPickers(n, null); });
    }
    private static synchronized boolean abandoned(long n) { return left.remove(n); }
    private static void done(long n, byte[] a) {
        synchronized (Phone.class) { if (left.remove(n)) { wipe(a); return; } came.put(n, a); }
        tell(RANG);
    }
    private static byte[] said(byte what) { return new byte[] {what}; }
    /** `what`, the length of `name`, `name`, and the rest: `b`, which is wiped here. */
    private static byte[] said(byte what, String name, byte[] b) {
        try {
            byte[] n = bytes(name);
            return ByteBuffer.allocate(5 + n.length + b.length).put(what).putInt(n.length).put(n).put(b).array();
        } finally { wipe(b); }
    }

    private interface Work { byte[] done() throws Exception; }

    private static byte[] start(byte what, byte[] a, byte[] b) {
        long n;
        synchronized (Phone.class) { n = ++last; }
        switch (what) {
            case OPEN: pick(n, new Intent(Intent.ACTION_OPEN_DOCUMENT).addCategory(Intent.CATEGORY_OPENABLE).setType(b.length == 0 ? "*/*" : text(b)), read(a).getLong(), a.length > 8); break;
            case SAVE: {
                String name = text(a), kind = java.net.URLConnection.guessContentTypeFromName(name);
                send(n, new Intent(Intent.ACTION_CREATE_DOCUMENT).addCategory(Intent.CATEGORY_OPENABLE).setType(kind == null ? "application/octet-stream" : kind).putExtra(Intent.EXTRA_TITLE, name), b, i -> {
                    if (i == null || i.getData() == null) return said(CANCELLED);
                    boolean only = ONLY.matcher(name).matches();
                    // Android's page lets a file that is there be chosen: another key or backup may lie in it.
                    if (only && taken(i.getData(), b)) return said(TAKEN);
                    fill(i.getData(), b);
                    if (only && name.startsWith("Picture")) return keyKept(i.getData(), b);
                    if (only && same(i.getData(), b)) return said(COPIED, called(i.getData()), new byte[0]);
                    return said(SAVED, name.endsWith(".csv") ? listed(i.getData()) : called(i.getData()), new byte[0]);
                });
                break;
            }
            case FOLDER: send(n, new Intent(Intent.ACTION_OPEN_DOCUMENT_TREE), i -> {
                if (i == null || i.getData() == null) return said(CANCELLED);
                Uri u = i.getData();
                // Past this run of the app too: a backup goes there after every change.
                app.getContentResolver().takePersistableUriPermission(u, Intent.FLAG_GRANT_READ_URI_PERMISSION | Intent.FLAG_GRANT_WRITE_URI_PERMISSION);
                return said(FOLDER_IS, folder(u), bytes(u.toString()));
            }); break;
            case DELETE: {
                String which = text(a);
                try { beside.execute(() -> { byte[] r = said(FAILED); try { if (deleted(which)) r = said(YES); } catch (Exception e) { /* it is there still */ } done(n, r); }); }
                catch (RuntimeException e) { done(n, said(FAILED)); }
                break;
            }
            case JOIN: join(n, text(a), b); break;
            case PHOTOS: photos(n, (int) Math.min(read(a).getLong(), 100)); break;
            case SHARE:
                done(n, said(go(Intent.createChooser(new Intent(Intent.ACTION_SEND).setType("text/plain").putExtra(Intent.EXTRA_TEXT, text(b)), null)) ? YES : FAILED));
                wipe(b);
                break;
            case CAMERA:
            case PHOTO_CAMERA: {
                Main m = front;
                if (m == null) { done(n, said(FAILED)); break; }
                if (!main.post(() -> requestCamera(m, n, what == PHOTO_CAMERA))) done(n, said(FAILED));
                break;
            }
            // Android's own question whether Vulti is to fill; once it does, on Android 14 the page where passkeys are turned on as well.
            case AUTOFILL: {
                Uri me = Uri.parse("package:" + app.getPackageName());
                android.view.autofill.AutofillManager m = app.getSystemService(android.view.autofill.AutofillManager.class);
                boolean on = m != null && m.hasEnabledAutofillServices();
                Intent page = !on ? new Intent(Settings.ACTION_REQUEST_SET_AUTOFILL_SERVICE, me) : Build.VERSION.SDK_INT >= 34 ? new Intent(Settings.ACTION_CREDENTIAL_PROVIDER, me) : null;
                done(n, said((page != null && go(page)) || go(new Intent(Settings.ACTION_SETTINGS)) ? YES : FAILED));
                break;
            }
            case ALLOW: {
                boolean ask = a[1] == 1;
                if (a[0] == 1) {
                    String title = text(b);
                    beside.execute(() -> { byte got = FAILED; try { got = !ask ? FAILED : !locks() ? (go(new Intent(Settings.ACTION_SECURITY_SETTINGS)) ? CANCELLED : FAILED) : person(title) ? YES : CANCELLED; } catch (Exception e) { /* it was not said */ } done(n, said(got)); });
                } else if (!ask) done(n, said(fills() ? YES : NO));
                else done(n, said(go(fillPage()) || go(new Intent(Settings.ACTION_SETTINGS)) ? CANCELLED : FAILED));     // looked at when the person comes back
                break;
            }
            case SHUTTER: {
                long ticket = read(a).getLong();
                if (!main.post(() -> {
                    if (abandoned(n)) return;
                    Eye.shutter(front, ticket, answer -> done(n, answer == null ? said(FAILED) : answer));
                })) done(n, said(FAILED));
                break;
            }
            case CAMERA_STOP: {
                long ticket = read(a).getLong();
                done(n, said(main.post(() -> Eye.stop(ticket)) ? YES : FAILED));
                break;
            }
            case NOTIFY: {
                // Blood remembers a successful request across launches.
                if (Build.VERSION.SDK_INT < 33) { done(n, said(YES)); break; }
                Main m = front;
                if (m == null || !main.post(() -> {
                    if (abandoned(n)) return;
                    done(n, said(hosts(m) && m.askToNotify() ? YES : FAILED));
                })) done(n, said(FAILED));
                break;
            }
            default: beside.execute(() -> {
                byte[] out;
                try { out = what == READ_OCR ? readOcr(n, a, b) : work(what, a, b); } catch (Exception | OutOfMemoryError e) { out = said(what == PIXELS || what == CODE || what == PAGE || what == PHOTO || what == WRITE || what == WHERE ? NO : FAILED); }
                wipe(a);
                wipe(b);
                done(n, out);
            });
        }
        return ByteBuffer.allocate(8).putLong(n).array();
    }

    // Both the queued request and the permission result can outlive their scanner.
    private static void requestCamera(Main m, long n, boolean photo) {
        if (abandoned(n)) return;
        if (m != front || !m.cameraVisible()) { done(n, said(FAILED)); return; }
        boolean requested = m.leaveForCamera(() -> {
            if (abandoned(n)) return;
            if (m != front || !m.cameraVisible()) { done(n, said(FAILED)); return; }
            Eye.open(m, n, photo, came -> done(n, said(came)));
        });
        if (!requested) done(n, said(FAILED));
    }

    private static OcrModels modelFiles;
    private static synchronized OcrModels models() {
        if (modelFiles == null) modelFiles = new OcrModels(app.getNoBackupFilesDir());
        return modelFiles;
    }

    private static synchronized boolean pendingOcr(long ticket) { return !left.contains(ticket); }

    // Only READ_OCR may ask. Ordinary thumbnails, QR decoding, image-only
    // PDFs and already searchable pages require no model or network.
    private static boolean confirmOcr(long ticket) throws InterruptedException {
        Main owner = front;
        if (owner == null) return false;
        long turn = owner.displayTurn;
        CountDownLatch reply = new CountDownLatch(1);
        boolean[] yes = {false};
        String[] said = words(owner, "Download OCR Model", "Download 11.5 MB from GitHub once for searchable PDFs, cards, IDs and passports. Images stay on this device. Text recognition works offline afterwards.", "Download", "Not now");
        android.app.AlertDialog[] prompt = {null};
        if (!main.post(() -> {
            if (!visible(owner, turn) || !pendingOcr(ticket)) { reply.countDown(); return; }
            try {
                prompt[0] = new android.app.AlertDialog.Builder(owner)
                    .setTitle(said[0])
                    .setMessage(said[1])
                    .setPositiveButton(said[2], (dialog, button) -> { yes[0] = true; reply.countDown(); })
                    .setNegativeButton(said[3], null)
                    .setOnDismissListener(dialog -> reply.countDown()).show();
            } catch (RuntimeException e) { reply.countDown(); }
        })) return false;
        try {
            while (!reply.await(250, java.util.concurrent.TimeUnit.MILLISECONDS)) {
                if (!visible(owner, turn) || !pendingOcr(ticket)) return false;
            }
            return yes[0] && visible(owner, turn) && pendingOcr(ticket);
        } finally {
            main.post(() -> { if (prompt[0] != null && prompt[0].isShowing()) prompt[0].dismiss(); });
        }
    }

    private static byte[] readOcr(long n, byte[] a, byte[] image) throws Exception {
        int side = (int) read(a).getLong();
        boolean barcode = side == 3200;
        OcrModels files = models();
        if (!files.ready()) {
            if (confirmOcr(n)) {
                try {
                    files.install((url, limit) -> {
                        if (!pendingOcr(n)) throw new IOException();
                        return web(url, limit, false, "User-Agent", "Vulti");
                    });
                } catch (IOException e) {
                    if (!barcode) return said(FAILED);
                }
            } else if (!barcode) return said(CANCELLED);
        }
        if (!pendingOcr(n)) return said(CANCELLED);
        return plain(image(image, side));
    }

    private static byte[] work(byte what, byte[] a, byte[] b) throws Exception {
        switch (what) {
            case CODE:
            case PIXELS: return plain(image(b, (int) read(a).getLong()));
            case PAGE: {
                ByteBuffer request = read(a);
                return page(b, (int) request.getLong(), request.getInt());
            }
            case PNG:
            case JPEG: {
                ByteBuffer r = read(a);
                Bitmap m = Bitmap.createBitmap(r.getInt(), r.getInt(), Bitmap.Config.ARGB_8888);
                byte[] out = packed(m, b, what == PNG ? Bitmap.CompressFormat.PNG : Bitmap.CompressFormat.JPEG, 90);
                return said(BYTES, "", out);
            }
            case PHOTO: {
                // PhotoPrep.clean: smaller by a quarter until it fits. What compress writes says nothing but the picture and its colours.
                long most = read(a).getLong();
                for (int side = 4096; side >= 256; side = side * 3 / 4) {
                    Bitmap m = image(b, side);
                    byte[] j = packed(m, null, Bitmap.CompressFormat.JPEG, 85);
                    if (j.length <= most) return said(BYTES, "", j);
                    wipe(j);
                }
                return said(TOO_LARGE);
            }
            case WRITE: {
                ByteBuffer r = read(a);
                byte[] tree = new byte[r.getInt()], name = new byte[r.remaining() - tree.length];
                r.get(tree).get(name);
                synchronized (backups) { replace(Uri.parse(text(tree)), text(name), b); }
                return said(YES);
            }
            case GALLERY: { Uri u = gallery(text(a), b); return keyKept("/gallery", u, b); }
            case WHERE: return said(TEXT, folder(Uri.parse(text(b))), new byte[0]);
            case FETCH: { ByteBuffer r = read(a); long most = r.getLong(); byte[] accept = new byte[r.remaining()]; r.get(accept); return said(BYTES, "", web(text(b), most, true, accept.length == 0 ? null : new String[] {"Accept", text(accept)})); }
            case RANGE: return said(BYTES, "", web("https://api.pwnedpasswords.com/range/" + text(b), 1 << 20, false, "Add-Padding", "true", "User-Agent", "Vulti"));
            default: return said(FAILED);
        }
    }

    // ------------------------------------------------------------- pictures

    /** PictureCodec.rgba: any image, upright, sRGB, its longest side at most `side`. */
    private static Bitmap image(byte[] b, int side) throws IOException {
        return ImageDecoder.decodeBitmap(ImageDecoder.createSource(ByteBuffer.wrap(b)), (d, info, s) -> {
            d.setAllocator(ImageDecoder.ALLOCATOR_SOFTWARE);
            d.setTargetColorSpace(ColorSpace.get(ColorSpace.Named.SRGB));
            int w = info.getSize().getWidth(), h = info.getSize().getHeight(), most = Math.max(w, h);
            if (side > 0 && most > side) d.setTargetSize(Math.max(1, (int) (w * (double) side / most)), Math.max(1, (int) (h * (double) side / most)));
        });
    }

    /** Android getPixels gives non-premultiplied sRGB, including for a
     * non-ARGB source. Send each row as big-endian ARGB for Blood to draw. */
    private static byte[] plain(Bitmap m) {
        return plain(m, 0);
    }

    private static byte[] plain(Bitmap m, int pages) {
        byte[] out = null;
        int[] row = null;
        try {
            int w = m.getWidth(), h = m.getHeight();
            if (w <= 0 || h <= 0 || w > 16384 || h > 16384) return said(NO);
            out = new byte[(pages > 0 ? 13 : 9) + w * h * 4];
            ByteBuffer header = ByteBuffer.wrap(out).put(pages > 0 ? PAGE_ARGB : ARGB).putInt(w).putInt(h);
            if (pages > 0) header.putInt(pages);
            java.nio.IntBuffer pixels = header.asIntBuffer();
            row = new int[w];
            for (int y = 0; y < h; y++) {
                m.getPixels(row, 0, w, 0, y, w, 1);
                pixels.put(row);
            }
            byte[] reply = out;
            out = null;
            return reply;
        } finally {
            if (row != null) Arrays.fill(row, 0);
            wipe(out);
            m.recycle();
        }
    }

    /** Bitmap.compress can fail after writing a partial file. Never return it. */
    private static byte[] packed(Bitmap m, byte[] rgba, Bitmap.CompressFormat how, int quality) throws IOException {
        class Encoded extends ByteArrayOutputStream {
            void discard() { wipe(buf); }
        }
        try {
            if (rgba != null) m.copyPixelsFromBuffer(ByteBuffer.wrap(rgba));
            Encoded out = new Encoded();
            try {
                if (!m.compress(how, quality, out) || out.size() == 0) throw new IOException();
                return out.toByteArray();
            } finally { out.discard(); }
        } finally {
            try { if (m.isMutable()) m.eraseColor(0); }
            finally { m.recycle(); }
        }
    }

    /** A PDF's first page, from memory alone (Preview.kt). */
    private static byte[] page(byte[] b, int side, int index) throws Exception {
        if (index < 0 || side <= 0 || side > 16384) return said(NO);
        java.io.FileDescriptor fd = Os.memfd_create("vulti-page", OsConstants.MFD_CLOEXEC);
        ParcelFileDescriptor file;
        try {
            for (int at = 0; at < b.length; ) {
                int n = Os.write(fd, b, at, b.length - at);
                if (n <= 0) throw new IOException("PDF write stalled");
                at += n;
            }
            Os.lseek(fd, 0, OsConstants.SEEK_SET);
            file = ParcelFileDescriptor.dup(fd);
        } finally { Os.close(fd); }
        // Invalid input may throw before PdfRenderer takes ownership of file.
        try (ParcelFileDescriptor owned = file; PdfRenderer r = new PdfRenderer(owned)) {
            int count = r.getPageCount();
            if (index >= count) return said(NO);
            try (PdfRenderer.Page p = r.openPage(index)) {
                double k = side / (double) Math.max(p.getWidth(), p.getHeight());
                Bitmap m = Bitmap.createBitmap(Math.max(1, (int) (p.getWidth() * k)), Math.max(1, (int) (p.getHeight() * k)), Bitmap.Config.ARGB_8888);
                try {
                    p.render(m, null, null, PdfRenderer.Page.RENDER_MODE_FOR_DISPLAY);
                } catch (RuntimeException | Error failure) {
                    m.recycle();
                    throw failure;
                }
                return plain(m, count);
            }
        }
    }

    // ------------------------------------------------------------- files

    private interface Then { byte[] of(Intent i) throws Exception; }
    /** The main thread owns the picker while Android has the question.
     * Only a matching result transfers it to the I/O worker. */
    private static final class Picker {
        final Main owner;
        final long ticket;
        final byte[] export;
        final Then then;
        Picker(Main owner, long ticket, byte[] export, Then then) {
            this.owner = owner; this.ticket = ticket; this.export = export; this.then = then;
        }
        void stop(byte reason) { wipe(export); done(ticket, said(reason)); }
        void deliver(Intent got) {
            if (abandoned(ticket)) { wipe(export); return; }
            if (owner != front) { stop(CANCELLED); return; }
            byte[] out;
            try { out = then.of(got); } catch (Exception | OutOfMemoryError e) { out = said(FAILED); }
            finally { wipe(export); }
            done(ticket, out);
        }
    }
    private static final HashMap<Integer, Picker> waiting = new HashMap<>();
    private static int asked = 100;

    static boolean picking(Main owner) {
        for (Picker p : waiting.values()) if (p.owner == owner) return true;
        return false;
    }
    private static void cancelPickers(long ticket, Main owner) {
        for (int code : new ArrayList<>(waiting.keySet())) {
            Picker p = waiting.get(code);
            if (p == null || (owner != null ? owner != p.owner : ticket != p.ticket)) continue;
            waiting.remove(code);
            p.stop(CANCELLED);
            try { p.owner.finishActivity(code); } catch (RuntimeException ignored) { /* late results are ignored */ }
        }
    }
    private static void send(long n, Intent i, Then then) { send(n, i, null, then); }
    private static void send(long n, Intent i, byte[] export, Then then) {
        Picker p = new Picker(front, n, export, then);
        if (!main.post(() -> {
            if (abandoned(n)) { wipe(export); return; }
            int code = ++asked & 0x7fff;
            if (p.owner == null || p.owner != front || p.owner.isFinishing() || waiting.containsKey(code)) { p.stop(FAILED); return; }
            waiting.put(code, p);
            try {
                try { p.owner.startActivityForResult(i, code); }
                catch (ActivityNotFoundException missing) {
                    if (Settings.ACTION_WIFI_ADD_NETWORKS.equals(i.getAction())) { waiting.remove(code); done(n, said(TEXT, "This phone can't add networks from apps", new byte[0])); return; }
                    // Some devices have the API but no picker Activity.
                    // Reuse the same owner and ticket, never retry a denial.
                    if (!MediaStore.ACTION_PICK_IMAGES.equals(i.getAction())) throw missing;
                    p.owner.startActivityForResult(imageDocuments(i.hasExtra(MediaStore.EXTRA_PICK_IMAGES_MAX)), code);
                }
            } catch (RuntimeException e) { waiting.remove(code); p.stop(FAILED); }
        })) p.stop(FAILED);
    }
    static void back(Main owner, int code, int result, Intent i) {
        Picker p = waiting.get(code);
        if (p == null || p.owner != owner) return;
        waiting.remove(code);
        if (result != Activity.RESULT_OK || i == null) { p.stop(CANCELLED); return; }
        try { beside.execute(() -> p.deliver(i)); }
        catch (RuntimeException e) { p.stop(FAILED); }
    }

    /** `list`: a list of passwords is asked for, which the person may want deleted afterwards. */
    private static void pick(long n, Intent how, long most, boolean list) {
        send(n, how, i -> {
            if (i == null || i.getData() == null) return said(CANCELLED);
            byte[] b = whole(i.getData(), most);
            return b == null ? said(TOO_LARGE, called(i.getData()), new byte[0]) : said(FILE, list ? listed(i.getData()) : called(i.getData()), b);
        });
    }

    /** Android's own "Save this network?" (`JoinButton`, WifiScan.kt): WPA2's passphrase, which a WPA3 network takes too, or an open network. Yes: saved, or there already. */
    private static void join(long n, String ssid, byte[] password) {
        try {
            android.net.wifi.WifiNetworkSuggestion.Builder w = new android.net.wifi.WifiNetworkSuggestion.Builder().setSsid(ssid);
            if (password.length > 0) w.setWpa2Passphrase(text(password));
            ArrayList<android.net.wifi.WifiNetworkSuggestion> one = new ArrayList<>(List.of(w.build()));
            send(n, new Intent(Settings.ACTION_WIFI_ADD_NETWORKS).putParcelableArrayListExtra(Settings.EXTRA_WIFI_NETWORK_LIST, one), i -> {
                ArrayList<Integer> codes = i.getIntegerArrayListExtra(Settings.EXTRA_WIFI_NETWORK_RESULT_LIST);
                return said(codes == null || codes.isEmpty() ? CANCELLED : joined(codes.get(0)) ? YES : NO);
            });
        } catch (RuntimeException e) { done(n, said(NO)); }     // a password that Android does not take
        finally { wipe(password); }
    }
    private static boolean joined(int code) { return code == Settings.ADD_WIFI_RESULT_SUCCESS || code == Settings.ADD_WIFI_RESULT_ALREADY_EXISTS; }

    private static Intent imageDocuments(boolean multiple) {
        Intent i = new Intent(Intent.ACTION_OPEN_DOCUMENT).addCategory(Intent.CATEGORY_OPENABLE).setType("image/*");
        if (multiple) i.putExtra(Intent.EXTRA_ALLOW_MULTIPLE, true);
        return i;
    }

    /** The system's photo picker: it needs no permission, and gives what is chosen alone. */
    private static void photos(long n, int most) {
        Intent how;
        if (Build.VERSION.SDK_INT >= 33 && most <= MediaStore.getPickImagesMaxLimit()) {
            how = new Intent(MediaStore.ACTION_PICK_IMAGES).setType("image/*");
            if (most > 1) how.putExtra(MediaStore.EXTRA_PICK_IMAGES_MAX, most);
        } else how = imageDocuments(most > 1);
        send(n, how, i -> {
            List<Uri> all = new ArrayList<>();
            if (i != null && i.getClipData() != null) for (int k = 0; k < i.getClipData().getItemCount() && k < most; k++) all.add(i.getClipData().getItemAt(k).getUri());
            else if (i != null && i.getData() != null) all.add(i.getData());
            Runtime heap = Runtime.getRuntime();
            long room = heap.maxMemory() - heap.totalMemory() + heap.freeMemory();
            return photoBatch(all, room);
        });
    }

    // Reserve space for the encoded reply, growing stream buffers and other
    // live allocations. Oversize photos count as misses, as for a failed read.
    private static byte[] photoBatch(List<Uri> all, long room) {
        int budget = (int) Math.min(Integer.MAX_VALUE - 8L, Math.max(0, room / 3));
        byte[][] files = new byte[all.size()][];
        int size = 5, missed = 0;
        try {
            for (int k = 0; k < files.length; k++) {
                int remaining = budget - size - 4;
                Uri uri = all.get(k);
                if (remaining > 0 && uri != null) {
                    try { files[k] = whole(uri, Math.min(remaining, 256 << 20)); }
                    catch (IOException | RuntimeException e) { /* counted below */ }
                }
                if (files[k] == null || files[k].length == 0) missed++;
                else size += 4 + files[k].length;
            }
            ByteBuffer out = ByteBuffer.allocate(size).put(PHOTOS_ARE).putInt(missed);
            for (byte[] b : files) if (b != null && b.length != 0) out.putInt(b.length).put(b);
            return out.array();
        } finally {
            for (byte[] b : files) wipe(b);
        }
    }

    /** Null: it is longer than `most`. */
    private static byte[] whole(Uri u, long most) throws IOException {
        try (InputStream in = app.getContentResolver().openInputStream(u)) { if (in == null) throw new IOException(); return whole(in, most, Long.MAX_VALUE); }
    }
    private static byte[] whole(InputStream in, long most, long until) throws IOException {
        if (most < 0) return null;
        int limit = (int) Math.min(most, Integer.MAX_VALUE - 8L);
        byte[] all = new byte[Math.min(1 << 16, limit)];
        int n = 0;
        try {
            while (true) {
                if (System.nanoTime() > until) throw new IOException();
                if (n == all.length) {
                    // Probe first. Exactly at the limit, do not double the
                    // buffer or make a second full copy just to find EOF.
                    int next = in.read();
                    if (System.nanoTime() > until) throw new IOException();
                    if (next < 0) { byte[] out = all; all = null; return out; }
                    if (n == limit) return null;
                    byte[] more = Arrays.copyOf(all, (int) Math.min(n * 2L, limit));
                    wipe(all);
                    all = more;
                    all[n++] = (byte) next;
                    continue;
                }
                int k = in.read(all, n, all.length - n);
                if (System.nanoTime() > until || k == 0) throw new IOException();
                if (k < 0) return Arrays.copyOf(all, n);
                n += k;
            }
        } finally { wipe(all); }
    }

    private static void write(Uri u, byte[] b) throws IOException {
        try (OutputStream out = app.getContentResolver().openOutputStream(u, "wt")) { if (out == null) throw new IOException(); out.write(b); }
    }

    /** The document that the person chose for `b`. Half written it is no use, and may hold passwords in the clear: as the released app, take it away again.
     * One that would not open was not touched, and may be the only good key or backup, saved over itself: unlike the released app, it stays. */
    private static void fill(Uri u, byte[] b) throws IOException {
        OutputStream to = app.getContentResolver().openOutputStream(u, "wt");
        if (to == null) throw new IOException();
        try (OutputStream out = to) { out.write(b); }
        catch (IOException | RuntimeException e) {
            try { DocumentsContract.deleteDocument(app.getContentResolver(), u); } catch (Exception stays) { /* and the app says that nothing was saved */ }
            throw e;
        }
    }

    /** The files of a key and a backup, by the names Blood gives them (`ui_shell.jobs.recovery_file`). */
    private static final java.util.regex.Pattern ONLY = java.util.regex.Pattern.compile("(Picture|Emergency code)( [0-9]{4})?\\.(png|jpg)|.*\\.vultibackup");
    /** Where its copies went in this run of the app, each by `known`. */
    private static final java.util.LinkedHashMap<String, Uri> keys = new java.util.LinkedHashMap<>();

    /** A copy of the key counts once it was read back from the address that the system gave and is this very picture, and the earlier ones are looked at again: two are two
     * documents that are both there. What cannot be read back is said to be saved, and no more. */
    private static byte[] keyKept(Uri u, byte[] b) { return keyKept(known(u), u, b); }
    private static synchronized byte[] keyKept(String at, Uri u, byte[] b) {
        if (!same(u, b)) return said(SAVED, called(u), new byte[0]);
        StringBuilder gone = new StringBuilder();
        for (var k = keys.entrySet().iterator(); k.hasNext(); ) {
            var one = k.next();
            if (one.getKey().equals(at) || same(one.getValue(), b)) continue;
            gone.append(gone.length() == 0 ? "" : "\n").append(one.getKey());
            k.remove();
        }
        keys.put(at, u);
        return said(CHECKED, at, bytes(gone.toString()));
    }

    /** The document by its provider and that one's own name for it: the same one chosen twice may come with another address. */
    private static String known(Uri u) {
        String id;
        try { id = DocumentsContract.getDocumentId(u); } catch (IllegalArgumentException e) { id = u.getPath(); }
        return u.getAuthority() + "/" + id;
    }

    /** In pieces, for a backup may be large; and no longer than 20 seconds and one for each megabyte. */
    private static boolean same(Uri u, byte[] b) {
        byte[] piece = new byte[1 << 16];
        long until = System.nanoTime() + 20_000_000_000L + b.length * 1000L;
        try (InputStream in = app.getContentResolver().openInputStream(u)) {
            if (in == null) return false;
            int n = 0;
            for (int k; (k = in.read(piece)) >= 0; n += k) {
                if (k == 0 || System.nanoTime() > until || k > b.length - n || !Arrays.equals(piece, 0, k, b, n, n + k)) return false;
            }
            return n == b.length;
        } catch (IOException | RuntimeException e) { return false; }
        finally { wipe(piece); }
    }

    /** The lists of passwords that were saved or read, each by what the app was told: a number and the name. In memory alone, until LET_GO. */
    private static final HashMap<String, Uri> lists = new HashMap<>();
    /** Never the same number twice: an address is not to take another's place. */
    private static long listsEver;
    private static String listed(Uri u) {
        synchronized (lists) { String s = ++listsEver + "/" + called(u).replace('/', '_'); lists.put(s, u); return s; }
    }
    /** Gone for good, as in the released app, and looked at afterwards. */
    private static boolean deleted(String which) throws Exception {
        Uri u;
        synchronized (lists) { u = lists.get(which); }
        if (u == null || !DocumentsContract.deleteDocument(app.getContentResolver(), u)) return false;
        try (InputStream in = app.getContentResolver().openInputStream(u)) { if (in != null) return false; }
        catch (IOException | RuntimeException e) { /* nobody can read it: it is gone */ }
        synchronized (lists) { lists.remove(which); }
        return true;
    }

    /** Whether something else than `b` is in the document already. A new one is empty. One that nobody may read is a new one too, unless its provider
     * says that there is something in it. */
    private static boolean taken(Uri u, byte[] b) {
        int first;
        try (InputStream in = app.getContentResolver().openInputStream(u)) {
            if (in == null) return size(u) > 0;
            first = in.read();
        } catch (IOException | RuntimeException e) { return size(u) > 0; }
        return first >= 0 && !same(u, b);
    }
    /** As its provider says it; 0 where it says nothing. */
    private static long size(Uri u) {
        try (Cursor c = app.getContentResolver().query(u, new String[] {OpenableColumns.SIZE}, null, null, null)) { return c != null && c.moveToFirst() && !c.isNull(0) ? c.getLong(0) : 0; }
        catch (RuntimeException e) { return 0; }
    }

    /** Into the shared Pictures folder; no permission is needed for it from Android 10. Nothing stays of one that did not get there whole. */
    private static Uri gallery(String name, byte[] b) throws IOException {
        ContentResolver to = app.getContentResolver();
        ContentValues v = new ContentValues();
        v.put(MediaStore.Images.Media.DISPLAY_NAME, name);
        v.put(MediaStore.Images.Media.MIME_TYPE, name.endsWith(".png") ? "image/png" : "image/jpeg");
        v.put(MediaStore.Images.Media.RELATIVE_PATH, android.os.Environment.DIRECTORY_PICTURES);
        v.put(MediaStore.Images.Media.IS_PENDING, 1);
        Uri u = to.insert(MediaStore.Images.Media.getContentUri(MediaStore.VOLUME_EXTERNAL_PRIMARY), v);
        if (u == null) throw new IOException();
        boolean whole = false;
        try {
            write(u, b);
            v.clear();
            v.put(MediaStore.Images.Media.IS_PENDING, 0);
            whole = to.update(u, v, null, null) == 1;
        } finally { if (!whole) to.delete(u, null, null); }
        if (!whole) throw new IOException();
        return u;
    }

    private static String called(Uri u) {
        try (Cursor c = app.getContentResolver().query(u, new String[] {OpenableColumns.DISPLAY_NAME}, null, null, null)) {
            if (c != null && c.moveToFirst() && c.getString(0) != null) return c.getString(0);
        } catch (RuntimeException e) { /* it has none to say */ }
        return "";
    }

    private static Uri top(Uri tree) { return DocumentsContract.buildDocumentUriUsingTree(tree, DocumentsContract.getTreeDocumentId(tree)); }
    private static String folder(Uri tree) throws IOException { String s = called(top(tree)); if (s.isEmpty()) throw new IOException(); return s; }

    private static final Object backups = new Object();

    /** SAF has no atomic replace. Keep the previous document until the
     * provider confirms the exact target name, including on providers
     * that change the URI on every rename. */
    private static void replace(Uri tree, String name, byte[] b) throws Exception {
        android.content.ContentResolver r = app.getContentResolver();
        Uri had = null;
        java.util.Set<String> names = new java.util.HashSet<>();
        try (Cursor c = r.query(DocumentsContract.buildChildDocumentsUriUsingTree(tree, DocumentsContract.getTreeDocumentId(tree)),
                new String[] {DocumentsContract.Document.COLUMN_DOCUMENT_ID, DocumentsContract.Document.COLUMN_DISPLAY_NAME,
                        DocumentsContract.Document.COLUMN_MIME_TYPE}, null, null, null)) {
            if (c == null) throw new IOException();
            while (c.moveToNext()) {
                String label = c.getString(1);
                if (label != null && label.startsWith(name)) names.add(label);
                if (!name.equals(label)) continue;
                if (had != null || DocumentsContract.Document.MIME_TYPE_DIR.equals(c.getString(2))) throw new IOException();
                had = DocumentsContract.buildDocumentUriUsingTree(tree, c.getString(0));
            }
        }
        String keep = name + ".previous";
        for (int n = 1; names.contains(keep); n++) keep = name + ".previous." + n;
        String staging = name + ".part";
        for (int n = 1; names.contains(staging); n++) staging = name + ".part." + n;
        Uri part = DocumentsContract.createDocument(r, top(tree), "application/octet-stream", staging);
        if (part == null || part.equals(had)) throw new IOException();
        Uri previous = null;
        boolean installing = false;
        try {
            write(part, b);
            // The last one goes only for one that was read back.
            if (!same(part, b)) throw new IOException();
            if (had != null) {
                previous = DocumentsContract.renameDocument(r, had, keep);
                if (previous == null || previous.equals(part)) throw new IOException();
            }
            installing = true;
            Uri saved = DocumentsContract.renameDocument(r, part, name);
            if (saved == null || saved.equals(previous) || !name.equals(called(saved))) throw new IOException();
        } catch (Exception failed) {
            if (previous != null) {
                try {
                    Uri restored = DocumentsContract.renameDocument(r, previous, name);
                    if (restored == null || !name.equals(called(restored))) throw new IOException();
                } catch (Exception rollback) { failed.addSuppressed(rollback); }
            }
            // Never delete an ambiguous document after a provider may
            // have renamed it, or the prior copy if rollback failed.
            try {
                if (!part.equals(previous) && (!installing || staging.equals(called(part))))
                    DocumentsContract.deleteDocument(r, part);
            } catch (Exception cleanup) { failed.addSuppressed(cleanup); }
            throw failed;
        }
        if (previous != null) DocumentsContract.deleteDocument(r, previous);
    }

    // ------------------------------------------------------------- the web

    /** A whole reply with status 200, at most `most` long: no cache, no cookies, and by https alone (blood/ui_shell/fetch.blood). */
    private static byte[] web(String at, long most, boolean redirects, String... headers) throws IOException {
        long until = System.nanoTime() + 60_000_000_000L;
        for (int hop = 0; hop < 10; hop++) {
            URL u = new URL(at);
            if (!u.getProtocol().equals("https") || u.getUserInfo() != null || u.getHost().isEmpty()) throw new IOException();
            HttpURLConnection c = (HttpURLConnection) u.openConnection();
            try {
                c.setConnectTimeout(15_000);
                c.setReadTimeout(15_000);
                c.setUseCaches(false);
                c.setInstanceFollowRedirects(false);
                for (int i = 0; headers != null && i + 1 < headers.length; i += 2) c.setRequestProperty(headers[i], headers[i + 1]);
                int code = c.getResponseCode();
                if (redirects && code >= 301 && code <= 308 && c.getHeaderField("Location") != null) { at = new URL(u, c.getHeaderField("Location")).toString(); continue; }
                if (code != 200 || c.getContentLengthLong() > most) throw new IOException();
                byte[] b = whole(c.getInputStream(), most, until);
                if (b == null) throw new IOException();
                return b;
            } finally { c.disconnect(); }
        }
        throw new IOException();
    }
}
