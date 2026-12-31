#!/bin/sh
# run.sh <work folder of setup.sh> <upgrade|logs|flows> <versions, comma> <seeds from-to> [logins]
# Stops where the Blood core is one of the versions and W/blood/core is not of the sources and the compiler of now: setup.sh makes it anew.
# EDITED=1: broken.sh means it.
set -eu
w=$(cd "$1" && pwd); mode=$2; shift 2; [ ! -f /opt/vt/env.sh ] || . /opt/vt/env.sh
# These take the Blood core without its name.
case "$mode ,$*," in upgrade\ *|kinds\ *|large\ *|*[,\ ]blood[,\ ]*) [ -n "${EDITED:-}" ] || "$(dirname "$0")/../../mac/blood-ffi/build.sh" --is-fresh "$w/blood/core" ;; esac
unset JAVA_TOOL_OPTIONS _JAVA_OPTIONS
VULTI_CLOCK=$(mktemp); export VULTI_CLOCK; head -c 16 /dev/zero > "$VULTI_CLOCK"; trap 'rm -f "$VULTI_CLOCK"' EXIT
LD_PRELOAD=$w/clock.so java -Xmx${HEAP:-3g} -Xss8m -Dvulti.clock="$VULTI_CLOCK" ${JNA_PATH:+-Djna.library.path="$JNA_PATH"} -cp "$w/jars/run.jar:$w/lib/zxing-core-3.5.3.jar:$w/jars/shared:${JNA:-/opt/vt/jna-5.17.0.jar}:${I18N:-$w/pin/i18n}" UpgradeKt $mode "$w" "$@"
