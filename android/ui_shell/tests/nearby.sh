#!/bin/sh
# Simulate Android callbacks only, with no discovery or live network.
set -eu
here=$(cd "$(dirname "$0")" && pwd)
src=$here/../java/com/vulti/blood/Nearby.java
d=$(mktemp -d "${1:-${TMPDIR:-/tmp}}/nearby.XXXXXXXX")
trap 'rm -rf "$d"' EXIT
cd "$d"
sed -n '/^import java\./p; /^final class Nearby {/,/Android owns the pipe/ { /Android owns the pipe/!p; }' "$src" > Test.java
cat >>Test.java <<'JAVA'
    static void drained() throws Exception {
        CountDownLatch barrier = new CountDownLatch(RESOLVERS);
        for (int i = 0; i < RESOLVERS; ++i) resolver.execute(() -> {
            barrier.countDown();
            try { barrier.await(10, TimeUnit.SECONDS); }
            catch (InterruptedException e) { Thread.currentThread().interrupt(); }
        });
        assert barrier.await(10, TimeUnit.SECONDS);
    }
    static void stop() { resolver.shutdownNow(); }
}
class Build { static class VERSION { static int SDK_INT; } }
class Context {
    final NsdManager nsd = new NsdManager();
    NsdManager getSystemService(Class<NsdManager> c) { return nsd; }
}
class NsdServiceInfo {
    String name = "test";
    void setServiceName(String s) { name = s; }
    String getServiceName() { return name; }
    void setServiceType(String s) {}
    void setPort(int p) {}
    void setAttribute(String k, String v) {}
    Map<String, byte[]> getAttributes() { return Map.of(); }
    int getPort() { return 4321; }
    InetAddress getHost() { return InetAddress.getLoopbackAddress(); }
    List<InetAddress> getHostAddresses() { return List.of(getHost()); }
}
class NsdManager {
    static int PROTOCOL_DNS_SD = 1;
    interface RegistrationListener {
        void onServiceRegistered(NsdServiceInfo i);
        void onRegistrationFailed(NsdServiceInfo i, int code);
        void onServiceUnregistered(NsdServiceInfo i);
        void onUnregistrationFailed(NsdServiceInfo i, int code);
    }
    interface DiscoveryListener {
        void onDiscoveryStarted(String k);
        void onDiscoveryStopped(String k);
        void onStartDiscoveryFailed(String k, int code);
        void onStopDiscoveryFailed(String k, int code);
        void onServiceFound(NsdServiceInfo i);
        void onServiceLost(NsdServiceInfo i);
    }
    interface ServiceInfoCallback {
        void onServiceInfoCallbackRegistrationFailed(int code);
        void onServiceUpdated(NsdServiceInfo i);
        void onServiceLost();
        void onServiceInfoCallbackUnregistered();
    }
    interface ResolveListener {
        void onResolveFailed(NsdServiceInfo i, int code);
        void onServiceResolved(NsdServiceInfo i);
    }
    DiscoveryListener listener;
    final java.util.concurrent.LinkedBlockingQueue<Object> calls = new java.util.concurrent.LinkedBlockingQueue<>();
    java.util.concurrent.atomic.AtomicInteger removed = new java.util.concurrent.atomic.AtomicInteger();
    void registerService(NsdServiceInfo s, int p, RegistrationListener l) {}
    void unregisterService(RegistrationListener l) {}
    void discoverServices(String k, int p, DiscoveryListener l) { listener = l; }
    void stopServiceDiscovery(DiscoveryListener l) {}
    void registerServiceInfoCallback(NsdServiceInfo s, java.util.concurrent.Executor executor, ServiceInfoCallback l) { calls.add(l); }
    void unregisterServiceInfoCallback(ServiceInfoCallback l) { removed.incrementAndGet(); }
    void resolveService(NsdServiceInfo s, ResolveListener l) { calls.add(l); }
    Object take() throws Exception {
        Object call = calls.poll(10, TimeUnit.SECONDS);
        assert call != null;
        return call;
    }
}
class Test {
    static void success(Object call, NsdServiceInfo i) {
        if (call instanceof NsdManager.ServiceInfoCallback c) c.onServiceUpdated(i);
        else ((NsdManager.ResolveListener) call).onServiceResolved(i);
    }
    static void run(int api) throws Exception {
        Build.VERSION.SDK_INT = api;
        Context context = new Context();
        NsdManager n = context.nsd;
        long h = Nearby.look(context, "_test._tcp");
        NsdServiceInfo i = new NsdServiceInfo();
        if (api >= 34) {
            NsdServiceInfo stale = new NsdServiceInfo();
            stale.name = "stale";
            n.listener.onServiceFound(stale);
            Object first = n.take();
            n.listener.onServiceFound(i);
            Object second = n.calls.poll(2, TimeUnit.SECONDS);
            assert second != null;
            success(second, i);
            assert Nearby.next(h)[0] == 2;
            ((NsdManager.ServiceInfoCallback) first).onServiceLost();
            Nearby.drained();
            assert n.removed.get() == 2;
            n.removed.set(0);
        }
        n.listener.onServiceFound(i);
        Object old = n.take();
        n.listener.onServiceLost(i);
        assert Nearby.next(h)[0] == 3;
        n.listener.onServiceFound(i);
        success(old, i);
        Object current = n.take();
        success(old, i);
        assert Nearby.next(h) == null;
        n.listener.onServiceFound(i);
        success(current, i);
        success(current, i);
        Nearby.drained();
        assert n.calls.isEmpty();
        assert Nearby.next(h)[0] == 2 && Nearby.next(h) == null;
        n.listener.onServiceFound(i);
        Object failed = n.take();
        if (failed instanceof NsdManager.ServiceInfoCallback c) c.onServiceLost();
        else ((NsdManager.ResolveListener) failed).onResolveFailed(i, 1);
        success(failed, i);
        Nearby.drained();
        assert Nearby.next(h) == null;
        n.listener.onServiceFound(i);
        Object timedOut = n.take();
        Nearby.drained();
        success(timedOut, i);
        assert Nearby.next(h) == null;
        n.listener.onServiceFound(i);
        Object late = n.take();
        Nearby.end(h);
        n.listener.onServiceFound(i);
        success(late, i);
        Nearby.drained();
        assert Nearby.next(h) == null && n.calls.isEmpty();
        assert n.removed.get() == (api >= 34 ? 5 : 0);
    }
    public static void main(String[] args) throws Exception {
        try {
            run(Integer.parseInt(args[0]));
            System.out.println("Android discovery loss, replacement, failure, timeout, duplicates and stop passed on API " + args[0]);
        } finally { Nearby.stop(); }
    }
}
JAVA
java -XX:ActiveProcessorCount=1 -m jdk.compiler/com.sun.tools.javac.Main Test.java
java -ea Test 31
java -ea Test 34
