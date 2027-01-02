#!/bin/sh
# Advance the shared Orbit, Help and transition clocks through Android's
# assembled tick and frame request branches using a recording window.
set -eu
ws=$(cd "${1:?workspace made by android/ui_shell/workspace.sh}" && pwd)
out=$(mktemp -d "${2:-${TMPDIR:-/tmp}}/frame.XXXXXXXX")
trap 'rm -rf "$out"' EXIT
export BLOOD_OFFLINE=1 BLOOD_TOOLCHAIN_AUTO=0
cd "$out"
mkdir app
echo 'Workspace { members: ["app"] }' >workspace.blood
echo 'Package { name: "app", src: "." }' >app/package.blood
{
    echo 'namespace app'
    sed -n '/^pub const REQ_WANTS_FRAME:/p' "$ws/pkg/ui/android/android.blood"
    sed -n '/^pub const EV_TICK:/p' "$ws/pkg/ui/window/core.blood"
    sed -n '/^@derive.* enum Presence /p' "$ws/app/main.blood"
    sed -n '/^const \(SETTLE\|LIVELY\|STEADY_FRAME\|REST\):/p; /^pub fn frame_time(/,/^}/p; /^struct Orbit {/,/^}/p; /^fn Orbit.step(/,/^}/p; /^fn Orbit.lively(/p; /^fn App.motion_active(/p; /^fn App.motion_quick(/p; /^fn App.motion_due(/p; /^fn App.advance_motion(/,/^}/p' "$ws/app/screens/motion.blood"
    cat <<'BLOOD'
struct Wave { live: bool = false, began: u64 = 0, back: bool = false, progress: f32 = 0.0, from: f32 = 0.0 }
struct Play { running: bool = false, time: u64 = 0 }
fn Play.advance(mut p: Play, now: u64) { p.time = now; p.running = false }
struct Help { open: Option<u64> = .Some(1), play: Play = Play {} }
struct Browsers { play: Play = Play {} }
struct System { help: Help = Help {}, browsers: Browsers = Browsers {} }
// The home's sky keeps to the rings' pace: here it stands.
struct Sky { full: bool = false }
fn Sky.quick(_y: Sky) -> bool { false }
fn Sky.step(mut _y: Sky, _now: u64, _took: f32, _angles: [f32; 7], _paces: u64) {}
const PACES: u64 = 0
struct SkyRoom { clear: Vec<u64> = [] }
fn Sky.find_spots(mut _y: Sky, _m: SkyRoom) {}
fn App.sky_room(_s: App, _w: f32, _h: f32) -> SkyRoom { SkyRoom {} }
fn App.plain_angles(_s: App) -> [f32; 7] { [0.0; 7] }
struct Picker { progress: f32 = 1.0 }
fn Picker.advance(mut _p: Picker, _now: u64) {}
@derive(Copy, Eq) enum Part { Other, Sync }
struct Lesson { part: Part = .Other, seconds: f32 = 0.0 }
fn Lesson.advance(mut _l: Lesson, _of: u64, _now: u64) {}
fn App.intro(_s: App) -> u64 { 0 }
fn App.intro_moves(_s: App) -> bool { false }
struct App { screen_w: f32 = 0.0, screen_h: f32 = 0.0, picker: Picker = Picker {}, lesson: Lesson = Lesson {}, sync_pulse: bool = false, still: bool = false, window: bool = true, home: bool = false, system: System = System {}, orbit: Orbit = Orbit {}, wave: Wave = Wave {}, sky: Sky = Sky {}, w: f32 = 390.0, tall: f32 = 800.0, untouched: f32 = 0.0, by_processor: bool = false }
fn App.home_moves(s: App) -> bool { s.home && !s.still }
fn App.help_moves(s: App) -> bool { s.system.help.play.running && !s.still }
struct Front { s: App = App {}, presence: Presence = .Visible }
struct Window { count: u64 = 0 }
fn Window.invalidate(mut w: Window) { w.count += 1 }
struct Inner { window: Window = Window {} }
struct View { inner: Inner = Inner {} }
struct Droid { front: Front = Front {}, view: View = View {} }
struct Event { kind: u32 = EV_TICK, t_ns: u64 }
// A page of the watch's is told whether it is in front: none is here.
fn page_seen(mut _s: App, _on: bool) -> bool { false }
// The watch's turn (watch_out.blood) draws nothing.
fn wrist_round(mut _d: Droid, _worked: bool) {}
fn event(mut d: Droid, ev: Event) -> u32 {
    if ev.kind == EV_TICK {
        let worked = false
BLOOD
    sed -n '/^            say_to(mut d, .Now { at })$/,/^        put_plain(mut d.front.s, h)/p' "$ws/app/main.blood" | sed '1,2d;$d;s/app\.system\.page_seen(/page_seen(/'
    echo '    }'
    echo '    let r: u32 = 4u32'
    sed -n '/^        app.phone.wake(mut d.front.woken, now_ms, ms)/,/^    let cue = phone_cue(/p' "$ws/app/main.blood" | sed '1,2d;$d;s/ui.android.REQ_WANTS_FRAME/REQ_WANTS_FRAME/g'
    cat <<'BLOOD'
    r
}

test "an input requests a frame, only ticks advance and invalidate the illustration" {
    let d = Droid {}
    d.front.s.home = true
    assert event(mut d, Event { kind: 0u32, t_ns: 1 }) == (4u32 | REQ_WANTS_FRAME)
    assert d.view.inner.window.count == 0 && d.front.s.orbit.last == 0
    assert event(mut d, Event { t_ns: 100 }) == 5u32
    assert event(mut d, Event { t_ns: 16000100 }) == 5u32
    assert d.front.s.orbit.seconds > 0.015 && d.view.inner.window.count == 2
}

test "the steady rings are drawn on every fourth tick of a fast display, and go on" {
    let d = Droid {}
    d.front.s.home = true
    d.front.s.orbit.left = 0.0
    for i in 0u64..1200u64 { assert event(mut d, Event { t_ns: 1000000000 + i * 8333333 }) == 5u32 }
    assert d.view.inner.window.count > 290 && d.view.inner.window.count < 310
}

test "the last Help or transition frame redraws once without spinning" {
    let d = Droid {}
    d.front.s.system.help.play.running = true
    assert event(mut d, Event { t_ns: 100 }) == 4u32
    assert d.front.s.system.help.play.time == 100
    d.front.s.wave.live = true
    assert event(mut d, Event { t_ns: 200 }) == 5u32
    assert event(mut d, Event { t_ns: 400000200 }) == 4u32
    assert event(mut d, Event { t_ns: 400000300 }) == 4u32
    assert d.view.inner.window.count == 3 && !d.front.s.wave.live
}

test "background, closed and reduced motion stop animation requests" {
    let d = Droid {}
    d.front.s.home = true
    for p in [Presence.Hidden, Presence.Deferred] {
        d.front.presence = p
        assert event(mut d, Event { t_ns: 200 }) == 4u32
    }
    d.front.presence = .Visible
    d.front.s.window = false
    assert event(mut d, Event { t_ns: 300 }) == 4u32
    d.front.s.window = true
    d.front.s.still = true
    assert event(mut d, Event { t_ns: 400 }) == 4u32
    assert d.view.inner.window.count == 0 && d.front.s.orbit.last == 0
    d.front.s.wave.live = true
    assert event(mut d, Event { t_ns: 500 }) == 4u32
    assert !d.front.s.wave.live && d.view.inner.window.count == 1
}
BLOOD
} >app/frame.blood
blood test app

# Feed the frame bit into the toolkit's real completion and scheduling
# paths. The recording clock issues no callbacks on its own.
src="$ws/pkg/ui/android/java/org/bloodlang/ui/BloodView.java"
# The View of 0.0.27 arms the next display callback also while a frame is in flight.
flying=false; ! grep -q 'private void armVsync()' "$src" || flying=true
{
    cat <<'JAVA'
class Schedule {
    boolean moving, imeStepActive, pending, scheduled, inFlight;
    boolean visible = true, ready = true;
    long deferredNs;
    final Object frame = new Object();
    final Schedule clock = this;
    int posted;
    void postFrameCallback(Object callback) { assert callback == frame; posted++; }
    static final long wakeNs = -2;
    void postVsync() { postFrameCallback(frame); }
    void cancelWake() {}
JAVA
    sed -n '/^    private void armVsync() {/,/^    }/p' "$src"
    echo "    static final boolean FLYING = $flying;"
    sed -n '/^    private static final int FRAME =/p; /^    public void requestFrame()/,/^    }/p' "$src"
    echo '    void finish(int flags) {'
    sed -n '/if (pending || (flags & FRAME) .*requestFrame();/p; /^ *boolean wantsMore = pending || (flags & FRAME)/ { p; s/.*/if (wantsMore) requestFrame();/p; }' "$src"
    cat <<'JAVA'
    }
    public static void main(String[] args) {
        for (int mode = 0; mode < 5; mode++) {
            Schedule s = new Schedule();
            if (mode == 1) s.visible = false;
            if (mode == 2) s.ready = false;
            if (mode == 3) s.inFlight = true;
            if (mode == 4) s.deferredNs = 8;
            s.finish(4);
            assert s.posted == 0 && !s.pending;
            s.finish(5);
            s.finish(5);
            assert s.pending && s.posted == (mode == 0 || mode == 3 && FLYING ? 1 : 0);
        }
        System.out.println("Android frame bit, duplicate callback, hidden and pending display states passed");
    }
}
JAVA
} >Schedule.java
java -XX:ActiveProcessorCount=1 -Xmx256m -m jdk.compiler/com.sun.tools.javac.Main Schedule.java
java -XX:ActiveProcessorCount=1 -ea Schedule
