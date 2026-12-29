#!/bin/sh
# The same selector feeds both assembly and staging of the Java host.
set -eu
here=$(cd "$(dirname "$0")" && pwd)
: "${BLOOD_SRC:?a local Blood clone with both Android pins}"
tmp=$(mktemp -d "${1:-${TMPDIR:-/tmp}}/android-pins.XXXXXXXX")
trap 'rm -rf "$tmp"' EXIT
mkdir "$tmp/bin"
ln -s "$(command -v git)" "$tmp/bin/git"
legacy=ee1454eaf861a7956f04b145400d20c8ee45ae11
current=8b779f4796dade785e983df850c5f551dbc0759a
select_pin() (
    PATH=$tmp/bin
    unset VB_BLOOD UI_REV UI_TREE
    VB_BLOOD=${1:-} UI_REV=${2:-} UI_TREE=${3:-}
    . "$here/../toolkit.sh"
    echo "$UI_REV"
)
# No compiler required for separate Java staging.
test "$(select_pin)" = "$legacy"
test "$(select_pin 0.0.25)" = "$legacy"
cat > "$tmp/bin/blood" <<'SH'
#!/bin/sh
test "$1" = --version && test "$BLOOD_TOOLCHAIN_AUTO" = 0 && test "$BLOOD_OFFLINE" = 1 || exit 1
echo "$VERSION"
SH
chmod +x "$tmp/bin/blood"
export VERSION='blood 0.0.25 (store vintage #e480e909)'
test "$(select_pin)" = "$current"
test "$(select_pin 0.0.25)" = "$current"
test "$(select_pin '' "$legacy")" = "$legacy"
test "$(select_pin '' "$legacy" 1)" = "$(git -C "$BLOOD_SRC" rev-parse HEAD)"
test "$(select_pin 0.0.23)" = "$current"
export VERSION='blood 0.0.23 (#304e45c1, store vintage #ce5d0f30)'
test "$(select_pin)" = "$legacy"
test "$(select_pin '' "$current")" = "$current"
export VERSION='blood 0.0.250 (store vintage #unknown)'
test "$(select_pin)" = "$legacy"
echo "Android toolkit selection passed"
