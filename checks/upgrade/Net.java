import java.net.*;
import java.util.*;
import java.util.concurrent.*;

/**
 * The local network of the engine tests, shared by versions in class loaders of their own. What a device advertises goes
 * through a proxy that can cut a connection after a number of bytes, so that messages are lost and come again.
 */
public class Net {
    public interface Heard { void found(String name, InetSocketAddress at); void lost(String name); }
    public final class Seen extends ConcurrentHashMap<String, InetSocketAddress> {
        final boolean auto;
        Seen(boolean auto) { this.auto = auto; }
        @Override public InetSocketAddress put(String k, InetSocketAddress v) {
            InetSocketAddress to = through(v), old = super.put(k, to);
            if (auto) for (Heard h : heard) h.found(k, to);
            return old;
        }
        @Override public InetSocketAddress remove(Object k) {
            InetSocketAddress old = super.remove(k);
            if (auto && old != null) for (Heard h : heard) h.lost((String) k);
            return old;
        }
    }
    public final List<Heard> heard = new CopyOnWriteArrayList<>();
    public final Seen advertised = new Seen(false), autoAds = new Seen(true);
    /** Null: no chaos. */
    public volatile Random chaos;
    /** Of 100 connections, how many are cut; and within how many bytes. */
    public volatile int cut = 30, within = 60_000;
    public final java.util.concurrent.atomic.AtomicInteger connections = new java.util.concurrent.atomic.AtomicInteger(), cuts = new java.util.concurrent.atomic.AtomicInteger();
    private final List<ServerSocket> servers = new CopyOnWriteArrayList<>();
    private final Map<InetSocketAddress, InetSocketAddress> made = new ConcurrentHashMap<>();

    InetSocketAddress through(InetSocketAddress to) {
        return made.computeIfAbsent(to, t -> {
            try {
                ServerSocket s = new ServerSocket(0, 50, InetAddress.getLoopbackAddress());
                servers.add(s);
                daemon(() -> { while (true) { try { Socket a = s.accept(); serve(a, t); } catch (Exception e) { if (s.isClosed()) return; } } });
                return new InetSocketAddress(InetAddress.getLoopbackAddress(), s.getLocalPort());
            } catch (java.io.IOException e) { throw new RuntimeException(e); }
        });
    }
    private void serve(Socket a, InetSocketAddress to) throws java.io.IOException {
        Socket b;
        try { b = new Socket(to.getAddress(), to.getPort()); } catch (java.io.IOException e) { a.close(); return; }
        connections.incrementAndGet();
        long left = Long.MAX_VALUE;
        Random c = chaos;
        if (c != null) synchronized (c) { if (c.nextInt(100) < cut) left = 1 + c.nextInt(within); }
        long[] room = { left };
        pipe(a, b, room); pipe(b, a, room);
    }
    private void pipe(Socket from, Socket to, long[] room) {
        daemon(() -> {
            byte[] buf = new byte[8192];
            try {
                while (true) {
                    int n = from.getInputStream().read(buf);
                    if (n < 0) break;
                    boolean over;
                    synchronized (room) { over = room[0] < n; if (over) n = (int) Math.max(0, room[0]); room[0] -= n; }
                    to.getOutputStream().write(buf, 0, n); to.getOutputStream().flush();
                    if (over) { cuts.incrementAndGet(); reset(from); reset(to); return; }
                }
                to.shutdownOutput();
            } catch (Exception e) { reset(from); reset(to); }
        });
    }
    private static void reset(Socket s) { try { s.setSoLinger(true, 0); s.close(); } catch (Exception e) { } }
    private static void daemon(Runnable r) { Thread t = new Thread(r, "net"); t.setDaemon(true); t.start(); }
    public void close() { for (ServerSocket s : servers) try { s.close(); } catch (Exception e) { } }
}
