#!/bin/sh
# test.sh [FOLDER]      what of the Android app runs on Linux: the sheet over another app, on blood/ui_app's own test vault, and the rules of forms on the JVM.
# Needs what blood/ui_app/workspace.sh needs (BLOOD_SRC, BLOOD_STD_STORE), javac and java, and ANDROID_HOME for the names of Android's classes.
set -eu
here=$(cd "$(dirname "$0")" && pwd); root=$here/../../..; ws=${1:-$(mktemp -d)}
VB_FOR=android "$root/blood/ui_app/workspace.sh" "$ws"; ws=$(cd "$ws" && pwd)
patch -d "$ws/app" -p1 -s < "$here/../phone.patch"
cp "$here/../sheet.blood" "$here/../passkeys.blood" "$here/phone_stand.blood" "$ws/app/core/"; cp "$here/sheet_tests.blood" "$ws/app/tests/"
(cd "$ws" && blood test app -k "over another app" < /dev/null)
c=$(mktemp -d); pf=$(ls -d "$ANDROID_HOME"/platforms/android-3* | tail -n 1)
javac -nowarn -encoding UTF-8 -cp "$pf/android.jar" -d "$c" "$here/../java/com/vulti/blood/Form.java" "$here/FormTest.java"
java -cp "$c:$pf/android.jar" com.vulti.blood.FormTest
