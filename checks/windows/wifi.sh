#!/bin/bash
# wifi.sh VULTI N PROGRAM      the profile of a Wi-Fi network (windows/ui_shell/wifi_win.blood) beside the released app's own WlanProfile, for N made-up networks. PROGRAM:
# a script that starts keys-port.exe under Wine. VULTI, KOTLIN: as reminder.sh.
set -eu; here=$(cd "$(dirname "$0")" && pwd); v=$1 n=$2 p=$3 K=${KOTLIN:-/opt/win/dl/kotlin}; t=$(mktemp -d); trap 'rm -r "$t"' EXIT; cp=$(ls "$K"/*.jar | paste -sd:); d=$v/desktop/src/main/kotlin/com/vulti/desktop/platform
{ echo 'package com.vulti.desktop.platform.windows'; sed -n '/^class WifiNetwork/p' "$d/Platform.kt"; sed -n '/^object WlanProfile/,/^}/p' "$d/windows/WindowsWifi.kt"; } > "$t/Profile.kt"
java -cp "$cp" org.jetbrains.kotlin.cli.jvm.K2JVMCompiler -no-stdlib -no-reflect -cp "$K/$(cd "$K"; ls kotlin-stdlib*.jar)" -d "$t/k" "$t/Profile.kt" "$here/Profiles.kt" 2>&1 | grep -E 'error' || true
java -cp "$t/k:$cp" com.vulti.desktop.platform.windows.ProfilesKt 7 "$n" > "$t/want"; cut -f1-3 "$t/want" > "$t/in"; "$p" wifi "Z:$t/in" 2> /dev/null | tr -d '\r' > "$t/got"
[ "$(wc -l < "$t/got")" = "$n" ] || { echo "$(wc -l < "$t/got") answers of $n"; exit 1; }
b=$(paste "$t/want" "$t/got" | awk -F'\t' '$4 != $5' | wc -l); echo "$n networks, $b wrong"; [ "$b" = 0 ]
