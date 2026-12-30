#!/bin/sh
# once.sh [scratch-parent]      the window over a form ends once. Android 14 sends the answer of a finished one again with each `finish`, and an AutoFill
# answer can be sent once: the second `finish` ended the whole app. The real `onStop`, over an Activity that refuses a second one as Android does.
set -eu
here=$(cd "$(dirname "$0")" && pwd)
tmp=$(mktemp -d "${1:-${TMPDIR:-/tmp}}/once.XXXXXXXX")
trap 'rm -rf "$tmp"' EXIT
{
    echo 'class Activity { boolean done, turning; void onStop() {} boolean isFinishing() { return done; } boolean isChangingConfigurations() { return turning; }'
    echo '    void finish() { if (done) throw new IllegalStateException("sent twice"); done = true; } }'
    echo 'class Once extends Activity {'
    grep '@Override protected void onStop()' "$here/../java/com/vulti/blood/FillActivity.java"
    cat <<'JAVA'
    public static void main(String[] args) {
        Once answered = new Once(); answered.finish(); answered.onStop();
        Once left = new Once(); left.onStop(); assert left.done;
        Once turned = new Once(); turned.turning = true; turned.onStop(); assert !turned.done;
        System.out.println("A window over a form ends once: answered, left and turned");
    }
}
JAVA
} > "$tmp/Once.java"
cd "$tmp"; javac -nowarn Once.java; java -ea Once
