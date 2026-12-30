#!/bin/sh
# run.sh <work folder of setup.sh> <upgrade|logs|flows> <versions, comma> <seeds from-to> [logins]
set -eu
w=$(cd "$1" && pwd); mode=$2; shift 2; [ ! -f /opt/vt/env.sh ] || . /opt/vt/env.sh
unset JAVA_TOOL_OPTIONS _JAVA_OPTIONS
VULTI_CLOCK=$(mktemp); export VULTI_CLOCK; head -c 16 /dev/zero > "$VULTI_CLOCK"; trap 'rm -f "$VULTI_CLOCK"' EXIT
LD_PRELOAD=$w/clock.so java -Xmx${HEAP:-3g} -Xss8m -Dvulti.clock="$VULTI_CLOCK" ${JNA_PATH:+-Djna.library.path="$JNA_PATH"} -cp "$w/jars/run.jar:$w/lib/zxing-core-3.5.3.jar:$w/jars/shared:${JNA:-/opt/vt/jna-5.17.0.jar}:${I18N:-$w/pin/i18n}" UpgradeKt $mode "$w" "$@"
