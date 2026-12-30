#!/bin/sh
# Exercise the Activity with recording JVM stand-ins, without Android or JNI.
set -eu
here=$(cd "$(dirname "$0")" && pwd)
python3 - "$here/../AndroidManifest.xml" <<'PYTHON'
import sys
import xml.etree.ElementTree as xml

root = xml.parse(sys.argv[1]).getroot()
android = "{http://schemas.android.com/apk/res/android}"
activity = root.find("application/activity")
assert activity.get(android + "exported") == "false"
assert activity.get(android + "enableOnBackInvokedCallback") == "true"
assert root.find("uses-sdk").get(android + "minSdkVersion") == "28"
assert root.find("uses-sdk").get(android + "targetSdkVersion") == "36"
assert root.find("application").get(android + "extractNativeLibs") == "false"
assert root.find("application").get(android + "allowBackup") == "false"
assert activity.find("intent-filter") is None
assert all(not node.tag.startswith("uses-permission") for node in root)
PYTHON
d=$(mktemp -d)
trap 'rm -rf "$d"' EXIT
mkdir -p "$d/android/app" "$d/android/view" "$d/android/os" "$d/android/widget" "$d/org/bloodlang/ui"
cp "$here/../java/org/vulti/watchpreview/PreviewActivity.java" "$here/Lifecycle.java" "$d/"
cat > "$d/android/app/Activity.java" <<'JAVA'
package android.app;
import android.widget.FrameLayout;
public class Activity {
    public FrameLayout content;
    private boolean focus;
    protected void onCreate(android.os.Bundle state) {}
    protected void onResume() {}
    protected void onPause() {}
    protected void onStop() {}
    protected void onDestroy() {}
    public void onWindowFocusChanged(boolean v) { focus = v; }
    public boolean hasWindowFocus() { return focus; }
    public void setContentView(FrameLayout root) { content = root; }
    public boolean dispatchKeyEvent(android.view.KeyEvent event) { return false; }
    public Activity getWindow() { return this; }
    public void setDecorFitsSystemWindows(boolean fits) {}
}
JAVA
echo 'package android.os; public class Build { public static class VERSION { public static int SDK_INT = 35; } }' > "$d/android/os/Build.java"
echo 'package android.os; public class Bundle {}' > "$d/android/os/Bundle.java"
cat > "$d/android/view/KeyEvent.java" <<'JAVA'
package android.view;
public record KeyEvent(int getKeyCode, int getAction, int getRepeatCount) {
    public static final int KEYCODE_1 = 8, KEYCODE_5 = 12, ACTION_DOWN = 0;
}
JAVA
cat > "$d/android/widget/FrameLayout.java" <<'JAVA'
package android.widget;
import org.bloodlang.ui.BloodView;
public class FrameLayout {
    public BloodView child;
    public FrameLayout(android.app.Activity owner) {}
    public int getChildCount() { return child == null ? 0 : 1; }
    public void addView(BloodView v) { if (child != null) throw new AssertionError(); child = v; }
    public void removeAllViews() { child = null; }
}
JAVA
cat > "$d/org/bloodlang/ui/BloodView.java" <<'JAVA'
package org.bloodlang.ui;
public class BloodView {
    public enum Blending { SRGB }
    public boolean save = true, parentSave = true, boost = true, focus;
    public byte[] initial;
    public BloodView(android.app.Activity owner, Blending b) {}
    public void setBoostAnimations(boolean v) { boost = v; }
    public void setSaveEnabled(boolean v) { save = v; }
    public void setSaveFromParentEnabled(boolean v) { parentSave = v; }
    public void setInitialSnapshot(byte[] state) { initial = state.clone(); }
    public boolean requestFocus() { return focus = true; }
}
JAVA
(cd "$d" && java -m jdk.compiler/com.sun.tools.javac.Main -encoding UTF-8 -source 17 -target 17 -nowarn -d . *.java android/*/*.java org/bloodlang/ui/*.java)
java -cp "$d" org.vulti.watchpreview.Lifecycle
