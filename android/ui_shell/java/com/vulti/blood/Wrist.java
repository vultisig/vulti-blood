package com.vulti.blood;

import android.Manifest;
import android.annotation.SuppressLint;
import android.bluetooth.BluetoothAdapter;
import android.bluetooth.BluetoothClass;
import android.bluetooth.BluetoothDevice;
import android.bluetooth.BluetoothManager;
import android.bluetooth.BluetoothProfile;
import android.bluetooth.BluetoothSocket;
import android.bluetooth.le.AdvertiseCallback;
import android.bluetooth.le.AdvertiseData;
import android.bluetooth.le.AdvertiseSettings;
import android.bluetooth.le.BluetoothLeAdvertiser;
import android.content.BroadcastReceiver;
import android.content.Context;
import android.content.Intent;
import android.content.IntentFilter;
import android.content.SharedPreferences;
import android.content.pm.ApplicationInfo;
import android.content.pm.PackageManager;
import android.os.Handler;
import android.os.Looper;
import android.os.ParcelUuid;
import android.provider.Settings;

import java.io.Closeable;
import java.io.DataInputStream;
import java.io.IOException;
import java.nio.ByteBuffer;
import java.nio.charset.StandardCharsets;
import java.util.ArrayDeque;
import java.util.ArrayList;
import java.util.Arrays;
import java.util.List;
import java.util.Set;
import java.util.UUID;

/**
 * The link to the watch app on a watch that the system has paired, and this phone's radio for the nearby check, as BluetoothLink.kt (the phone's half)
 * and DeviceRadio.kt of the released app 26.9 have them, with their times: a Bluetooth socket, no Google Play services. What goes over it is sealed by
 * Blood (blood/watch_phone), so it is trusted with delivery alone; that a message arrives says nothing about being near.
 *
 * Blood asks by {@link Phone#ask} on its own thread (`turn`, `say`, `advertise`, `wait`) and takes what came by `next`, after {@link Phone#WRIST} was told to
 * the view: nothing here calls Blood. core/watch_host.blood has the numbers of the events.
 */
final class Wrist {
    // watch_host.blood
    private static final int STATE = 20, HEARD = 21, SENT = 22, TIME = 24, HOLDS = 29;
    private static final int REACHABLE = 1, PAIRED = 2, INSTALLED = 4, CONNECTING = 8, NOT_ALLOWED = 16, OFF = 32, NONE = 64;
    /** Vulti's service on the watch, and the largest message of the link. */
    private static final UUID SERVICE = UUID.fromString("6f0b6c0e-3d0a-4f39-9a55-7c1f6a2f9e41");
    /** "This phone asks": an advertisement that only wakes the watch app, when it is closed. Nothing of the vault or the phone is in it, and whoever hears it
     *  is not listened to: the phone connects to its own paired watch, as always. */
    private static final UUID CALLING = UUID.fromString("6f0b6c0e-3d0a-4f39-9a55-7c1f6a2f9e42");
    private static final long CALL_MS = 20_000;
    private static final int MOST = 60_000;
    /** More than this unread is no watch of ours. */
    private static final int WAITING = 512;
    /** `NearCheck.LIMIT_MS` and half a second. */
    private static final long NEAR_MS = 2_700;
    private static final String LAST = "last", ONCE_ASKED = "asked";
    static final int ASKED = 3;     // of Main.requestPermissions

    private static final Handler main = new Handler(Looper.getMainLooper());
    private static Wrist one;
    private final Context app;
    private final BluetoothManager manager;

    // All of it under `this`.
    private final ArrayDeque<byte[]> events = new ArrayDeque<>();
    private boolean on, tried, adding, asking, asked;
    /** The run of `on` that counts: an older one's threads stop. */
    private int run;
    private BluetoothSocket socket, trying;
    private long waits;
    private byte[] said;
    /** What a page that looks was told of Android's own connection to the watch, or null. */
    private Boolean holds;
    /** The app that is told: its number in Blood, 0 for none. This link outlives it: Back ends the app and not the process. */
    private long owner;
    /** What is on the air: the nearby check's token, and the call; one of each. */
    private final AdvertiseCallback[] air = new AdvertiseCallback[2];
    /** The watch is called until then: it is looked for without the pauses. */
    private long calls;
    /** How often it was looked for in vain since somebody last did something: the pauses grow with it. Each try wakes the watch's Bluetooth. */
    private int vain;
    /** The link that is up was let go for another phone. */
    private boolean let;
    /** Hears of a pairing and of Bluetooth's switch while a page waits for a watch; else null. */
    private BroadcastReceiver looks;

    private Wrist(Context c) { app = c; manager = c.getSystemService(BluetoothManager.class); }

    /** The link, or null on a phone with no Bluetooth: then nothing about a watch is offered. */
    private static synchronized Wrist of(Context c) {
        if (one == null && c.getPackageManager().hasSystemFeature(PackageManager.FEATURE_BLUETOOTH)) one = new Wrist(c);
        return one;
    }

    // ------------------------------------------------------------------ Blood asks

    static final byte TURN = 1, SAY = 2, ADVERTISE = 3, WAIT = 4, NEXT = 5, CALL = 6, ONCE = 7, LET_GO = 8, NOTE = 9, LOOK = 10;
    static byte[] ask(Context c, Main m, byte[] a, byte[] b) {
        Wrist w = of(c);
        if (w == null || a.length == 0) return null;
        switch (a[0]) {
            // Look for the watch app or let it go; whether a watch is being added: then Android's question is asked, once.
            case TURN:
                if (!w.meant(ByteBuffer.wrap(b).getLong(), a[4] == 1)) return new byte[0];
                w.turn(a[1] == 1, a[2] == 1, m); if (a[3] == 1) w.forget(); return new byte[0];
            case SAY: w.say(b.clone()); return new byte[0];
            case ADVERTISE: if (b.length == 16) { ByteBuffer t = ByteBuffer.wrap(b); w.advertise(0, new UUID(t.getLong(), t.getLong()), NEAR_MS); } return new byte[0];
            case WAIT: w.later(ByteBuffer.wrap(b).getLong()); return new byte[0];
            // The vault has a watch that another phone added: this one asks for it once, ever.
            case ONCE: w.once(m); return new byte[0];
            // Somebody asks on this phone: the watch is called for 20 s, or no more.
            // 2: the app came to the front, and nobody asks yet.
            case CALL: if (a[1] != 2 || Main.plain) w.call(a[1] != 0); return new byte[0];
            // The watch waits for another phone's ask.
            case LET_GO: w.letGo(); return new byte[0];
            // A page waits for a watch to be paired or allowed, in front.
            case LOOK: w.look(a[1] == 1, ByteBuffer.wrap(b).getLong()); return new byte[0];
            // Two moments of an unlock, for their times alone: no name, no vault.
            case NOTE: android.util.Log.i("Vulti", a[1] == 1 ? "watch: pressed" : "watch: answered"); return new byte[0];
            case NEXT: synchronized (w) { return w.events.poll(); }
            default: return null;
        }
    }

    /** Whether this is for the app that is there. A new one has heard nothing yet, and nothing of the one before is for it; that one may end later than it begins. */
    private boolean meant(long who, boolean ends) {
        if (ends) {
            synchronized (this) { if (owner != who) return false; owner = 0; }
            looked();
            return true;
        }
        synchronized (this) {
            if (owner == who) return true;
            owner = who;
            on = false;
            run++;
            waits++;
            said = null;
            adding = asked = asking = false;
            vain = 0;
        }
        looked();
        drop();
        synchronized (this) { events.clear(); }
        return true;
    }

    private void put(int what, byte[] bytes) { put(what, bytes, 0); }
    /** `who`: for that app alone, or 0. What was under way as another one began is not for that. */
    private void put(int what, byte[] bytes, long who) {
        byte[] e = new byte[1 + bytes.length];
        e[0] = (byte) what;
        System.arraycopy(bytes, 0, e, 1, bytes.length);
        synchronized (this) { if (who != 0 && who != owner) return; events.add(e); }
        Phone.tell(Phone.WRIST);
    }

    private void later(long ms) {
        long mine;
        synchronized (this) { mine = ++waits; }
        main.postDelayed(() -> { synchronized (this) { if (waits != mine) return; } put(TIME, new byte[0]); }, ms);
    }

    // ------------------------------------------------------------------ how it stands

    private boolean may(String permission) { return app.checkSelfPermission(permission) == PackageManager.PERMISSION_GRANTED; }
    /** Android has given the app "Nearby devices": without it no paired device can be seen. */
    private boolean allowed() { return may(Manifest.permission.BLUETOOTH_CONNECT); }
    private BluetoothAdapter adapter() { BluetoothAdapter a = manager == null ? null : manager.getAdapter(); return a != null && a.isEnabled() ? a : null; }
    private SharedPreferences prefs() { return app.getSharedPreferences("watch-link", Context.MODE_PRIVATE); }

    /** The paired watches, the one that answered last first. */
    @SuppressLint("MissingPermission")
    private List<BluetoothDevice> watches() {
        ArrayList<BluetoothDevice> all = new ArrayList<>();
        BluetoothAdapter a = adapter();
        if (a == null || !allowed()) return all;
        String last = prefs().getString(LAST, null);
        try {
            Set<BluetoothDevice> bonded = a.getBondedDevices();
            if (bonded != null) for (BluetoothDevice d : bonded) {
                if (d.getAddress().equals(last)) all.add(0, d); else if (isWatch(d)) all.add(d);
            }
        } catch (RuntimeException e) { all.clear(); }
        return all;
    }
    /** By its class; a debug build takes any paired device, for two emulators. */
    @SuppressLint("MissingPermission")
    private boolean isWatch(BluetoothDevice d) {
        if ((app.getApplicationInfo().flags & ApplicationInfo.FLAG_DEBUGGABLE) != 0) return true;
        BluetoothClass c = d.getBluetoothClass();
        int major = c == null ? -1 : c.getMajorDeviceClass();
        return major == BluetoothClass.Device.Major.WEARABLE || major == BluetoothClass.Device.Major.UNCATEGORIZED;
    }

    /** To Blood, when it is another: `[bits, name...]`. */
    private void state() {
        boolean may = allowed(), lit = adapter() != null, there = !watches().isEmpty();
        String called = Settings.Global.getString(app.getContentResolver(), Settings.Global.DEVICE_NAME);
        byte[] name = (called == null || called.isBlank() ? android.os.Build.MODEL : called).getBytes(StandardCharsets.UTF_8);
        byte[] now = new byte[1 + name.length];
        System.arraycopy(name, 0, now, 1, name.length);
        synchronized (this) {
            // A watch is paired; or, until Android lets the app see that, one may be. Why none can be reached is not said while the person is being asked.
            int bits = INSTALLED | (!may || there ? PAIRED : 0) | (socket != null ? REACHABLE : 0) | (on && socket == null && !tried ? CONNECTING : 0);
            if (!asking) bits |= !may ? NOT_ALLOWED : !lit ? OFF : !there ? NONE : 0;
            now[0] = (byte) bits;
            if (Arrays.equals(now, said)) return;
            said = now;
            // Under the lock: two threads come here, and the later word must be the last one in the queue too. Else the app takes a link that is up for none.
            put(STATE, now);
        }
    }

    /**
     * Whether Android itself holds a connection to a paired watch now, for the page that looks: a radio link to that device is up (ACL, of either kind), whoever opened it,
     * which for a watch is as a rule the maker's own app. It is no word about Vulti there. `BluetoothDevice.isConnected` says it for both kinds and is no part of the public
     * SDK; where Android refuses it, the public list of low-energy connections is asked, which does not know a watch that is connected by classic Bluetooth alone. So an
     * unknown one is "not connected", never the other way round. Read as the page comes and at Android's own events; nothing is looked for on the air.
     */
    @SuppressLint("MissingPermission")
    private void held() {
        synchronized (this) { if (looks == null) return; }
        boolean up = false;
        for (BluetoothDevice d : watches()) {
            try { up |= Boolean.TRUE.equals(BluetoothDevice.class.getMethod("isConnected").invoke(d)); }
            catch (ReflectiveOperationException | RuntimeException e) {
                try { up |= manager.getConnectedDevices(BluetoothProfile.GATT).contains(d); } catch (RuntimeException x) { /* not known */ }
            }
        }
        synchronized (this) {
            if (looks == null || holds != null && holds == up) return;
            holds = up;
            put(HOLDS, new byte[] {(byte) (up ? 1 : 0)});
        }
    }
    private void stands() { state(); held(); }

    /** How it stands, now and at each change that Android tells of. A permission changes in its Settings alone, and then the app comes to the front again: this is asked anew. */
    private void look(boolean on, long who) {
        if (!on) { looked(); return; }
        synchronized (this) {
            if (owner != who) return;
            if (looks == null) {
                IntentFilter f = new IntentFilter(BluetoothAdapter.ACTION_STATE_CHANGED);
                f.addAction(BluetoothDevice.ACTION_BOND_STATE_CHANGED);
                f.addAction(BluetoothDevice.ACTION_CLASS_CHANGED);
                f.addAction(BluetoothDevice.ACTION_ACL_CONNECTED);
                f.addAction(BluetoothDevice.ACTION_ACL_DISCONNECTED);
                BroadcastReceiver r = new BroadcastReceiver() {
                    @Override public void onReceive(Context c, Intent i) { new Thread(Wrist.this::stands, "vulti-bluetooth-state").start(); }
                };
                // The system's own words alone: no other app can send them.
                app.registerReceiver(r, f);
                looks = r;
                holds = null;
            }
        }
        stands();
    }
    private void looked() {
        BroadcastReceiver was;
        synchronized (this) { was = looks; looks = null; }
        if (was != null) app.unregisterReceiver(was);
    }

    private void turn(boolean want, boolean adds, Main m) {
        boolean ask, ends = false;
        int mine = 0;
        synchronized (this) {
            if (!adds && adding) asked = asking = false;
            ask = adds && !asked && !asking && m != null && (!allowed() || !may(Manifest.permission.BLUETOOTH_ADVERTISE));
            if (ask) { asked = true; asking = true; }
            // A new adding hears how it stands, though it is as before.
            if (adds && !adding) said = null;
            if (adds != adding || want) { vain = 0; notifyAll(); }
            adding = adds;
            if (want != on) {
                on = want;
                tried = false;
                mine = ++run;
                ends = !want;
            }
        }
        if (ask) question(m);
        if (ends) drop();
        else if (mine != 0) { int r = mine; new Thread(() -> seek(r), "vulti-bluetooth").start(); }
        state();
    }
    private void noted() { if (!prefs().getBoolean(ONCE_ASKED, false)) prefs().edit().putBoolean(ONCE_ASKED, true).apply(); }
    private void once(Main m) {
        synchronized (this) { if (m == null || asking || allowed() || prefs().getBoolean(ONCE_ASKED, false)) return; asking = true; }
        question(m);
    }
    private void question(Main m) { main.post(() -> { if (m.askNearby()) noted(); else answered(); }); }
    /** What the person said to Android's question, whatever it is: the add goes on, or says why it cannot. */
    static void answered() {
        Wrist w;
        synchronized (Wrist.class) { w = one; }
        if (w == null) return;
        synchronized (w) { w.asking = false; w.tried = false; w.notifyAll(); }
        new Thread(w::state, "vulti-bluetooth-state").start();
    }

    // ------------------------------------------------------------------ the link

    private synchronized boolean going(int mine) { return on && run == mine; }
    private synchronized void pause(int mine, long ms) { try { if (on && run == mine) wait(ms); } catch (InterruptedException e) { Thread.currentThread().interrupt(); } }
    private static void close(Closeable c) { if (c != null) try { c.close(); } catch (IOException e) { /* gone is gone */ } }

    /** The vault has no watch any more: nothing of it stays. In the released app's place its address does: that app's other vault may have one. */
    private void forget() {
        if (Place.released(app)) { if (prefs().contains(ONCE_ASKED)) prefs().edit().remove(ONCE_ASKED).apply(); return; }
        if (prefs().contains(LAST) || prefs().contains(ONCE_ASKED)) prefs().edit().clear().apply();
    }

    private void letGo() {
        BluetoothSocket s;
        synchronized (this) { s = socket; let = s != null; }
        close(s);     // the reader sees the end and tells it
    }
    private void drop() {
        BluetoothSocket a, b;
        // What came of a link that is let go is for nobody. That a message arrived or did not is still told: the engine gives no other before.
        synchronized (this) { events.removeIf(e -> e[0] == HEARD); a = socket; b = trying; socket = null; trying = null; notifyAll(); }
        close(a);
        close(b);
        call(false);
        quiet(0, null);
    }

    /** How long until the next try (ms). While somebody asks, at once; while a watch is added somebody is opening its app (26.9's times); else nobody waits
     *  for it, and an ask tries anew: 1, 4, 16, 64 s, then every 5 minutes. */
    private synchronized long rest(long since) {
        if (called()) return 250;
        if (adding) return since < 60_000_000_000L ? 1_000 : 5_000;
        return Math.min(1_000L << Math.min(2 * vain++, 20), 300_000);
    }
    @SuppressLint("MissingPermission")
    private void seek(int mine) {
        long began = System.nanoTime();
        while (going(mine)) {
            for (BluetoothDevice d : watches()) {
                if (!going(mine)) return;
                BluetoothSocket s;
                try { s = d.createRfcommSocketToServiceRecord(SERVICE); } catch (IOException | RuntimeException e) { continue; }
                synchronized (this) { if (on && run == mine) trying = s; else { close(s); return; } }
                boolean up;
                try { s.connect(); up = true; } catch (IOException | RuntimeException e) { up = false; }
                synchronized (this) { if (trying == s) trying = null; }
                if (!up) { close(s); continue; }
                // Written when it is another one alone: the file's time would say when this phone last talked with its watch.
                if (!d.getAddress().equals(prefs().getString(LAST, null))) prefs().edit().putString(LAST, d.getAddress()).apply();
                serve(s, mine);
                synchronized (this) { vain = let ? 3 : 0; let = false; }
            }
            boolean first;
            synchronized (this) { first = !tried; if (!asking) tried = true; }
            if (first) state();
            pause(mine, rest(System.nanoTime() - began));
        }
    }

    /** Reads `s` until it ends. Each message is its length, 4 bytes, big-endian, and its bytes. */
    private void serve(BluetoothSocket s, int mine) {
        synchronized (this) { if (!on || run != mine) { close(s); return; } socket = s; }
        call(false);     // it is here
        state();
        try (DataInputStream in = new DataInputStream(s.getInputStream())) {
            while (true) {
                int n = in.readInt();
                if (n < 1 || n > MOST) break;
                byte[] m = new byte[n];
                in.readFully(m);
                // Looked at and put down under one lock: nothing of a link that was let go comes after it.
                synchronized (this) { if (socket != s || events.size() > WAITING) break; put(HEARD, m); }
            }
        } catch (IOException | RuntimeException e) { /* it ended */ }
        boolean was;
        synchronized (this) { was = socket == s; if (was) socket = null; }
        close(s);
        if (was) state();
    }

    /** One at a time: Blood gives the next one after the answer to this. */
    private void say(byte[] message) {
        BluetoothSocket s;
        long who;
        synchronized (this) { s = socket; who = owner; }
        if (s == null || message.length == 0 || message.length > MOST) { put(SENT, new byte[] {0}); return; }
        new Thread(() -> {
            byte[] all = ByteBuffer.allocate(4 + message.length).putInt(message.length).put(message).array();
            boolean ok;
            try { s.getOutputStream().write(all); s.getOutputStream().flush(); ok = true; }
            catch (IOException | RuntimeException e) { ok = false; close(s); }     // the reader sees the end and tells the rest
            put(SENT, new byte[] {(byte) (ok ? 1 : 0)}, who);
        }, "vulti-bluetooth-send").start();
    }

    // ------------------------------------------------------------------ the radio

    private synchronized boolean called() { return calls != 0 && System.nanoTime() - calls < 0; }
    private void call(boolean on) {
        synchronized (this) {
            if (!on && calls == 0) return;
            // Its link is there: nobody has to be woken.
            if (on && socket != null) return;
            calls = on ? System.nanoTime() + CALL_MS * 1_000_000 : 0;
            notifyAll();
        }
        if (on) advertise(1, CALLING, CALL_MS); else quiet(1, null);
    }

    /** `id` as the one service of an advertisement, with no connection, no name and no data, for `ms`. A later one of its kind takes its place. */
    @SuppressLint("MissingPermission")
    private void advertise(int kind, UUID id, long ms) {
        BluetoothAdapter a = adapter();
        BluetoothLeAdvertiser v = a == null || !may(Manifest.permission.BLUETOOTH_ADVERTISE) ? null : a.getBluetoothLeAdvertiser();
        if (v == null) return;
        quiet(kind, null);
        AdvertiseCallback mine = new AdvertiseCallback() {};
        synchronized (this) { air[kind] = mine; }
        try {
            v.startAdvertising(new AdvertiseSettings.Builder().setAdvertiseMode(AdvertiseSettings.ADVERTISE_MODE_LOW_LATENCY)
                    .setTxPowerLevel(AdvertiseSettings.ADVERTISE_TX_POWER_MEDIUM).setConnectable(false).build(),
                    new AdvertiseData.Builder().addServiceUuid(new ParcelUuid(id)).setIncludeDeviceName(false).build(), mine);
        } catch (RuntimeException e) { return; }
        main.postDelayed(() -> quiet(kind, mine), ms);
    }
    /** Off the air: `only` that one, or whichever it is. */
    @SuppressLint("MissingPermission")
    private void quiet(int kind, AdvertiseCallback only) {
        AdvertiseCallback was;
        synchronized (this) { was = air[kind]; if (was == null || only != null && was != only) return; air[kind] = null; }
        BluetoothAdapter a = adapter();
        BluetoothLeAdvertiser v = a == null ? null : a.getBluetoothLeAdvertiser();
        if (v != null) try { v.stopAdvertising(was); } catch (RuntimeException e) { /* Bluetooth was turned off */ }
    }
}
