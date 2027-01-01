#!/bin/sh
# What the app hears of the phone's lock, and the alarm that wakes it to look (Guard.java), against a clock and a lock of the test's own.
set -eu
here=$(cd "$(dirname "$0")" && pwd)
d=$(mktemp -d "${1:-${TMPDIR:-/tmp}}/guard.XXXXXXXX")
trap 'rm -rf "$d"' EXIT
cd "$d"
cat >Test.java <<'JAVA'
import java.util.*;
class Intent {
    static final String ACTION_SCREEN_OFF="off", ACTION_USER_PRESENT="present";
    String action; Intent(String a) { action=a; } Intent(Context c, Class<?> k) { assert k==Guard.class; }
    String getAction() { return action; }
}
class IntentFilter { List<String> all=new ArrayList<>(); IntentFilter(String a) { all.add(a); } void addAction(String a) { all.add(a); } }
class PendingIntent {
    static final int FLAG_UPDATE_CURRENT=1, FLAG_IMMUTABLE=2;
    static PendingIntent getBroadcast(Context c, int n, Intent i, int flags) { assert n==0 && flags==3; return new PendingIntent(); }
}
class AlarmManager {
    static final int ELAPSED_REALTIME_WAKEUP=2;
    long at;
    void cancel(PendingIntent p) { at=0; }
    void setAndAllowWhileIdle(int type, long ms, PendingIntent p) { assert type==ELAPSED_REALTIME_WAKEUP; at=ms; }
}
class KeyguardManager {
    boolean secure, device, front;
    boolean isDeviceSecure() { return secure; } boolean isDeviceLocked() { return device; } boolean isKeyguardLocked() { return front; }
}
class Context {
    AlarmManager alarm=new AlarmManager(); KeyguardManager lock=new KeyguardManager(); BroadcastReceiver heard; int registered;
    <T> T getSystemService(Class<T> k) { return k.cast(k==AlarmManager.class ? alarm : lock); }
    void registerReceiver(BroadcastReceiver r, IntentFilter f) { registered++; heard=r; assert f.all.equals(List.of("off","present")); }
}
abstract class BroadcastReceiver {
    static int awake;
    class PendingResult { void finish() { awake--; } }
    PendingResult goAsync() { awake++; return new PendingResult(); }
    abstract public void onReceive(Context c, Intent i);
}
class Looper { static Looper getMainLooper() { return null; } }
class Handler {
    static long now; static TreeMap<Long,List<Runnable>> due=new TreeMap<>();
    Handler(Looper l) {}
    void postDelayed(Runnable r, long ms) { due.computeIfAbsent(now+ms, k -> new ArrayList<>()).add(r); }
    static void until(long t) { while (!due.isEmpty() && due.firstKey()<=t) { var e=due.pollFirstEntry(); now=e.getKey(); e.getValue().forEach(Runnable::run); } now=t; }
}
class Phone {
    static final int RANG=1, LOCKED=41; static List<String> told=new ArrayList<>(); static boolean here=true;
    static boolean tell(int what) { if (!here) return false; told.add(what+"@"+Handler.now); return true; }
}
JAVA
sed '/^package /d; /^import /d; s/^public final class/final class/' "$here/../java/com/vulti/blood/Guard.java" >>Test.java
cat >>Test.java <<'JAVA'
class Test {
    static void is(String... w) { assert Phone.told.equals(List.of(w)) : Phone.told; Phone.told.clear(); }
    public static void main(String[] a) {
        Context c=new Context();
        Guard.begin(c); Guard.begin(c);
        assert c.registered==1;
        Guard.at(c, 61000); assert c.alarm.at==61000;
        Guard.at(c, 0); assert c.alarm.at==0;
        // Locks as the screen goes dark; five seconds after it; not at all; and a lock that the phone trusts away while it stands in front.
        c.lock.secure=true; c.lock.device=true;
        c.heard.onReceive(c, new Intent("off"));
        Handler.until(0); is("41@0");
        Handler.until(40000); Phone.told.clear();
        c.lock.device=false;
        c.heard.onReceive(c, new Intent("off"));
        Handler.until(44999); is();
        c.lock.device=true;
        Handler.until(46000); is("41@46000");
        Handler.until(80000); is("41@71000");
        c.lock.device=false; c.lock.front=true; assert Guard.locked(c);
        c.lock.secure=false; assert !Guard.locked(c);
        c.heard.onReceive(c, new Intent("off"));
        c.heard.onReceive(c, new Intent("present"));
        Handler.until(120000); is();
        c.lock.secure=true; c.lock.front=false;
        c.heard.onReceive(c, new Intent("present")); is("41@120000");
        // The alarm: what it finds, the app awake for it, and an app that was ended.
        new Guard().onReceive(c, null); is("1@120000"); assert BroadcastReceiver.awake==1;
        Handler.until(128000); assert BroadcastReceiver.awake==0;
        c.lock.device=true; new Guard().onReceive(c, null); is("41@128000");
        Handler.until(136000); Phone.here=false; new Guard().onReceive(c, null); is(); assert BroadcastReceiver.awake==0;
        System.out.println("The phone's lock at once, after five seconds and not at all, the alarm, and an app that was ended passed");
    }
}
JAVA
java -XX:ActiveProcessorCount=1 -Xmx128m -m jdk.compiler/com.sun.tools.javac.Main -source 17 -target 17 -nowarn Test.java
timeout 15 java -XX:ActiveProcessorCount=1 -Xmx64m -ea Test
