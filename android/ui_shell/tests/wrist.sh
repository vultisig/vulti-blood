#!/bin/sh
# wrist.sh      The link to the watch (Wrist.java) on the JVM, over pipes in the place of Bluetooth: what is asked when, the messages, and how it ends.
# No radio and no Android: the watch app itself is the emulators' (README).
set -eu
here=$(cd "$(dirname "$0")" && pwd)
if [ "${1:-}" = --broken ]; then
    n=0
    while IFS= read -r f; do
        if said=$(WRIST_EDIT=$f "$0" 2>&1); then echo "NOT SEEN: $f" >&2; exit 1; fi
        case $said in *"WristTest.main("*) n=$((n + 1)) ;; *) echo "$said" >&2; exit 1 ;; esac
    done <<'F'
s/ask = adds && !asked/ask = !asked/
s/ask = adds && !asked/ask = adds/
s/if (!asking) bits |=/bits |=/
s/|| major == BluetoothClass.Device.Major.UNCATEGORIZED/|| major == 1024/
s/n < 1 || n > MOST/n < 1/
s/in.readFully(m);/in.read(m);/
s/putInt(message.length)/putInt(message.length + 4)/
s/if (waits != mine) return;//
s/if (ends) drop();/if (ends) { }/
s/try { v.stopAdvertising(was); }/try { }/
s/if (b.length == 16) {/{/
s/        if (was) state();//
s/call(false);     \/\/ it is here//
s/if (on \&\& socket != null) return;//
s/if (called()) return 250;//
s/Math.min(2 \* vain++, 20)/0/
s/if (adds != adding || want) { vain = 0; notifyAll(); }//
s/            said = null;$//
s/if (owner != who) return false; owner = 0;/owner = 0;/
s/if (owner != who) return false; owner = 0;/if (owner != who) return false;/
s/synchronized (this) { events.clear(); }//
s/if (who != 0 \&\& who != owner) return;//
s/ || prefs().getBoolean(ONCE_ASKED, false)) return;/) return;/
s/if (m.askNearby()) noted();/if (m.askNearby()) { }/
s/vain = let ? 3 : 0;/vain = 0;/
s/events.removeIf(e -> e\[0\] == HEARD);//
s/if (!d.getAddress().equals(prefs().getString(LAST, null))) prefs/prefs/
s/if (a\[3\] == 1) w.forget();//
s/remove(ONCE_ASKED)/clear()/
s/app.registerReceiver(r, f);//
s/if (was != null) app.unregisterReceiver(was);//
s/f.addAction(BluetoothDevice.ACTION_BOND_STATE_CHANGED);//
s/            if (owner != who) return;$//
s/        quiet(0, null);//
s/f.addAction(BluetoothDevice.ACTION_ACL_CONNECTED);//
s/f.addAction(BluetoothDevice.ACTION_ACL_DISCONNECTED);//
s/for (BluetoothDevice d : watches()) {/for (BluetoothDevice d : manager.getAdapter().getBondedDevices()) {/
s/ || holds != null \&\& holds == up) return;/) return;/
s/                holds = null;//
s/if (adds \&\& !adding) said = null;//
F
    echo "wrist: $n faults, all seen"; exit 0
fi
src=$here/../java/com/vulti/blood
d=$(mktemp -d "${1:-${TMPDIR:-/tmp}}/wrist.XXXXXXXX"); trap 'rm -rf "$d"' EXIT
mkdir -p "$d/s/com/vulti/blood"; cp "$src/Wrist.java" "$d/s/com/vulti/blood/"
python3 - "$d/s" <<'P'
import os, sys
def put(name, body):
    pack, cls = name.rsplit('.', 1); f = os.path.join(sys.argv[1], *pack.split('.')); os.makedirs(f, exist_ok=True)
    open(os.path.join(f, cls + '.java'), 'w').write('package %s;\n%s' % (pack, body))
B = 'android.bluetooth.'
put('android.Manifest', 'public class Manifest { public static class permission { public static final String BLUETOOTH_CONNECT = "connect", BLUETOOTH_ADVERTISE = "advertise"; } }')
put('android.annotation.SuppressLint', 'public @interface SuppressLint { String[] value(); }')
put('android.os.Build', 'public class Build { public static String MODEL = "Model"; }')
put('android.util.Log', 'public class Log { public static int i(String t, String m) { return 0; } }')
put('android.os.Looper', 'public class Looper { public static Looper getMainLooper() { return null; } }')
put('android.os.Handler', '''public class Handler { public Handler(Looper l) {}
    static final java.util.concurrent.ScheduledExecutorService one = java.util.concurrent.Executors.newSingleThreadScheduledExecutor(r -> { Thread t = new Thread(r); t.setDaemon(true); return t; });
    public boolean post(Runnable r) { one.execute(r); return true; }
    public boolean postDelayed(Runnable r, long ms) { one.schedule(r, ms, java.util.concurrent.TimeUnit.MILLISECONDS); return true; } }''')
put('android.os.ParcelUuid', 'public class ParcelUuid { public final java.util.UUID id; public ParcelUuid(java.util.UUID u) { id = u; } }')
put('android.provider.Settings', 'public class Settings { public static class Global { public static final String DEVICE_NAME = "n"; public static String getString(Object o, String n) { return "Pixel"; } } }')
put('android.content.pm.ApplicationInfo', 'public class ApplicationInfo { public static final int FLAG_DEBUGGABLE = 2; public int flags; }')
put('android.content.pm.PackageManager', 'public class PackageManager { public static final int PERMISSION_GRANTED = 0; public static final String FEATURE_BLUETOOTH = "b"; public boolean there = true; public boolean hasSystemFeature(String s) { return there; } }')
put('android.content.SharedPreferences', '''public class SharedPreferences { public String last; public volatile boolean once;
    public boolean getBoolean(String k, boolean d) { return once; } public SharedPreferences putBoolean(String k, boolean b) { once = b; return this; } public SharedPreferences clear() { last = null; once = false; return this; }
    public String getString(String k, String d) { return last == null ? d : last; }
    public int writes, addresses; public boolean contains(String k) { return k.equals("asked") ? once : last != null; } public SharedPreferences remove(String k) { if (k.equals("asked")) once = false; else last = null; return this; }
    public SharedPreferences edit() { writes++; return this; } public SharedPreferences putString(String k, String v) { last = v; addresses++; return this; } public void apply() {} }''')
put('android.content.Context', '''public class Context { public static final int MODE_PRIVATE = 0;
    public final android.bluetooth.BluetoothManager m = new android.bluetooth.BluetoothManager(); public final android.content.pm.PackageManager p = new android.content.pm.PackageManager();
    public final SharedPreferences prefs = new SharedPreferences(); public final java.util.Set<String> given = java.util.concurrent.ConcurrentHashMap.newKeySet();
    public <T> T getSystemService(Class<T> c) { return c.cast(m); } public android.content.pm.PackageManager getPackageManager() { return p; }
    public final java.util.Map<BroadcastReceiver, IntentFilter> hear = new java.util.concurrent.ConcurrentHashMap<>();
    public Intent registerReceiver(BroadcastReceiver r, IntentFilter f) { hear.put(r, f); return null; } public void unregisterReceiver(BroadcastReceiver r) { if (hear.remove(r) == null) throw new IllegalArgumentException(); }
    public void tell(String what) { hear.forEach((r, f) -> { if (f.all.contains(what)) r.onReceive(this, new Intent()); }); }
    public int checkSelfPermission(String s) { return given.contains(s) ? 0 : -1; } public Object getContentResolver() { return null; }
    public SharedPreferences getSharedPreferences(String n, int i) { return prefs; } public android.content.pm.ApplicationInfo getApplicationInfo() { return new android.content.pm.ApplicationInfo(); } }''')
put('android.content.Intent', 'public class Intent {}')
put('android.content.BroadcastReceiver', 'public abstract class BroadcastReceiver { public abstract void onReceive(Context c, Intent i); }')
put('android.content.IntentFilter', 'public class IntentFilter { public final java.util.Set<String> all = new java.util.HashSet<>(); public IntentFilter(String s) { all.add(s); } public void addAction(String s) { all.add(s); } }')
put(B + 'BluetoothProfile', 'public interface BluetoothProfile { int GATT = 7; }')
put(B + 'BluetoothManager', 'public class BluetoothManager { public java.util.List<BluetoothDevice> getConnectedDevices(int profile) { return java.util.List.of(); } public final BluetoothAdapter a = new BluetoothAdapter(); public BluetoothAdapter getAdapter() { return a; } }')
put(B + 'BluetoothAdapter', '''public class BluetoothAdapter { public static final String ACTION_STATE_CHANGED = "switch"; public volatile boolean on = true; public final java.util.Set<BluetoothDevice> bonded = new java.util.LinkedHashSet<>();
    public final android.bluetooth.le.BluetoothLeAdvertiser v = new android.bluetooth.le.BluetoothLeAdvertiser();
    public boolean isEnabled() { return on; } public java.util.Set<BluetoothDevice> getBondedDevices() { return bonded; } public android.bluetooth.le.BluetoothLeAdvertiser getBluetoothLeAdvertiser() { return v; } }''')
put(B + 'BluetoothClass', '''public class BluetoothClass { final int m; public BluetoothClass(int m) { this.m = m; } public int getMajorDeviceClass() { return m; }
    public static class Device { public static class Major { public static final int WEARABLE = 1792, UNCATEGORIZED = 7936; } } }''')
put(B + 'BluetoothDevice', '''public class BluetoothDevice { public static final String ACTION_BOND_STATE_CHANGED = "bond", ACTION_CLASS_CHANGED = "class", ACTION_ACL_CONNECTED = "link", ACTION_ACL_DISCONNECTED = "no link"; public volatile boolean linked; public boolean isConnected() { return linked; } final String at; final int major; public volatile boolean answers; public final java.util.concurrent.atomic.AtomicInteger tried = new java.util.concurrent.atomic.AtomicInteger();
    public volatile BluetoothSocket last; public volatile java.util.UUID service;
    public BluetoothDevice(String a, int m) { at = a; major = m; } public String getAddress() { return at; } public BluetoothClass getBluetoothClass() { return new BluetoothClass(major); }
    public BluetoothSocket createRfcommSocketToServiceRecord(java.util.UUID u) throws java.io.IOException { service = u; return new BluetoothSocket(this); } }''')
put(B + 'BluetoothSocket', '''import java.io.*;
public class BluetoothSocket implements Closeable { final BluetoothDevice d; public volatile boolean closed;
    public final PipedOutputStream watch = new PipedOutputStream(); final PipedInputStream in; public volatile boolean slow;
    public final ByteArrayOutputStream out = new ByteArrayOutputStream() { @Override public void write(byte[] b) { if (slow) try { Thread.sleep(600); } catch (InterruptedException e) { } write(b, 0, b.length); } };
    BluetoothSocket(BluetoothDevice d) { this.d = d; try { in = new PipedInputStream(watch, 1 << 17); } catch (IOException e) { throw new Error(e); } }
    public void connect() throws IOException { d.tried.incrementAndGet(); if (!d.answers) throw new IOException(); d.last = this; }
    public InputStream getInputStream() { return in; } public OutputStream getOutputStream() throws IOException { if (closed) throw new IOException(); return out; }
    public void close() throws IOException { closed = true; watch.close(); } }''')
L = B + 'le.'
put(L + 'AdvertiseCallback', 'public abstract class AdvertiseCallback {}')
put(L + 'AdvertiseData', '''public class AdvertiseData { public android.os.ParcelUuid u; public static class Builder { final AdvertiseData d = new AdvertiseData();
    public Builder addServiceUuid(android.os.ParcelUuid u) { d.u = u; return this; } public Builder setIncludeDeviceName(boolean b) { if (b) throw new Error(); return this; } public AdvertiseData build() { return d; } } }''')
put(L + 'AdvertiseSettings', '''public class AdvertiseSettings { public static final int ADVERTISE_MODE_LOW_LATENCY = 2, ADVERTISE_TX_POWER_MEDIUM = 2; public static class Builder {
    public Builder setAdvertiseMode(int i) { return this; } public Builder setTxPowerLevel(int i) { return this; } public Builder setConnectable(boolean b) { if (b) throw new Error(); return this; } public AdvertiseSettings build() { return null; } } }''')
put(L + 'BluetoothLeAdvertiser', '''public class BluetoothLeAdvertiser { public final java.util.List<String> log = java.util.Collections.synchronizedList(new java.util.ArrayList<>());
    public void startAdvertising(AdvertiseSettings s, AdvertiseData d, AdvertiseCallback c) { log.add("start " + d.u.id); } public void stopAdvertising(AdvertiseCallback c) { log.add("stop"); } }''')
put('com.vulti.blood.Phone', 'class Phone { static final int WRIST = 40; static final java.util.concurrent.atomic.AtomicInteger told = new java.util.concurrent.atomic.AtomicInteger(); static void tell(int n) { if (n != WRIST) throw new Error(); told.incrementAndGet(); } }')
put('com.vulti.blood.Place', 'class Place { static boolean own; static boolean released(android.content.Context c) { return own; } }')
put('com.vulti.blood.Main', 'class Main { static volatile boolean plain = true; int asked; boolean can = true; synchronized boolean askNearby() { asked++; return can; } }')
put('com.vulti.blood.WristTest', '''import android.bluetooth.*;
import java.nio.ByteBuffer;
import java.util.*;
public class WristTest {
    static final android.content.Context c = new android.content.Context();
    static final Main m = new Main();
    static int checks;
    static void is(boolean b, String what) { checks++; if (!b) throw new AssertionError(what); }
    static void turn(boolean on, boolean adds) { turn(on, adds, false); }
    static long who = 7;
    static void turn(boolean on, boolean adds, boolean none) { turn(who, on, adds, none, false); }
    static void turn(long who, boolean on, boolean adds, boolean none, boolean ends) { Wrist.ask(c, m, new byte[] {1, (byte) (on ? 1 : 0), (byte) (adds ? 1 : 0), (byte) (none ? 1 : 0), (byte) (ends ? 1 : 0)}, ByteBuffer.allocate(8).putLong(who).array()); }
    static void once() { Wrist.ask(c, m, new byte[] {7}, new byte[0]); }
    static void look(long who, boolean on) { Wrist.ask(c, m, new byte[] {10, (byte) (on ? 1 : 0)}, ByteBuffer.allocate(8).putLong(who).array()); }
    static void call(boolean on) { Wrist.ask(c, m, new byte[] {6, (byte) (on ? 1 : 0)}, new byte[0]); }
    /** What was said last of Android's own connection, and how often: no state. */
    static int held = -1, helds;
    static byte[] next() { byte[] e = Wrist.ask(c, m, new byte[] {5}, new byte[0]); if (e == null || e[0] != 29) return e; is(e.length == 2, "holds"); held = e[1]; helds++; return next(); }
    static byte[] event(int ms) throws Exception { for (int i = 0; i <= ms; i += 5) { byte[] e = next(); if (e != null) return e; Thread.sleep(5); } return null; }
    /** The next state with these bits. */
    static void state(int bits, String why) throws Exception { int seen = -1; for (int i = 0; i < 20; i++) { byte[] e = event(1500); if (e == null) break; is(e[0] == 20, why + ": event " + e[0]); seen = e[1]; if (seen == bits) { is(new String(e, 2, e.length - 2).equals("Pixel"), "name"); return; } } throw new AssertionError(why + ": " + seen + " for " + bits); }
    static byte[] frame(byte[] b) { return ByteBuffer.allocate(4 + b.length).putInt(b.length).put(b).array(); }
    static void until(java.util.function.BooleanSupplier b, String why) throws Exception { for (int i = 0; i < 600 && !b.getAsBoolean(); i++) Thread.sleep(5); is(b.getAsBoolean(), why); }
    public static void main(String[] a) throws Exception {
        Thread.currentThread().setUncaughtExceptionHandler((t, e) -> { e.printStackTrace(); System.exit(1); });
        BluetoothDevice watch = new BluetoothDevice("01", 1792), ear = new BluetoothDevice("02", 1024);
        c.m.a.bonded.add(ear);
        // In front for the first time: nothing is asked and nothing is tried.
        turn(false, false); state(2 | 4 | 16, "not allowed yet");
        turn(true, false); Thread.sleep(50);
        is(m.asked == 0 && ear.tried.get() == 0, "no question without an add");
        turn(false, false);
        while (event(100) != null) { }
        // A watch is added: Android asks, once; nothing is called trouble while it does.
        turn(true, true); turn(true, true); until(() -> m.asked == 1, "asked");
        byte[] e = event(1000); is((e[1] & 112) == 0, "no trouble while asked");
        turn(true, true); Thread.sleep(50); is(m.asked == 1, "asked once");
        Wrist.answered(); state(2 | 4 | 16, "a no"); turn(true, true); Thread.sleep(50); is(m.asked == 1, "a no is an answer");
        c.given.add("connect"); c.given.add("advertise");
        turn(true, true); state(4 | 64, "none paired");
        is(ear.tried.get() == 0, "a headset is no watch");
        c.m.a.on = false; turn(true, true); state(4 | 32, "off");
        c.m.a.on = true; c.m.a.bonded.add(watch); turn(true, true); state(2 | 4, "paired, looked for and not there");
        watch.answers = true; state(1 | 2 | 4, "the link"); BluetoothSocket s = watch.last;
        is(watch.service.toString().equals("6f0b6c0e-3d0a-4f39-9a55-7c1f6a2f9e41"), "service"); is("01".equals(c.prefs.last), "the last one is kept");
        // Messages, whole, in their order, also in pieces.
        byte[] big = new byte[60000]; new Random(1).nextBytes(big);
        s.watch.write(frame(new byte[] {1, 2, 3})); byte[] f = frame(big); s.watch.write(f, 0, 7); s.watch.flush(); Thread.sleep(20); s.watch.write(f, 7, f.length - 7); s.watch.flush();
        e = event(1500); is(Arrays.equals(e, new byte[] {21, 1, 2, 3}), "first"); e = event(3000); is(e[0] == 21 && Arrays.equals(Arrays.copyOfRange(e, 1, e.length), big), "largest");
        byte[] mine = {9, 8, 7}; Wrist.ask(c, m, new byte[] {2}, mine); e = event(1500); is(Arrays.equals(e, new byte[] {22, 1}), "sent"); is(Arrays.equals(s.out.toByteArray(), frame(mine)), "as it was given");
        Wrist.ask(c, m, new byte[] {2}, new byte[60001]); is(Arrays.equals(event(1500), new byte[] {22, 0}), "too long");
        // A time; a later one takes its place.
        long t = System.nanoTime(); Wrist.ask(c, m, new byte[] {4}, ByteBuffer.allocate(8).putLong(40).array()); Wrist.ask(c, m, new byte[] {4}, ByteBuffer.allocate(8).putLong(120).array());
        e = event(1500); is(Arrays.equals(e, new byte[] {24}) && System.nanoTime() - t > 115_000_000L && event(200) == null, "one time");
        // The token goes out and off again.
        Wrist.ask(c, m, new byte[] {3}, new byte[15]); is(c.m.a.v.log.isEmpty(), "no half token");
        byte[] token = new byte[16]; for (int i = 0; i < 16; i++) token[i] = (byte) i;
        Wrist.ask(c, m, new byte[] {3}, token); is(c.m.a.v.log.equals(List.of("start 00010203-0405-0607-0809-0a0b0c0d0e0f")), "token");
        until(() -> c.m.a.v.log.size() == 2, "off again");
        // A length that is none of ours ends the link; the watch is looked for again.
        watch.answers = false; s.watch.write(new byte[] {0x7f, 0, 0, 0}); s.watch.flush(); state(2 | 4, "ended"); is(s.closed, "closed");
        Wrist.ask(c, m, new byte[] {2}, mine); is(Arrays.equals(event(1500), new byte[] {22, 0}), "nothing to send over");
        watch.answers = true; state(1 | 2 | 4, "again"); s = watch.last;
        // Another adding hears the same again.
        while (event(100) != null) { } turn(true, true); is(event(300) == null, "said once"); turn(true, false); while (event(100) != null) { } turn(true, true); state(1 | 2 | 4, "another adding");
        // Somebody asks, and the watch app is away: it is called, without the pauses, until its link is there; with a link, nobody is.
        List<String> air = c.m.a.v.log; air.clear(); call(true); is(air.isEmpty(), "nobody is called over a link");
        watch.answers = false; s.watch.close(); state(2 | 4, "away"); Thread.sleep(300);
        Main.plain = false; Wrist.ask(c, m, new byte[] {6, 2}, new byte[0]); is(air.isEmpty(), "opened by a notice or with something handed to it: nobody is called for the app's coming");
        Main.plain = true; Wrist.ask(c, m, new byte[] {6, 2}, new byte[0]); is(air.size() == 1, "opened for itself: called"); call(false); air.clear();
        call(true); is(air.equals(List.of("start 6f0b6c0e-3d0a-4f39-9a55-7c1f6a2f9e42")), "called");
        int before = watch.tried.get(); Thread.sleep(1100); is(watch.tried.get() - before >= 3, "looked for at once, and often: " + (watch.tried.get() - before));
        Wrist.ask(c, m, new byte[] {3}, token); is(air.size() == 2, "the near check beside it"); call(false); is(air.size() == 3 && air.get(2).equals("stop"), "no more"); call(false); is(air.size() == 3, "once");
        until(() -> air.size() == 4, "the near check is over"); air.clear(); call(true); watch.answers = true; state(1 | 2 | 4, "it came"); until(() -> air.contains("stop"), "off the air with its link"); s = watch.last;
        // Let go: the socket is closed, and nothing is tried any more.
        // Nobody waits for it: the tries grow rare. In front again, or while a watch is added, they begin anew.
        turn(true, false); while (event(100) != null) { } watch.answers = false; s.watch.close(); state(2 | 4, "away again"); before = watch.tried.get(); Thread.sleep(5600);
        is(watch.tried.get() - before <= 3, "rare when nobody asks: " + (watch.tried.get() - before)); before = watch.tried.get();
        turn(true, false); Thread.sleep(1300); is(watch.tried.get() - before == 2, "in front again: " + (watch.tried.get() - before)); before = watch.tried.get();
        turn(true, true); Thread.sleep(3400); is(watch.tried.get() - before >= 3, "while one is added: " + (watch.tried.get() - before));
        turn(true, false); watch.answers = true; while (true) { e = event(3000); is(e != null, "back"); if (e[0] == 20 && (e[1] & 1) == 1) break; } s = watch.last;
        is(c.prefs.addresses == 1, "its address is written once for all its links: " + c.prefs.addresses);
        // A message that nobody took, and a check that is on: both end with the link.
        while (event(100) != null) { } air.clear(); Wrist.ask(c, m, new byte[] {3}, token); s.watch.write(frame(new byte[] {5})); s.watch.flush(); Thread.sleep(1300);
        turn(false, false); is(air.size() == 2 && air.get(1).equals("stop"), "the near check ends with it"); state(2 | 4, "let go"); is(s.closed, "closed with the app"); int n = watch.tried.get(); Thread.sleep(1300); is(watch.tried.get() == n, "quiet"); is(m.asked == 1, "never asked again");
        // Closed with Back and opened again in one process, under the same number too: the new app hears how it stands, though it is as before, and its link is looked for.
        for (long next : new long[] {7, 8}) {
            turn(who, false, false, false, true); while (event(100) != null) { }
            who = next; turn(false, false); state(2 | 4, "opened again"); turn(true, false); state(1 | 2 | 4, "a link for the new app");
        }
        // A new one begins before the old one ends: it has its own link, nothing of the old one's, and keeps it.
        s = watch.last; s.watch.write(frame(new byte[] {6})); s.watch.flush(); Thread.sleep(200);
        Wrist.ask(c, m, new byte[] {2}, mine); Wrist.ask(c, m, new byte[] {4}, ByteBuffer.allocate(8).putLong(1).array()); Thread.sleep(200);     // and what it did not take yet
        who = 9; turn(true, false); is(s.closed, "the old one's link"); while (true) { e = event(1500); is(e != null && e[0] == 20, "only how it stands"); if ((e[1] & 1) == 1) break; }
        s = watch.last; turn(8, false, false, false, true); is(!s.closed && event(200) == null, "the old one ends later"); turn(false, false); is(s.closed, "its own");
        while (event(100) != null) { }
        // A message of the old one that is still on its way: the new one is not told that it arrived.
        turn(true, false); while (true) { e = event(1500); if (e[0] == 20 && (e[1] & 1) == 1) break; } s = watch.last; s.slow = true; Wrist.ask(c, m, new byte[] {2}, mine); Thread.sleep(150);
        turn(9, false, false, false, true); who = 10; turn(false, false); while ((e = event(900)) != null) is(e[0] == 20, "nothing of the old one's sending: " + e[0]);
        // The watch waits for another phone: the link is let go, and not looked for again until somebody asks here.
        watch.answers = true; turn(true, false); while (true) { e = event(1500); if (e[0] == 20 && (e[1] & 1) == 1) break; } s = watch.last;
        Wrist.ask(c, m, new byte[] {8}, new byte[0]); state(2 | 4, "let go for another"); is(s.closed, "closed"); before = watch.tried.get(); Thread.sleep(1400); is(watch.tried.get() == before, "left to the other");
        call(true); state(1 | 2 | 4, "an ask here has it at once"); turn(false, false); while (event(150) != null) { }
        // A phone that did not add the watch: asked once for as long as the vault has one, whatever it says, in a later app too; not while it is allowed.
        int q = m.asked; once(); Thread.sleep(50); is(m.asked == q, "allowed: no question");
        c.given.clear(); c.prefs.once = false; once(); once(); until(() -> m.asked == q + 1, "asked once"); turn(false, false); Thread.sleep(50);
        Wrist.answered(); Thread.sleep(50); once(); who = 11; turn(false, false); once(); Thread.sleep(80); is(m.asked == q + 1, "a no is an answer: " + (m.asked - q));
        m.can = false; c.prefs.once = false; once(); until(() -> m.asked == q + 2, "it could not be asked"); m.can = true; Thread.sleep(50); once(); until(() -> m.asked == q + 3, "then it is asked again");
        Wrist.answered(); c.given.add("connect"); c.given.add("advertise"); while (event(150) != null) { }
        is(event(50) == null, "nothing left"); is("01".equals(c.prefs.last), "still its watch");
        Place.own = true; c.prefs.once = true; turn(false, false, true); is("01".equals(c.prefs.last) && !c.prefs.once, "in the released app's place its watch stays"); Place.own = false;
        turn(false, false, true); is(c.prefs.last == null, "the vault has none: forgotten"); int k = c.prefs.writes; turn(false, false, true); is(c.prefs.writes == k, "once");
        // A page waits for a watch: each change is told, no watch is tried, and nothing is heard once it is over or the app behind.
        who = 12; c.m.a.bonded.remove(watch); turn(false, false); while (event(150) != null) { } int tries = watch.tried.get(), h = c.hear.size();
        look(11, true); is(c.hear.size() == h, "another app's page"); c.m.a.bonded.add(watch); c.tell("bond"); is(event(100) == null, "nobody waits"); c.m.a.bonded.remove(watch);
        look(who, true); look(who, true); is(c.hear.size() == 1, "heard once"); while (event(100) != null) { }
        c.m.a.bonded.add(watch); c.tell("bond"); state(2 | 4, "paired"); c.m.a.on = false; c.tell("switch"); state(4 | 32, "switched off"); c.m.a.on = true; c.tell("switch"); state(2 | 4, "and on");
        // Android's own connection to it, which is told as it comes and goes; a headset's is none of it, and a page that comes anew is told once.
        is(held == 0, "no connection"); int said = helds; ear.linked = true; c.tell("link"); while (event(150) != null) { } is(helds == said, "a headset"); ear.linked = false;
        watch.linked = true; c.tell("link"); while (event(150) != null) { } is(held == 1 && helds == said + 1, "connected"); c.tell("link"); while (event(150) != null) { } is(helds == said + 1, "told once");
        watch.linked = false; c.tell("no link"); while (event(150) != null) { } is(held == 0, "and gone"); watch.linked = true; look(who, false); look(who, true); while (event(150) != null) { } is(held == 1, "a page that comes is told"); said = helds;
        look(who, false); look(who, true); while (event(150) != null) { } is(held == 1 && helds == said + 1, "and the next one, of the same");
        look(who, false); held = -1; c.tell("no link"); while (event(150) != null) { } is(held == -1, "nobody looks"); watch.linked = false;
        look(who, false); is(c.hear.isEmpty(), "over"); c.given.remove("connect"); look(who, true); state(2 | 4 | 16, "in front again, and not allowed any more"); c.given.add("connect");
        turn(who, false, false, false, true); is(c.hear.isEmpty(), "the app ended"); is(watch.tried.get() == tries, "no watch was tried");
        System.out.println("wrist: " + checks + " checks, 0 wrong");
        System.exit(0);
    }
}''')
P
# WRIST_EDIT: a copy with a fault; `wrist.sh --broken`: each of these must be seen.
[ -z "${WRIST_EDIT:-}" ] || { cp "$d/s/com/vulti/blood/Wrist.java" "$d/was"; sed -i.was "$WRIST_EDIT" "$d/s/com/vulti/blood/Wrist.java"; rm "$d/s/com/vulti/blood/Wrist.java.was"; ! cmp -s "$d/was" "$d/s/com/vulti/blood/Wrist.java" || { echo "the fault is not in it" >&2; exit 3; }; }
find "$d/s" -name '*.java' > "$d/all"; mkdir "$d/c"
javac -nowarn -encoding UTF-8 -d "$d/c" @"$d/all"
java -ea -cp "$d/c" com.vulti.blood.WristTest
