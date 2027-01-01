#!/bin/sh
# Send configuration changes through the actual Activity callbacks and
# exercise the Blood theme change with recording headless surfaces.
set -eu
here=$(cd "$(dirname "$0")" && pwd)
src=$here/../java/com/vulti/blood
tmp=$(mktemp -d "${1:-${TMPDIR:-/tmp}}/phone-theme.XXXXXXXX")
trap 'rm -rf "$tmp"' EXIT
export BLOOD_OFFLINE=1 BLOOD_TOOLCHAIN_AUTO=0
cd "$tmp"
cat > Theme.java <<'JAVA'
class Configuration {
    static final int UI_MODE_NIGHT_MASK = 48, UI_MODE_NIGHT_YES = 32;
    int uiMode;
}
class BloodView {
    boolean icons;
    int event;
    void setDarkStatusBarIcons(boolean dark) { icons = dark; }
    boolean postEvent(int code, byte[] data) {
        event = code;
        assert data == null;
        return true;
    }
}
class Activity {
    Configuration config;
    BloodView view;
    int id;
    void onConfigurationChanged(Configuration c) { config = c; }
    Activity getResources() { return this; }
    Configuration getConfiguration() { return config; }
    BloodView findViewById(int i) { assert id == i; return view; }
}
class Phone {
JAVA
sed -n '/^    static final int RANG =/p; /^    static void appearance(/,/^    }/p' "$src/Phone.java" >> Theme.java
for activity in Main FillActivity; do
    echo "} class $activity extends Activity {" >> Theme.java
    sed -n '/^    static boolean dark(/p; /^    @Override public void onConfigurationChanged(/,/^    }/p' "$src/$activity.java" >> Theme.java
    # The camera's picture under the bars: the field and the method that the callback above calls.
    [ "$activity" != Main ] || sed -n '/^    private boolean overPicture;/p; /^    void overPicture(/,/^    }/p' "$src/Main.java" >> Theme.java
done
night=$(sed -n 's/^pub const NIGHT: i32 = //p' "$here/../phone.blood")
day=$(sed -n 's/^pub const DAY: i32 = //p' "$here/../phone.blood")
cat >>Theme.java <<JAVA
}
class Theme {
    public static void main(String[] args) {
        for (Activity a : new Activity[] {new Main(), new FillActivity()}) {
            a.id = a instanceof Main ? 1 : 2;
            Configuration c = new Configuration();
            a.onConfigurationChanged(c);
            a.view = new BloodView();
            c.uiMode = 32;
            a.onConfigurationChanged(c);
            assert a.view.event == $night && !a.view.icons;
            c.uiMode = 16;
            a.onConfigurationChanged(c);
            assert a.view.event == $day && a.view.icons;
        }
        // While the camera's picture lies under the bars their signs stay white, whatever the system's look becomes; after it they are the app's own.
        Main m = new Main();
        m.id = 1;
        m.view = new BloodView();
        Configuration c = new Configuration();
        for (int last : new int[] {16, 32}) {
            c.uiMode = 16;
            m.onConfigurationChanged(c);
            assert m.view.icons;
            m.overPicture(true);
            assert !m.view.icons;
            for (int look : new int[] {32, 16, last}) {
                c.uiMode = look;
                m.onConfigurationChanged(c);
                assert !m.view.icons && m.view.event == (look == 32 ? $night : $day);
            }
            m.overPicture(false);
            assert m.view.icons == (last == 16);
        }
    }
}
JAVA
java -XX:ActiveProcessorCount=1 -Xmx128m -m jdk.compiler/com.sun.tools.javac.Main -source 17 -target 17 -nowarn Theme.java
java -XX:ActiveProcessorCount=1 -Xmx64m -ea Theme
echo "Android activity and sheet callbacks passed"
echo 'Package { name: "app", src: ".", caps: [] }' >package.blood
{
    echo 'namespace app'
    sed -n '/^fn phone_theme</,/^}/p' "$here/../entry.blood"
} >theme.blood
{
    echo 'namespace app.phone'
    sed -n '/^pub const NIGHT:/p; /^pub const DAY:/p' "$here/../phone.blood"
} >phone.blood
{
    echo 'namespace app.look'
    sed -n '/^pub fn theme(/p' "$here/../../../blood/ui_app/screens/look.blood"
} >look.blood
echo 'namespace ui.tokens
@derive(Copy, Eq) pub enum Theme { Light, Dark }' >tokens.blood
cat >android.blood <<'BLOOD'
namespace ui.android
pub struct Core { theme: ui.tokens.Theme = .Light }
pub struct Shell { core: Core = Core {} }
pub struct Window { changes: u64 = 0 }
pub fn Window.invalidate(mut w: Window) { w.changes += 1 }
pub struct Inner { shell: Shell = Shell {}, window: Window = Window {} }
pub struct Surface<M> { inner: Inner = Inner {}, marker: M }
BLOOD
cat >theme_tests.blood <<'BLOOD'
namespace app
test "appearance follows the OS without recreating the surface or repainting duplicate events" {
    let s = ui.android.Surface<u64> { marker: 23 }
    assert phone_theme(mut s, false, 2) == .None
    assert phone_theme(mut s, false, app.phone.DAY) == .None
    assert s.inner.window.changes == 0
    assert phone_theme(mut s, false, app.phone.NIGHT) == .Some(true)
    assert s.inner.shell.core.theme == .Dark && s.inner.window.changes == 1
    assert phone_theme(mut s, true, app.phone.NIGHT) == .None
    assert phone_theme(mut s, true, app.phone.DAY) == .Some(false)
    assert s.inner.shell.core.theme == .Light && s.inner.window.changes == 2 && s.marker == 23
}
BLOOD
blood test
