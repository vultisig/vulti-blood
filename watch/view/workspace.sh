#!/bin/sh
# Assemble only the standalone watch UI and its local toolkit dependencies.
set -eu
here=$(cd "$(dirname "$0")" && pwd)
: "${BLOOD_SRC:?local Blood toolkit clone}"
out=${1:?an empty scratch directory}
mkdir -p "$out"
if [ -n "$(ls -A "$out")" ]; then echo "Use an empty scratch directory" >&2; exit 1; fi
rev=$(git -C "$BLOOD_SRC" rev-parse --verify "${UI_REV:-8b779f4796dade785e983df850c5f551dbc0759a}^{commit}")
git -C "$BLOOD_SRC" archive "$rev" pkg/abi pkg/color pkg/gpu pkg/motion pkg/ui pkg/verify | tar -xf - -C "$out"
cp -R "$here/../layout" "$out/layout"
mkdir "$out/view"
cp "$here"/*.blood "$out/view/"
cat > "$out/workspace.blood" <<'END'
Workspace {
    members: ["pkg/abi", "pkg/color", "pkg/gpu", "pkg/motion", "pkg/verify",
              "pkg/ui", "pkg/ui/authority", "pkg/ui/doc",
              "pkg/ui/handoff", "pkg/ui/render_plan", "pkg/ui/tokens", "layout", "view"]
}
END
echo "Watch workspace with toolkit $rev"
