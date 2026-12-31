package com.vulti.blood;

import android.content.Context;
import android.net.ConnectivityManager;
import android.net.LinkProperties;
import android.net.Network;
import android.net.NetworkCapabilities;
import android.net.nsd.NsdManager;
import android.net.nsd.NsdServiceInfo;
import android.os.Build;
import android.os.ParcelFileDescriptor;

import java.io.ByteArrayOutputStream;
import java.io.IOException;
import java.net.Inet6Address;
import java.net.InetAddress;
import java.nio.ByteBuffer;
import java.nio.charset.StandardCharsets;
import java.util.ArrayDeque;
import java.util.HashMap;
import java.util.List;
import java.util.Map;
import java.util.concurrent.CountDownLatch;
import java.util.concurrent.ExecutorService;
import java.util.concurrent.Executors;
import java.util.concurrent.TimeUnit;

/**
 * Other devices of this network, by Android's own service (NsdManager, as the app's NsdHubFinder, NsdAdvertiser and NsdAutoSync), for
 * Blood's `nearby.Nearby`: a handle for each announcement and each search, and its events until there are no more.
 */
final class Nearby {
    private static final byte UP = 1, FOUND = 2, LOST = 3, FAILED = 4;
    private static final HashMap<Long, Nearby> all = new HashMap<>();
    private static long last;
    // On Android 14+ a stale service must not consume the whole local
    // dial window before the intended peer can even start resolving.
    // Older resolveService implementations allow only one request.
    private static final int RESOLVERS = Build.VERSION.SDK_INT >= 34 ? 4 : 1;
    private static final ExecutorService resolver = Executors.newFixedThreadPool(RESOLVERS);

    private final NsdManager nsd;
    private final ArrayDeque<byte[]> events = new ArrayDeque<>();
    private NsdManager.RegistrationListener told;
    private NsdManager.DiscoveryListener seeks;
    private boolean over;
    // One byte is in it while there is an event, so that Blood sleeps until then. It lasts until `end`, on the thread that waits for it.
    private ParcelFileDescriptor[] bell;
    private boolean rung;
    // The latch identifies a particular lookup, even if the same name
    // disappears and is discovered again before Android calls us back.
    private final HashMap<String, CountDownLatch> pending = new HashMap<>();

    private Nearby(Context c) { nsd = c.getSystemService(NsdManager.class); }
    private static synchronized long keep(Nearby n) { all.put(++last, n); return last; }
    private static synchronized Nearby of(long h) { return all.get(h); }
    private synchronized void say(byte[] e) { if (!over && events.size() < 4096) { events.add(e); ring(); } }
    private void ring() {
        if (bell == null || rung) return;
        try { android.system.Os.write(bell[1].getFileDescriptor(), new byte[1], 0, 1); rung = true; } catch (Exception e) { /* it is asked once a minute */ }
    }
    /** The descriptor that can be read while there is an event; -1: none. */
    static byte[] bell(long h) {
        Nearby n = of(h);
        if (n == null) return null;
        synchronized (n) {
            if (n.bell == null && !n.over) try { n.bell = ParcelFileDescriptor.createPipe(); if (!n.events.isEmpty()) n.ring(); } catch (IOException e) { /* none */ }
            return ByteBuffer.allocate(4).putInt(n.bell == null ? -1 : n.bell[0].getFd()).array();
        }
    }
    private static byte[] event(byte what, String name) { byte[] n = name.getBytes(StandardCharsets.UTF_8); return ByteBuffer.allocate(1 + n.length).put(what).put(n).array(); }
    private void failed(int code) { say(ByteBuffer.allocate(5).put(FAILED).putInt(code).array()); }

    /** `txt`: the record as it is on the wire, `key=value` with the length of each before it. */
    static long announce(Context c, String name, String kind, int port, byte[] txt) {
        Nearby n = new Nearby(c);
        NsdServiceInfo i = new NsdServiceInfo();
        i.setServiceName(name);
        i.setServiceType(kind);
        i.setPort(port);
        for (int at = 0; at < txt.length; at += 1 + (txt[at] & 255)) {
            String[] kv = new String(txt, at + 1, txt[at] & 255, StandardCharsets.UTF_8).split("=", 2);
            if (!kv[0].isEmpty()) i.setAttribute(kv[0], kv.length > 1 ? kv[1] : null);
        }
        n.told = new NsdManager.RegistrationListener() {
            // The name is Android's, which gives another where someone had this one.
            @Override public void onServiceRegistered(NsdServiceInfo i) { n.say(event(UP, i.getServiceName())); }
            @Override public void onRegistrationFailed(NsdServiceInfo i, int code) { n.failed(code); }
            @Override public void onServiceUnregistered(NsdServiceInfo i) {}
            @Override public void onUnregistrationFailed(NsdServiceInfo i, int code) {}
        };
        n.nsd.registerService(i, NsdManager.PROTOCOL_DNS_SD, n.told);
        return keep(n);
    }

    static long look(Context c, String kind) {
        Nearby n = new Nearby(c);
        n.seeks = new NsdManager.DiscoveryListener() {
            @Override public void onDiscoveryStarted(String k) {}
            @Override public void onDiscoveryStopped(String k) {}
            @Override public void onStartDiscoveryFailed(String k, int code) { n.failed(code); }
            @Override public void onStopDiscoveryFailed(String k, int code) {}
            @Override public void onServiceFound(NsdServiceInfo i) { n.lookup(i); }
            @Override public void onServiceLost(NsdServiceInfo i) { n.lost(i.getServiceName()); }
        };
        n.nsd.discoverServices(kind, NsdManager.PROTOCOL_DNS_SD, n.seeks);
        return keep(n);
    }

    private synchronized void lookup(NsdServiceInfo s) {
        String name = s.getServiceName();
        if (over || pending.containsKey(name)) return;
        CountDownLatch done = new CountDownLatch(1);
        pending.put(name, done);
        resolver.execute(() -> resolve(s, name, done));
    }

    private synchronized void lost(String name) {
        CountDownLatch old = pending.remove(name);
        // Before API 34 Android cannot cancel resolution. Let its callback
        // finish before starting the next service on the serial executor.
        if (old != null && Build.VERSION.SDK_INT >= 34) old.countDown();
        say(event(LOST, name));
    }

    private synchronized void resolved(String name, CountDownLatch done, NsdServiceInfo i, List<InetAddress> at) {
        if (pending.remove(name, done) && !at.isEmpty()) found(i, at);
        done.countDown();
    }

    @SuppressWarnings("deprecation")
    private void resolve(NsdServiceInfo s, String name, CountDownLatch done) {
        synchronized (this) { if (pending.get(name) != done) return; }
        try {
            if (Build.VERSION.SDK_INT >= 34) {
                NsdManager.ServiceInfoCallback hears = new NsdManager.ServiceInfoCallback() {
                    @Override public void onServiceInfoCallbackRegistrationFailed(int code) { resolved(name, done, s, List.of()); }
                    @Override public void onServiceUpdated(NsdServiceInfo i) { if (!i.getHostAddresses().isEmpty()) resolved(name, done, i, i.getHostAddresses()); }
                    @Override public void onServiceLost() { resolved(name, done, s, List.of()); }
                    @Override public void onServiceInfoCallbackUnregistered() {}
                };
                nsd.registerServiceInfoCallback(s, Runnable::run, hears);
                try { done.await(5, TimeUnit.SECONDS); }
                finally { nsd.unregisterServiceInfoCallback(hears); }
            } else {
                nsd.resolveService(s, new NsdManager.ResolveListener() {
                    @Override public void onResolveFailed(NsdServiceInfo i, int code) { resolved(name, done, i, List.of()); }
                    @Override public void onServiceResolved(NsdServiceInfo i) { resolved(name, done, i, i.getHost() == null ? List.of() : List.of(i.getHost())); }
                });
                done.await(5, TimeUnit.SECONDS);
            }
        } catch (InterruptedException e) {
            Thread.currentThread().interrupt();
        } catch (RuntimeException e) { /* it is found again */ }
        finally { synchronized (this) { pending.remove(name, done); } }
    }

    /** The name and the record with their lengths, then each address: 4 or 6, the port, the scope, its bytes. IPv4 first. */
    private void found(NsdServiceInfo i, List<InetAddress> at) {
        byte[] name = i.getServiceName().getBytes(StandardCharsets.UTF_8);
        ByteArrayOutputStream txt = new ByteArrayOutputStream();
        for (Map.Entry<String, byte[]> e : i.getAttributes().entrySet()) {
            byte[] k = e.getKey().getBytes(StandardCharsets.UTF_8), v = e.getValue();
            int len = k.length + (v == null ? 0 : 1 + v.length);
            if (len > 255) continue;
            txt.write(len);
            txt.write(k, 0, k.length);
            if (v != null) { txt.write('='); txt.write(v, 0, v.length); }
        }
        ByteBuffer out = ByteBuffer.allocate(5 + name.length + txt.size() + 23 * at.size());
        out.put(FOUND).putShort((short) name.length).put(name).putShort((short) txt.size()).put(txt.toByteArray());
        for (int six = 0; six < 2; six++) for (InetAddress a : at) {
            if ((a instanceof Inet6Address) != (six == 1)) continue;
            out.put((byte) (six == 1 ? 6 : 4)).putShort((short) i.getPort()).putInt(a instanceof Inet6Address x ? x.getScopeId() : 0).put(a.getAddress());
        }
        out.flip();
        byte[] e = new byte[out.remaining()];
        out.get(e);
        say(e);
    }

    static byte[] next(long h) { Nearby n = of(h); if (n == null) return null; synchronized (n) { return n.taken(); } }
    private byte[] taken() {
        byte[] e = events.poll();
        if (events.isEmpty() && rung) try { android.system.Os.read(bell[0].getFileDescriptor(), new byte[1], 0, 1); rung = false; } catch (Exception x) { /* it rings on: nothing is missed */ }
        return e;
    }

    static void end(long h) {
        Nearby n;
        synchronized (Nearby.class) { n = all.remove(h); }
        if (n == null) return;
        synchronized (n) {
            n.over = true;
            if (Build.VERSION.SDK_INT >= 34) for (CountDownLatch done : n.pending.values()) done.countDown();
            n.pending.clear();
            if (n.bell != null) for (ParcelFileDescriptor f : n.bell) try { f.close(); } catch (IOException e) { /* gone is gone */ }
            n.bell = null;
        }
        try { if (n.told != null) n.nsd.unregisterService(n.told); if (n.seeks != null) n.nsd.stopServiceDiscovery(n.seeks); } catch (IllegalArgumentException e) { /* it never began */ }
    }

    // Android owns the pipe. Blood borrows the reader until Road.close
    // returns. A separate serial protects a replacement reusing the fd.
    private static final Map<Long, Changes> listeners = new HashMap<>();
    private static long serial;

    private static final class Changes extends ConnectivityManager.NetworkCallback {
        final ConnectivityManager manager;
        final ParcelFileDescriptor reader;
        final java.io.OutputStream out;
        private final java.util.concurrent.atomic.AtomicBoolean finished = new java.util.concurrent.atomic.AtomicBoolean();

        Changes(ConnectivityManager manager, ParcelFileDescriptor[] pipe) {
            this.manager = manager;
            reader = pipe[0];
            out = new ParcelFileDescriptor.AutoCloseOutputStream(pipe[1]);
        }
        private void finish() {
            if (!finished.compareAndSet(false, true)) return;
            try { manager.unregisterNetworkCallback(this); } catch (RuntimeException ignored) {}
            try { out.close(); } catch (IOException ignored) {}
        }
        void close() {
            // A callback can be blocked in a full pipe. Close the reader
            // first and never hold the registry lock while unregistering.
            try { reader.close(); } catch (IOException ignored) {}
            finish();
        }
        private void say() {
            if (finished.get()) return;
            try { out.write(1); } catch (IOException e) { finish(); }
        }
        @Override public void onAvailable(Network n) { say(); }
        @Override public void onLost(Network n) { say(); }
        @Override public void onLinkPropertiesChanged(Network n, LinkProperties p) { say(); }
    }

    static byte[] changes(Context c, byte[] request) throws IOException {
        if (request.length == 12) {
            ByteBuffer in = ByteBuffer.wrap(request);
            int fd = in.getInt();
            long ticket = in.getLong();
            Changes old;
            synchronized (listeners) {
                old = listeners.get(ticket);
                if (old == null || old.reader.getFd() != fd) return null;
                listeners.remove(ticket);
            }
            old.close();
            return new byte[0];
        }
        if (request.length != 0) return null;
        ConnectivityManager manager = c.getSystemService(ConnectivityManager.class);
        if (manager == null) return null;
        Changes next = new Changes(manager, ParcelFileDescriptor.createPipe());
        try {
            manager.registerDefaultNetworkCallback(next);
            synchronized (listeners) {
                long ticket = ++serial;
                byte[] answer = ByteBuffer.allocate(12).putInt(next.reader.getFd()).putLong(ticket).array();
                listeners.put(ticket, next);
                return answer;
            }
        } catch (RuntimeException e) {
            next.close();
            throw e;
        }
    }
}
