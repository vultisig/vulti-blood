#!/bin/sh
# Use only recording descriptors, Android callbacks and synthetic host replies.
set -eu
here=$(cd "$(dirname "$0")/.." && pwd)
src=$here/java/com/vulti/blood
d=$(mktemp -d "${1:-${TMPDIR:-/tmp}}/changes.XXXXXXXX")
trap 'rm -rf "$d"' EXIT
cd "$d"
cat > Test.java <<'JAVA'
import java.io.*;
import java.nio.ByteBuffer;
import java.util.*;
import java.util.concurrent.*;

class Network {}
class LinkProperties {}
class ConnectivityManager {
    static class NetworkCallback {
        public void onAvailable(Network n) {}
        public void onLost(Network n) {}
        public void onLinkPropertiesChanged(Network n, LinkProperties p) {}
    }
    boolean refuse, failRemoval;
    NetworkCallback last;
    int removed;
    void registerDefaultNetworkCallback(NetworkCallback cb) {
        if (refuse) throw new SecurityException("fixture");
        last = cb;
    }
    void unregisterNetworkCallback(NetworkCallback cb) {
        removed++;
        if (failRemoval) throw new IllegalArgumentException("fixture");
    }
}
class Context {
    ConnectivityManager manager = new ConnectivityManager();
    ConnectivityManager getSystemService(Class<?> c) { return manager; }
}
class ParcelFileDescriptor {
    static ParcelFileDescriptor[] last;
    static ParcelFileDescriptor[] createPipe() {
        return last = new ParcelFileDescriptor[]{new ParcelFileDescriptor(),new ParcelFileDescriptor()};
    }
    int closes, writes;
    int getFd() { assert closes == 0; return 47; }
    CountDownLatch writing, release;
    boolean fail;
    void close() throws IOException { closes++; if (release != null) release.countDown(); }
    static class AutoCloseOutputStream extends OutputStream {
        final ParcelFileDescriptor writer;
        AutoCloseOutputStream(ParcelFileDescriptor p) { writer = p; }
        @Override public void write(int value) throws IOException {
            assert value == 1;
            writer.writes++;
            if (writer.writing != null) {
                writer.writing.countDown();
                try { if (!writer.release.await(3, TimeUnit.SECONDS)) throw new AssertionError("stalled"); }
                catch (InterruptedException e) { throw new AssertionError(e); }
            }
            if (writer.fail || writer.closes > 0) throw new IOException("fixture");
        }
        @Override public void close() throws IOException { writer.close(); }
    }
}
class Nearby {
JAVA
sed -n '/^    \/\/ Android owns the pipe/,$p' "$src/Nearby.java" >>Test.java
cat >>Test.java <<'JAVA'
class Test {
    static final int CHANGES = 34;
    static Context app = new Context();
    static byte[] ask(byte[] a) throws IOException {
        switch (CHANGES) {
JAVA
sed -n '/^                case CHANGES:/p' "$src/Phone.java" >>Test.java
cat >>Test.java <<'JAVA'
            default: throw new AssertionError();
        }
    }
    static byte[] start() throws IOException { return ask(new byte[0]); }
    public static void main(String[] args) throws Exception {
        ConnectivityManager manager = app.manager;
        app.manager = null;
        assert start() == null && ParcelFileDescriptor.last == null;
        app.manager = manager;
        assert ask(new byte[3]) == null && ParcelFileDescriptor.last == null;
        manager.refuse = manager.failRemoval = true;
        try { start(); throw new AssertionError(); } catch (SecurityException expected) {}
        for (ParcelFileDescriptor p: ParcelFileDescriptor.last) assert p.closes == 1;
        manager.refuse = manager.failRemoval = false;
        byte[] first = start();
        assert first.length == 12 && ByteBuffer.wrap(first).getInt() == 47;
        ParcelFileDescriptor[] pipe = ParcelFileDescriptor.last;
        ConnectivityManager.NetworkCallback cb = manager.last;
        for (int i = 0; i < 100; i++) {
            cb.onAvailable(null); cb.onLost(null); cb.onLinkPropertiesChanged(null,null);
        }
        assert pipe[1].writes == 300;
        byte[] bad = first.clone();
        bad[3]++;
        assert ask(bad) == null;
        cb.onLost(null);
        assert pipe[1].writes == 301;
        int removed = manager.removed;
        assert ask(first) != null && ask(first) == null && manager.removed == removed + 1;
        cb.onAvailable(null);
        assert pipe[1].writes == 301;
        for (ParcelFileDescriptor p: pipe) assert p.closes == 1;
        byte[] next = start();
        assert !Arrays.equals(first,next) && ask(first) == null;
        pipe = ParcelFileDescriptor.last;
        pipe[1].fail = true;
        manager.failRemoval = true;
        manager.last.onLost(null);
        manager.last.onAvailable(null);
        assert pipe[1].writes == 1 && pipe[1].closes == 1 && pipe[0].closes == 0;
        assert ask(next) != null;
        for (ParcelFileDescriptor p: pipe) assert p.closes == 1;
        manager.failRemoval = false;
        for (int i = 0; i < 24; i++) {
            byte[] ticket = start();
            pipe = ParcelFileDescriptor.last;
            pipe[1].fail = true;
            pipe[1].writing = new CountDownLatch(1);
            pipe[1].release = pipe[0].release = new CountDownLatch(1);
            int before = manager.removed;
            FutureTask<Void> callback = new FutureTask<>(() -> { manager.last.onAvailable(null); return null; });
            new Thread(callback).start();
            assert pipe[1].writing.await(3, TimeUnit.SECONDS);
            assert ask(ticket) != null;
            callback.get(3, TimeUnit.SECONDS);
            assert manager.removed == before + 1;
            for (ParcelFileDescriptor p: pipe) assert p.closes == 1;
        }
        System.out.println("Recorded Android change events, registration failure, fd reuse, double close and 24 close races passed");
    }
}
JAVA
java -XX:ActiveProcessorCount=1 -m jdk.compiler/com.sun.tools.javac.Main Test.java
java -ea Test

export BLOOD_OFFLINE=1 BLOOD_TOOLCHAIN_AUTO=0
mkdir app
echo 'Workspace { members: ["app"] }' >workspace.blood
echo 'Package { name: "app", src: "." }' >app/package.blood
cat > app/changes.blood <<'BLOOD'
namespace app
const CHANGES: i32 = 34
struct Recorder { reply: Vec<u8> = [], sent: Vec<Vec<u8>> = [] }
fn asked(mut host: Recorder, op: i32, a: [u8], b: [u8]) -> Option<Vec<u8>> {
    assert op == 34 && b.is_empty()
    host.sent.push(a.to_vec())
    if host.reply.is_empty() { .None } else { .Some(host.reply.clone()) }
}
BLOOD
sed -n '/^fn len4(/p; /^pub struct Changes {/,/^\/\/\/ Both ways to another device/{ /^\/\/\/ Both ways/!p; }' "$here/phone.blood" |
    sed 's/mut c: Changes)/mut c: Changes, mut host: Recorder)/; s/ needs { Java }//; s/asked(CHANGES/asked(mut host, CHANGES/' >>app/changes.blood
cat >> app/changes.blood <<'BLOOD'
test "The reader is borrowed and the entire subscription returned exactly once" {
    let ticket: Vec<u8> = [0,0,1,47,0,0,0,0,0,0,0,1]
    let host = Recorder { reply: ticket.clone() }
    let c = Changes.empty()
    assert c.watch(mut host) == 303
    assert c.watch(mut host) == 303
    assert host.sent.len() == 1 && host.sent[0].is_empty()
    c.finish(mut host)
    c.finish(mut host)
    assert host.sent.len() == 2 && host.sent[1] == ticket
}
test "Missing or malformed OS replies retain the existing polling fallback" {
    let host = Recorder {}
    let c = Changes.empty()
    for n in 0..12 {
        assert c.watch(mut host) == -1
        c.finish(mut host)
        host.reply.push(0)
    }
    assert host.sent.len() == 12
}
BLOOD
grep -Fq 'if way.is_empty() { changes.finish() }' "$here/entry.blood"
grep -A1 -F 'Vec.drain_with(move way) { move w => road.Road.close(move w) }' "$here/entry.blood" | grep -Fq 'changes.finish()'
blood test app
