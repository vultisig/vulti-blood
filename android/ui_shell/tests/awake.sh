#!/bin/sh
# A recording Android window and a deferred UI thread. No permissions.
set -eu
here=$(cd "$(dirname "$0")/.." && pwd)
src=$here/java/com/vulti/blood
d=$(mktemp -d "${1:-${TMPDIR:-/tmp}}/awake.XXXXXXXX")
trap 'rm -rf "$d"' EXIT
cd "$d"
cat > Phone.java <<'JAVA'
class Main {
    volatile boolean shown = true;
    volatile long displayTurn;
    boolean destroyed, finishing, lit;
    int calls;
    boolean isDestroyed() { return destroyed; }
    boolean isFinishing() { return finishing; }
    void awake(boolean on) { calls++; lit = on; }
    void stop() {
JAVA
sed -n '/^        shown = false;/,/^        awake(false);/p' "$src/Main.java" >>Phone.java
cat >>Phone.java <<'JAVA'
    }
}
class Phone {
    static Main front;
    static final int AWAKE = 23;
    static class Handler {
        Runnable pending;
        boolean accept = true;
        boolean post(Runnable r) { if (accept) pending = r; return accept; }
        void run() { Runnable r = pending; pending = null; r.run(); }
    }
    static Handler main = new Handler();
JAVA
sed -n '/^    static boolean hosts(/p; /^    private static boolean visible(/,/^    }/p; /^    private static byte\[\] yes(/p' "$src/Phone.java" >>Phone.java
cat >>Phone.java <<'JAVA'
    static byte[] ask(int op, byte... a) {
        switch (op) {
JAVA
sed -n '/^                case AWAKE: {/,/^                }/p' "$src/Phone.java" >>Phone.java
cat >>Phone.java <<'JAVA'
            default: return null;
        }
    }
    public static void main(String[] args) {
        assert ask(AWAKE, (byte) 1) == null;
        Main m = front = new Main();
        assert ask(AWAKE) == null;
        assert ask(AWAKE, (byte) 0, (byte) 1) == null;
        assert ask(AWAKE, (byte) 2) == null;
        main.accept = false;
        assert ask(AWAKE, (byte) 1) == null && main.pending == null;
        main.accept = true;
        byte[] code = {1};
        assert ask(AWAKE, code) != null;
        code[0] = 0;
        main.run();
        assert m.lit;
        assert ask(AWAKE, (byte) 0) != null;
        main.run();
        assert !m.lit;
        for (int i = 0; i < 5; i++) {
            m = front = new Main();
            assert ask(AWAKE, (byte) 1) != null;
            switch (i) {
                case 0: front = new Main(); break;
                case 1: m.destroyed = true; break;
                case 2: m.finishing = true; break;
                case 3: m.shown = false; break;
                case 4:
                    m.lit = true;
                    m.stop();
                    assert !m.lit && ask(AWAKE, (byte) 1) == null;
                    m.shown = true;
                    break;
            }
            int before = m.calls;
            main.run();
            assert !m.lit && !front.lit && before == m.calls;
        }
        assert ask(AWAKE, (byte) 1) != null;
        main.run();
        assert m.lit;
        System.out.println("Screen flag passed deferred dispatch, stop/resume, rotation, malformed requests and rejection");
    }
}
JAVA
java -XX:ActiveProcessorCount=1 -m jdk.compiler/com.sun.tools.javac.Main Phone.java
java -ea Phone
export BLOOD_OFFLINE=1 BLOOD_TOOLCHAIN_AUTO=0
mkdir app
echo 'Workspace { members: ["app"] }' >workspace.blood
echo 'Package { name: "app", src: "." }' >app/package.blood
cat >app/awake.blood <<'BLOOD'
namespace app
@derive(Copy, Eq) enum Screen { Locked, Unlocked, Setup }
@derive(Copy, Eq) enum Presence { Visible, Hidden, Deferred }
struct App { window: bool = true, flow: bool = false, screen: Screen = .Locked }
fn App.pairing_display(s: App) -> bool { s.flow }
struct Front { s: App = App {}, lit: bool = false, presence: Presence = .Visible, allow: bool = true, calls: Vec<bool> = [] }
const AWAKE: u64 = 23
fn asked(mut f: Front, op: u64, a: [u8], b: [u8]) -> Option<Vec<u8>> {
    assert op == 23 && a.len() == 1 && a[0] <= 1 && b.is_empty()
    f.calls.push(a[0] == 1)
    if f.allow { .Some([]) } else { .None }
}
BLOOD
sed -n '/app.phone.SHOWN => {/,/^            }/p' "$here/entry.blood" >shown.txt
grep -Fq 'd.front.lit = false' shown.txt
grep -Fq 'd.front.visible(true)' shown.txt
sed -n '/^pub fn awake(/p' "$here/phone.blood" | sed 's/pub fn awake(/fn post(mut f: Front, /;s/ needs { Java }//;s/asked(AWAKE/asked(mut f, AWAKE/' >>app/awake.blood
sed -n '/^fn phone_light(/,/^}/p' "$here/entry.blood" |sed 's/ needs { app.phone.Java }//;s/app.phone.awake(lit)/post(mut f, lit)/' >>app/awake.blood
cat >>app/awake.blood <<'BLOOD'
test "Failed display requests retry, idle states release and unchanged frames do not post" {
    let f = Front {}
    phone_light(mut f)
    f.s.screen = .Unlocked
    phone_light(mut f)
    assert f.calls.is_empty()
    f.s.flow = true
    f.allow = false
    phone_light(mut f)
    assert !f.lit
    f.allow = true
    phone_light(mut f)
    phone_light(mut f)
    assert f.lit && f.calls == [true,true]
    f.s.flow = false
    f.allow = false
    phone_light(mut f)
    assert f.lit
    f.allow = true
    phone_light(mut f)
    assert !f.lit && f.calls == [true,true,false,false]
}
test "A hidden or detached setup screen never requests light" {
    let f = Front { s: App { screen: .Setup } }
    for p in [Presence.Hidden, .Deferred] {
        f.presence = p
        phone_light(mut f)
    }
    f.presence = .Visible
    f.s.window = false
    phone_light(mut f)
    assert f.calls.is_empty()
    f.s.window = true
    phone_light(mut f)
    f.presence = .Hidden
    phone_light(mut f)
    assert f.calls == [true,false] && !f.lit
}
BLOOD
blood test app
