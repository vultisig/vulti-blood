# probe_workspace DIR: the probe beside the toolkit packages it needs, as one workspace.
probe_workspace() {
    (cd "$BLOOD_SRC" && tar -cf - pkg/abi pkg/ui) | tar -xf - -C "$1"
    # The toolkit's own tests, and the one package that only they want, are left out.
    find "$1/pkg" -name '*_tests.blood' -delete
    for p in abi ui ui/authority ui/doc ui/handoff ui/render_plan ui/tokens; do
        f=$1/pkg/$p/package.blood
        grep -vE 'test_deps:|name: "tests"' "$f" > "$f.new" && mv "$f.new" "$f"
    done
    cp -R "$here/probe" "$1/uisec"; cp "$here/../../harness-kit/wipe/vb_scan.h" "$1/uisec/mac/"
    cp -R "$here/cost" "$1/cost"
    # A toolkit without the secure pieces, to compare with: only the plain half of `cost`.
    if [ ! -f "$1/pkg/ui/secret.blood" ]; then
        rm "$1/cost/secret.blood" "$1/cost/editor.blood"
        echo 'Workspace { members: ["pkg/abi", "pkg/ui", "pkg/ui/authority", "pkg/ui/doc", "pkg/ui/handoff", "pkg/ui/render_plan", "pkg/ui/tokens", "cost"] }' > "$1/workspace.blood"
        return 0
    fi
    echo 'Workspace { members: ["pkg/abi", "pkg/ui", "pkg/ui/authority", "pkg/ui/doc", "pkg/ui/handoff", "pkg/ui/render_plan", "pkg/ui/tokens", "uisec", "cost"] }' > "$1/workspace.blood"
}
