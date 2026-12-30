# probe_workspace DIR: the probe beside the toolkit packages it needs, as one workspace.
probe_workspace() {
    (cd "$BLOOD_SRC" && tar -cf - pkg/abi pkg/ui) | tar -xf - -C "$1"
    # The toolkit's own tests, and the one package that only they want, are left out.
    find "$1/pkg" -name '*_tests.blood' -delete
    for p in abi ui ui/authority ui/doc ui/handoff ui/render_plan ui/tokens; do
        f=$1/pkg/$p/package.blood
        grep -vE 'test_deps:|name: "tests"' "$f" > "$f.new" && mv "$f.new" "$f"
    done
    cp -R "$here/probe" "$1/uisec"; cp "$here/../../harness/kit/wipe/vb_scan.h" "$1/uisec/mac/"
    cp -R "$here/cost" "$1/cost"
    # A toolkit without the secure pieces, to compare with: only the plain half of `cost`.
    if [ ! -f "$1/pkg/ui/secret.blood" ]; then
        rm "$1/cost/secret.blood" "$1/cost/editor.blood"
        echo 'Workspace { members: ["pkg/abi", "pkg/ui", "pkg/ui/authority", "pkg/ui/doc", "pkg/ui/handoff", "pkg/ui/render_plan", "pkg/ui/tokens", "cost"] }' > "$1/workspace.blood"
        return 0
    fi
    echo 'Workspace { members: ["pkg/abi", "pkg/ui", "pkg/ui/authority", "pkg/ui/doc", "pkg/ui/handoff", "pkg/ui/render_plan", "pkg/ui/tokens", "uisec", "cost"] }' > "$1/workspace.blood"
}

# notes_workspace DIR: the programs of notes_cost, with the app's rules for a note and notes made up from note_check.py.
notes_workspace() {
    probe_workspace "$1"; cp -R "$here/notes_cost" "$1/notes"
    sed 's/^namespace app.note_text/namespace notes.note_text/' "$here/../ui_app/core/note_text.blood" > "$1/notes/note_text.blood"
    sed 's/"uisec", "cost"/"notes"/' "$1/workspace.blood" > "$1/w.new" && mv "$1/w.new" "$1/workspace.blood"
    python3 - "$here/../ui_app" > "$1/notes/made.blood" <<'PY'
import random, sys
sys.path.insert(0, sys.argv[1]); sys.dont_write_bytecode = True
from note_check import PARTS
r = random.Random(1); n = ["".join(r.choice(PARTS) for _ in range(r.randint(0, 14))) for _ in range(4000)]
q = lambda c: c if " " <= c <= "~" and c not in '"\\$' else "\\u{%x}" % ord(c)
print('namespace notes.made\npub const NOTES: str = "' + "".join(map(q, "\x01".join(n))) + '"')
PY
}
