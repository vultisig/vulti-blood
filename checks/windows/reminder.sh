#!/bin/bash
# reminder.sh VULTI N      when the daily reminder is shown: windows/ui_shell/c/system.c under Wine against the released app's Reminder.kt, N made-up times in
# each of six time zones. VULTI: the released app's sources at the pin. KOTLIN: a folder with the Kotlin compiler's jars (reports/windows/tools.md). WIN: as core.sh. BREAK: a sed line that
# damages the copy that is tried.
set -eu; here=$(cd "$(dirname "$0")" && pwd); v=$1 n=$2 W=${WIN:-/opt/win} K=${KOTLIN:-/opt/win/dl/kotlin}; CC=$here/../../windows/pkg/toolchain/cc.sh
t=$(mktemp -d); trap 'rm -r "$t"' EXIT; cp=$(ls "$K"/*.jar | paste -sd:); k=$v/desktop/src/main/kotlin/com/vulti/desktop/core/Reminder.kt
echo 'package com.vulti.engine
fun trn(n: Int, s: String) = s' > "$t/Trn.kt"
java -cp "$cp" org.jetbrains.kotlin.cli.jvm.K2JVMCompiler -no-stdlib -no-reflect -cp "$K/$(cd "$K"; ls kotlin-stdlib*.jar)" -d "$t/k" "$k" "$here/Reminders.kt" "$t/Trn.kt" 2>&1 | grep -E 'error' || true
sed "${BREAK:-}" "$here/../../windows/ui_shell/c/system.c" > "$t/system.c"
"$CC" --target=x86_64-pc-windows-msvc -O2 -fms-runtime-lib=dll -Wno-everything -I"$t" -c -o "$t/r.obj" "$here/reminder.c"
"$CC" --target=x86_64-pc-windows-msvc -fms-runtime-lib=dll -fuse-ld=lld -Wl,/NODEFAULTLIB:libcmt "$t/r.obj" -o "$t/r.exe" -luser32 -ldwmapi -lole32 -lshell32 -lshlwapi -lsecur32 -lwtsapi32 -luuid -ladvapi32 -lkernel32 -llegacy_stdio_definitions -lmsvcrt -lucrt -lvcruntime
bad=0 all=0 shown=0; for z in Europe/Berlin America/New_York Asia/Tokyo Australia/Sydney Asia/Kolkata UTC; do
    java -cp "$t/k:$cp" com.vulti.desktop.core.RemindersKt $z 7 "$n" 2>/dev/null > "$t/want"
    cut -d' ' -f1-3 "$t/want" > "$t/in"; WINEPREFIX=$W/wineui2 WENV="TZ=$z" "$W/wine.sh" "$t/r.exe" < "$t/in" 2>/dev/null | tr -d '\r' > "$t/got"
    d=$(paste -d' ' "$t/want" "$t/got" | awk '$4 != $5' | tee -a "${WRONG:-/dev/null}" | wc -l); s=$(awk '$4 == 1' "$t/want" | wc -l)
    [ "$(wc -l < "$t/got")" = "$n" ] || { echo "$z: $(wc -l < "$t/got") answers of $n"; d=$n; }; echo "$z: $n times, $s shown, $d wrong"; bad=$((bad + d)); done
echo "$bad wrong"; [ $bad = 0 ]
