#!/bin/sh
# Assemble only the standalone watch UI and its local toolkit dependencies.
set -eu
here=$(cd "$(dirname "$0")" && pwd)
: "${BLOOD_SRC:?local Blood toolkit clone}"
out=${1:?an empty scratch directory}
mkdir -p "$out"
if [ -n "$(ls -A "$out")" ]; then echo "Use an empty scratch directory" >&2; exit 1; fi
rev=$(git -C "$BLOOD_SRC" rev-parse --verify "${UI_REV:-4e5b53af67c3d4c1de68953a2c40b185f7ecd338}^{commit}")
git -C "$BLOOD_SRC" archive "$rev" pkg/abi pkg/color pkg/gpu pkg/motion pkg/ui pkg/verify | tar -xf - -C "$out"
grep -q 'pub struct ViewBounds' "$out/pkg/ui/android/view.blood" || { echo "Toolkit lacks ViewBounds" >&2; exit 1; }
cp -R "$here/../layout" "$out/layout"
mkdir "$out/view"
mkdir -p "$out/res/drawable"
cp "$here/../../android/ui_shell/res/drawable/symbol_lock_shield_fill.xml" "$out/res/drawable/"
cp "$here"/*.blood "$out/view/"
cat > "$out/workspace.blood" <<'END'
Workspace {
    members: ["pkg/abi", "pkg/color", "pkg/gpu", "pkg/motion", "pkg/verify",
              "pkg/ui", "pkg/ui/android", "pkg/ui/authority", "pkg/ui/doc",
              "pkg/ui/handoff", "pkg/ui/render_plan", "pkg/ui/tokens", "layout", "view"]
}
END
echo "Watch workspace with toolkit $rev"
