#!/bin/sh
# build.sh <work folder> [versions]: Driver.kt over each version's engine jar, and the controller.
set -eu
cd "$(dirname "$0")"; w=$1; shift; [ $# -gt 0 ] || set -- pin v26.6 v26.7 v26.8 v26.9
kotlinc Upgrade.kt Mixed.kt Folders.kt Kinds.kt Reach.kt Serve.kt -cp "$w/jars/shared:$w/lib/zxing-core-3.5.3.jar" -nowarn -include-runtime -d "$w/jars/run.jar" & r=$!
for v in "$@"; do [ -f "$w/jars/$v-desk.jar" ] || [ ! -d "$w/$v" ] || ./jar.sh desk "$w/$v" "$w/jars/$v.jar" "$w/jars/$v-desk.jar"; ./jar.sh driver "$w/jars/$v.jar" "$w/jars/shared" "$w/jars/$v-driver.jar"; done
wait $r
