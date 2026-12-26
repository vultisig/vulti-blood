#!/bin/sh
# Lays the test screen beside the toolkit, in a copy: ws.sh <checkout of vultisig/blood at vulti/ui-a11y> <new folder>
set -eu
src=$(cd "$1" && pwd); here=$(cd "$(dirname "$0")" && pwd); mkdir -p "$2"; out=$(cd "$2" && pwd)
git -C "$src" archive HEAD pkg std | tar -xf - -C "$out"
rm -rf "$out/a11y_desk"; cp -R "$here/desk" "$out/a11y_desk"
members=$(for p in abi verify ui ui/app ui/authority ui/doc ui/handoff ui/render_plan ui/tokens; do printf '"pkg/%s", ' $p; done)
echo "Workspace { members: [\"std\", $members\"a11y_desk\"] }" > "$out/workspace.blood"
echo "$out"
