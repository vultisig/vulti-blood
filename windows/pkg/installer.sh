#!/bin/bash
# installer.sh VULTI.EXE SYMBOLS.OTF OUT.exe [VERSION]      the installer, by NSIS 3.09 on Linux. Unsigned.
set -eu; here=$(cd "$(dirname "$0")" && pwd); exe=$(realpath "$1") sym=$(realpath "$2") out=$(realpath -m "$3") v=${4:-$(sed -n 's/^pub const VERSION: str = "\(.*\)"$/\1/p' "$here/../ui_shell/host_win.blood")}
w=$(mktemp -d); cp "$exe" "$w/vulti.exe"; cp "$sym" "$w/symbols.otf"; cp "$here/vulti.ico" "$w/vulti.ico"; cp "${HELPERS:?the folder of windows/ui_shell/helpers.sh}"/vulti-{native-host,mcp}.exe "$w/"; cp "${LICENSE:?the text of the licence}" "$w/LICENSE.txt"
makensis -V2 -NOCD "-DFROM=$w" "-DICON=$w/vulti.ico" "-DOUT=$out" "-DVERSION=$v" "$here/installer.nsi"; ls -l "$out"
