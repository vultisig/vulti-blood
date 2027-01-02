#!/bin/sh
# unfocused.sh [scratch-parent]      a password that is shown is covered as the window loses the focus, for the app switcher shows the live window: the real
# `onWindowFocusChanged` of Main.java says so once per loss and never as it gains it, and the shell's answer to that word is `App.cover_secrets`.
set -eu
here=$(cd "$(dirname "$0")/.." && pwd)
d=$(mktemp -d "${1:-${TMPDIR:-/tmp}}/unfocused.XXXXXXXX"); trap 'rm -rf "$d"' EXIT
line=$(grep '@Override public void onWindowFocusChanged(boolean on)' "$here/java/com/vulti/blood/Main.java") || { echo "unfocused.sh: the window's focus is not heard: a shown password is in the app switcher" >&2; exit 1; }
n=$(sed -n 's/.*[ ,]UNFOCUSED = \([0-9]*\)[,;].*/\1/p' "$here/java/com/vulti/blood/Phone.java")
[ -n "$n" ] && grep -qxF "pub const UNFOCUSED: i32 = $n" "$here/phone.blood" || { echo "unfocused.sh: the two sides have another number for it" >&2; exit 1; }
[ "$(grep -c "^pub const [A-Z]*: i32 = $n\$" "$here/phone.blood")" = 1 ]
grep -qxF '            app.phone.UNFOCUSED => d.front.s.cover_secrets()' "$here/entry.blood"
{
    echo 'class Window { int heard; public void onWindowFocusChanged(boolean on) { heard++; } }'
    echo "class Phone { static final int UNFOCUSED = $n; static int told; static boolean tell(int what) { assert what == UNFOCUSED; told++; return true; } }"
    echo 'class Unfocused extends Window {'; printf '%s\n' "$line"
    cat <<'JAVA'
    public static void main(String[] a) {
        Unfocused w = new Unfocused();
        w.onWindowFocusChanged(true); assert Phone.told == 0 && w.heard == 1;
        w.onWindowFocusChanged(false); assert Phone.told == 1 && w.heard == 2;
        w.onWindowFocusChanged(true); w.onWindowFocusChanged(false); assert Phone.told == 2 && w.heard == 4;
        System.out.println("A window that loses the focus: what is shown of a secret is covered, once each time");
    }
}
JAVA
} > "$d/Unfocused.java"
cd "$d"; javac -nowarn Unfocused.java; java -ea Unfocused
