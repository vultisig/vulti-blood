#!/bin/sh
# Run the Blood presentation transitions and Android's deferred OS call
# against synthetic state and a recording view. No device or credentials.
set -eu
here=$(cd "$(dirname "$0")/.." && pwd)
work=$(mktemp -d "${1:-${TMPDIR:-/tmp}}/feedback.XXXXXXXX")
trap 'rm -rf "$work"' EXIT
export BLOOD_OFFLINE=1 BLOOD_TOOLCHAIN_AUTO=0
cd "$work"
mkdir app
echo 'Workspace { members: ["app"] }' >workspace.blood
echo 'Package { name: "app", src: "." }' >app/package.blood
cat >app/feedback.blood <<'BLOOD'
namespace app
@derive(Eq, Copy) enum Screen { Unlocked, Locked }
@derive(Eq) enum ItemSheet { File { id: str }, Move { id: str }, NewFolder { inside: str }, Rename { path: str }, AskFolder { path: str }, AskPasskey { id: str } }
@derive(Eq) enum Sheet { None, Item { id: str }, AskLabel, AskDelete { id: str }, Items { sheet: ItemSheet }, AskVault }
struct Open { live: bool = true }
fn Open.there(o: Open) -> bool { o.live }
struct Asked { piece: Option<u64> = .None }
struct Member { id: str = "" }
struct Items { asked: Asked = Asked {}, member: Member = Member {} }
struct Ssh { shown: Option<u64> = .None }
struct Help { open: Option<u64> = .None }
struct System { ssh: Ssh = Ssh {}, help: Help = Help {} }
struct App {
    screen: Screen = .Unlocked, window: bool = true, open: Open = Open {}, flow: bool = false
    items: Items = Items {}, system: System = System {}, sheet: Sheet = .None
    menu: u8 = 0, copies: u64 = 0, error: str = "", unfit: str = ""
}
fn App.in_flow(s: App) -> bool { s.flow }
BLOOD
sed -n '/^@derive(Copy, Eq) enum Presence /p; /^@derive(Copy) struct Feedback {/,/^}/p; /^fn phone_feedback(/,/^}/p; /^fn phone_cue(/,/^}/p' "$here/entry.blood" >>app/feedback.blood
cat >>app/feedback.blood <<'BLOOD'
test "ordinary actions issue a single cue only on presentation" {
    let s = App {}
    let before = phone_feedback(s, .Visible)
    s.menu = 1
    let menu = phone_feedback(s, .Visible)
    assert phone_cue(before, menu, true) == 1 && phone_cue(before, menu, false) == 0
    assert phone_cue(menu, menu, true) == 0
    s.menu = 0
    s.copies += 1
    let copied = phone_feedback(s, .Visible)
    assert phone_cue(before, copied, true) == 2 && phone_cue(copied, copied, true) == 0
    s.sheet = .Items { sheet: .AskFolder { path: "Example" } }
    let q = phone_feedback(s, .Visible)
    assert phone_cue(copied, q, false) == 3 && phone_cue(q, q, false) == 0
    s.sheet = .Items { sheet: .Rename { path: "Example" } }
    s.error = "Sample"
    let error = phone_feedback(s, .Visible)
    assert phone_cue(before, error, true) == 4 && phone_cue(error, error, true) == 0
    assert phone_cue(error, before, true) == 0
}

test "hidden, locked, covered and sensitive screens stay quiet" {
    let before = phone_feedback(App {}, .Visible)
    for i in 0..12 {
        let s = App { menu: 1, copies: 1, error: "sample", unfit: "example" }
        if i == 0 { s.window = false }
        if i == 1 { s.screen = .Locked }
        if i == 2 { s.open.live = false }
        if i == 3 { s.flow = true }
        if i == 4 { s.sheet = .AskVault }
        if i == 5 { s.sheet = .Items { sheet: .AskPasskey { id: "sample" } } }
        if i == 6 { s.items.asked.piece = .Some(1) }
        if i == 7 { s.items.member.id = "sample" }
        if i == 8 { s.system.ssh.shown = .Some(1) }
        if i == 9 { s.system.help.open = .Some(1) }
        let now = phone_feedback(s, if i == 10 { .Hidden } else if i == 11 { .Deferred } else { .Visible })
        assert !now.visible && phone_cue(before, now, true) == 0 && phone_cue(now, before, true) == 0
    }
}
BLOOD
blood test app

cat >Phone.java <<'JAVA'
final class HapticFeedbackConstants {
    static final int LONG_PRESS=0, VIRTUAL_KEY=1, CONFIRM=16, CONTEXT_CLICK=6, REJECT=17;
}
class Main {
    boolean finishing, destroyed, shown=true;
    long displayTurn;
    boolean isFinishing(){return finishing;}
    boolean isDestroyed(){return destroyed;}
}
class BloodView {
    Main owner;
    int effect = -1;
    boolean attached=true, focus=true, visible=true, enabled=true;
    Main getContext(){return owner;}
    boolean isAttachedToWindow(){return attached;}
    boolean hasWindowFocus(){return focus;}
    boolean isShown(){return visible;}
    boolean isHapticFeedbackEnabled(){return enabled;}
    boolean performHapticFeedback(int value){assert effect==-1; effect=value; return true;}
}
class Phone {
    static Main front;
    static BloodView view;
    static Phone main = new Phone();
    static Runnable pending;
    static boolean accepted;
    boolean post(Runnable job){assert pending==null; if(accepted)pending=job; return accepted;}
JAVA
sed -n '/^    static boolean hosts(/p; /^    private static boolean visible(/,/^    }/p; /^    private static boolean feel(/,/^    }/p' "$here/java/com/vulti/blood/Phone.java" >> Phone.java
cat >>Phone.java <<'JAVA'
    public static void main(String[] args) {
        int[] effects={0,1,16,6,17};
        assert !feel(new byte[]{1});
        for (byte cue=0;cue<effects.length;cue++) {
            for(int n=0;n<12;n++) {
                front=new Main();
                BloodView target=view=new BloodView();
                target.owner=front;
                accepted=true;
                byte[] in={cue};
                assert feel(in);
                in[0]=99; // JNI releases the input buffer before the callback.
                if(n==1)front=new Main();
                if(n==2)view=new BloodView();
                if(n==3)target.owner=new Main();
                if(n==4)front.finishing=true;
                if(n==5)front.destroyed=true;
                if(n==6)target.attached=false;
                if(n==7)target.focus=false;
                if(n==8)target.visible=false;
                if(n==9)target.enabled=false;
                if(n==10)front.shown=false;
                if(n==11){front.shown=false;front.displayTurn++;front.shown=true;}
                pending.run();
                pending=null;
                assert target.effect==(n==0?effects[cue]:-1);
            }
        }
        assert !feel(new byte[]{}) && !feel(new byte[]{1,2}) && !feel(new byte[]{5});
        accepted=false;
        assert !feel(new byte[]{0}) && pending==null;
        System.out.println("60 deferred Android callbacks and malformed or unavailable requests passed");
    }
}
JAVA
java -XX:ActiveProcessorCount=1 -Xmx256m -m jdk.compiler/com.sun.tools.javac.Main Phone.java
java -XX:ActiveProcessorCount=1 -ea Phone
