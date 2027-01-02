#!/bin/sh
# Compile the app's two toolbar styles and production palette with the
# pinned UI color implementation. Only the Style data fields are stubbed.
set -eu
here=$(cd "$(dirname "$0")" && pwd)
app=$here/../../blood/ui_app
abi=${BLOOD_SRC:?path to the pinned Apple Blood checkout}/pkg/ui/gpu/abi.blood
export BLOOD_OFFLINE=1 BLOOD_TOOLCHAIN_AUTO=0 BLOOD_NO_VERDICT_CACHE=1
d=$(mktemp -d "${1:-${TMPDIR:-/tmp}}/bar-feedback.XXXXXXXX")
trap 'rm -rf "$d"' EXIT
mkdir "$d/app" "$d/ui"
cp -R "$BLOOD_SRC/pkg/color" "$d/"
echo 'Workspace { members: ["app", "ui", "color"] }' >"$d/workspace.blood"
echo 'Package { name: "app", caps: [], deps: [Dep { name: "ui" }] }' >"$d/app/package.blood"
echo 'Package { name: "ui", caps: [], deps: [Dep { name: "color" }] }' >"$d/ui/package.blood"
sed -n '1,/^pub fn Color.clear(/p; /^pub fn Color.from_rgb(/,/^}/p' "$abi" >"$d/ui/style.blood"
cat >>"$d/ui/style.blood" <<'BLOOD'
pub enum Shape { Capsule }
pub struct Style {
    corners: Shape
    bg: Option<Color> = .None, color: Option<Color> = .None
    hover_bg: Option<Color> = .None, pressed_bg: Option<Color> = .None
    border: Option<Color> = .None, border_w: f32 = 0.0
    shadow_blur: f32 = 0.0, shadow_dy: f32 = 0.0, shadow_alpha: f32 = 0.0
}
BLOOD
sed '/^pub fn bar_press(/,/^}/!b; /^}/q' "$app/screens/look.blood" >"$d/app/look.blood"
cp "$app/screens/tones.blood" "$d/app/"
sed -n '/^pub fn encoded_rgb(/,/^}/p' "$app/screens/look.blood" >>"$d/app/look.blood"
sed -n '1,/^fn bar_control(/p; /^fn bar_control(/,/^}/ { /^fn bar_control(/!p; }' "$app/screens/entry.blood" >"$d/app/bar.blood"
sed -n '/^namespace /p; /^@derive.*pub enum Os /p; /^pub fn Os.phone(/p' "$app/core/os.blood" >"$d/app/os.blood"
cp "$app/core/this_os.blood" "$d/app/this_os.blood"
sed -n '/^fn show_list_add(/,/^}/p' "$app/screens/list.blood" >>"$d/app/bar.blood"
sed -n '/^namespace /p; /^test "phone sheets hide /,/^}/p; /^test "toolbar leaves /,/^}/p; /^test "toolbar hover /,/^}/p' "$app/tests/bar_widths_tests.blood" >"$d/app/bar_tests.blood"
test "$(grep -c '^test ' "$d/app/bar_tests.blood")" -eq 3
# ink() chooses the dark row colors at compile time. Use both real
# platform declarations, as the full Apple workspaces do.
for target in "$app/core" "$here/../../ios/ui_shell"; do
    cp "$target/this_os.blood" "$d/app/"
    (cd "$d" && blood test app && blood test app --release)
done
