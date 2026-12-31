#!/bin/sh
# The released app beside this one: a released desktop and phones (the engine and core of the released source, on the JVM) and the Blood app as a program,
# over the messages they really send. MixedTest.kt joins the two: TCP on one side, files in a folder on the other (app.link.Shelf).
#   run.sh <a copy of the released source of its own> <the Blood app> <a new folder> [part of a test's name]
# The copy is written to: MixedTest.kt, the time a link may be silent, and the JDK it is built with (JDK=21). Needs cargo, a JDK, xvfb-run, and once Maven Central.
set -eu
here=$(cd "$(dirname "$0")" && pwd); src=$(cd "$1" && pwd); app=$(realpath "$2"); mkdir -p "$3"; out=$(cd "$3" && pwd); which=${4:-}
t=$src/desktop/src/test/kotlin/com/vulti/desktop/core
cp "$here/MixedTest.kt" "$t/"
# The Blood app says something every 20 s, as the released one does; the released tests wait 5 s alone.
sed -i 's/helloTimeoutMs = 5_000, pingMs = 300, deadMs = 5_000/helloTimeoutMs = 20_000, pingMs = 5_000, deadMs = 50_000/' "$t/TestSupport.kt"
sed -i "s/jvmToolchain([0-9]*)/jvmToolchain(${JDK:-21})/" "$src/desktop/build.gradle.kts"
(cd "$src" && CARGO_TARGET_DIR=$src/target cargo build --locked -p vulti-ffi)
cd "$src/desktop"; MIX_DIR=$out MIX_UI=$app xvfb-run -a ./gradlew --no-daemon -Pvulti.rust=on test --tests "*MixedTest.${which}*" --rerun -i > "$out/log.txt" 2>&1 && good=0 || good=1
grep -E "^ *(TODAY|MIXED|RESULT)|PASSED|FAILED|Error|^e: " "$out/log.txt" || true
# How many ran: an empty run is no pass.
ran=$(sed -n 's/.*<testsuite [^>]*tests="\([0-9]*\)" skipped="\([0-9]*\)" failures="\([0-9]*\)" errors="\([0-9]*\)".*/\1 ran, \2 skipped, \3 failed, \4 broke off/p' "$src"/desktop/build/test-results/test/*MixedTest.xml)
echo "mixed: ${ran:-none ran}"; case "$ran" in ''|0*) exit 1 ;; esac
exit $good
