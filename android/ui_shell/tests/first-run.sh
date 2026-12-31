#!/bin/sh
# first-run.sh [scratch-parent]      what says that the app has run here before: a file with something in it, or a folder. An empty file does not: a test
# lays its marker before the first start, and the app may not know that marker by its name (release/forbidden.tsv). The real `holds`.
set -eu
here=$(cd "$(dirname "$0")" && pwd)
tmp=$(mktemp -d "${1:-${TMPDIR:-/tmp}}/first-run.XXXXXXXX")
trap 'rm -rf "$tmp"' EXIT
if grep -rn 'local-only' "$here/../java"; then echo 'the app names the tests'"'"' marker' >&2; exit 1; fi
{
    echo 'import java.io.*; import java.util.*; class FirstRun {'
    sed -n '/^    private static boolean holds(File folder)/,/^    }/p' "$here/../java/com/vulti/blood/Phone.java"
    cat <<'JAVA'
    public static void main(String[] a) throws Exception {
        File f = new File(a[0], "folder");
        assert !holds(f);
        assert f.mkdir() && !holds(f);
        assert new File(f, "marker").createNewFile() && !holds(f);
        File sub = new File(f, "settings");
        assert sub.mkdir() && holds(f);
        assert sub.delete() && !holds(f);
        try (FileOutputStream o = new FileOutputStream(new File(f, "identity"))) { o.write(1); }
        assert holds(f);
        System.out.println("An earlier run is told by what it wrote, not by an empty file");
    }
}
JAVA
} > "$tmp/FirstRun.java"
cd "$tmp"; javac -nowarn FirstRun.java; java -ea FirstRun "$tmp"
