#!/bin/sh
# Runs the two probe programs, as built, with every command they have, and fails if one answers with its help text. This is
# what the first Mac run was missing: every command printed the help.
#   BLOOD_SRC=<clone of vultisig/blood that has release/pins' BLOOD_UI> mac/ui-shell/commands.sh
# On Linux, where the programs are built over stand-ins for Apple's functions that all answer 0: a Mac that has nothing. So a
# command may say "no" to everything here; that it is the right command is what is looked at. No command is left out: the list
# is read from the sources.
#   mac/ui-shell/commands.sh PROGRAM MAIN.blood NAME...   runs only those commands of a program that is built already (a Mac's)
set -eu
here=$(cd "$(dirname "$0")" && pwd); root=$(cd "$here/../.." && pwd)
bad=0
# A Mac has no `timeout`; nothing that waits is run there.
limit=; ! command -v timeout > /dev/null || limit="timeout 60"
# PROGRAM NAME: the help is the only line that begins with "one of:", and exit 2 is the help's alone.
try() {
    p=$1; name=$2; shift 2
    code=0; said=$($limit "$p" "$name" "$@" 2>&1 < /dev/null) || code=$?
    if [ $code = 2 ] || [ $code = 124 ] || [ $code -ge 126 ] || printf '%s\n' "$said" | grep -q '^one of:' || [ -z "$said" ]; then
        echo "$name: WRONG (exit $code): $(printf '%s' "$said" | head -c 200)"; bad=1
    else echo "$name: runs"; fi
}
names() { sed -n '/match which {/,/_ =>/p' "$1" | grep -oE '^ *"[a-z-]+" =>' | grep -oE '[a-z-]{2,}'; }
if [ $# -ge 3 ]; then
    p=$1; m=$2; shift 2
    for n in "$@"; do names "$m" | grep -qx -- "$n" || { echo "$n: is no command"; exit 1; }; try "$p" "$n"; done
    exit $bad
fi
[ "$(uname -s)" = Linux ] || { echo "commands: on a Mac, name the program, its main.blood and the commands" >&2; exit 1; }
: "${BLOOD_SRC:?a clone of vultisig/blood}"
export BLOOD_TOOLCHAIN_AUTO=0 BLOOD_OFFLINE=1
w=$(mktemp -d); trap 'rm -rf "$w"' EXIT
git -C "$BLOOD_SRC" archive "$(sed -n 's/^BLOOD_UI=//p' "$root/release/pins")" pkg/objc | tar -xf - -C "$w"
cp -r "$root/blood/ui_shell" "$root/blood/ui_keys" "$w/"
echo 'Workspace { members: ["pkg/objc", "ui_shell", "ui_keys"] }' > "$w/workspace.blood"
# Apple's functions may be called here, and each package brings its stand-ins.
sed -i '/@target(os: "macos")/d' "$w"/pkg/objc/*.blood "$w"/ui_shell/*.blood "$w"/ui_keys/*.blood
# Linux has a dlsym, but not the Mac's handle for "every library".
sed -i 's/"dlsym"/"stand_in_dlsym"/' "$w"/ui_shell/*.blood
# The compiler puts a trap in place of the Objective-C runtime's own functions here, so they get other names.
for f in "$w"/pkg/objc/*_tests.blood; do echo "namespace objc" > "$f"; done
sed -i -E 's/"(objc|sel)_([A-Za-z*]+)"/"stand_in_\1_\2"/' "$w"/pkg/objc/*.blood
cp "$here/dispatch.c" "$w/ui_shell/"
python3 - "$w" <<'PY'
import ctypes, glob, re, sys
w = sys.argv[1]; libc = ctypes.CDLL(None)
# Those that dispatch.c has.
done = set(re.findall(r"\b(dispatch_\w+)\(", open(f"{w}/ui_shell/dispatch.c").read()))
# What Apple promises never to be nothing.
HANDLES = {"stand_in_objc_autoreleasePoolPush", "stand_in_sel_registerName"}
for d in ("pkg/objc", "ui_shell", "ui_keys"):
    names = set()
    for f in glob.glob(f"{w}/{d}/*.blood"):
        if not f.endswith(("_tests.blood", "package.blood")):
            text = open(f).read()
            names |= set(re.findall(r' = "([A-Za-z_]\w*)"', text))
            if d == "pkg/objc": names |= {"_dispatch_main_q", "objc_msgSend", "_NSConcreteStackBlock", "objc_opt_class"}
            names |= {"OBJC_CLASS_$_" + c for c in re.findall(r'@objc_class\("(\w+)"\)', text)}
    names = {n for n in names if n not in done and not hasattr(libc, n)}; done |= names
    open(f"{w}/{d}/stand_ins.c", "w").write("".join(
        f"long {n}[8];\n" if n.startswith(("OBJC_CLASS", "_NSConcrete", "_dispatch_main")) else f"long {n}(void) {{ return {8 if n in HANDLES else 0}; }}\n" for n in sorted(names)))
    p = open(f"{w}/{d}/package.blood").read()
    p = p.replace("    ffi: Ffi {\n", '    ffi: Ffi {\n        linux: Link { c_sources: ["stand_ins.c"%s], ld_flags: ["-pthread"] }\n' % (', "dispatch.c"' if d == "ui_shell" else ""), 1)
    open(f"{w}/{d}/package.blood", "w").write(p)
PY
cd "$w"
blood build ui_shell.main --release -o "$w/shell"
blood build ui_keys.main --release -o "$w/keys"
for n in $(names ui_shell/main.blood); do
    # The sockets: a folder that is not there, so that nothing waits.
    case "$n" in peer-serve|peer-call|door|account-door) try "$w/shell" "$n" "$w/none/none/s" /bin/ls x ;; qr|cryptokit|picture|page|judge) try "$w/shell" "$n" /none /none ;; *) try "$w/shell" "$n" ;; esac
done
for n in $(names ui_keys/main.blood); do case "$n" in move) try "$w/keys" move "$w/m" G ;; *) try "$w/keys" "$n" ;; esac; done
# The threads of `jobs` are real here too: nothing else in that command asks Apple anything.
if "$w/shell" jobs 2>&1 | grep ': no$'; then echo "jobs: WRONG"; bad=1; else echo "jobs: every answer came, once"; fi
# And the help itself, or the test could not fail.
for p in shell keys; do code=0; "$w/$p" no-such-command 2>&1 | grep -q '^one of:' || { echo "$p: no help text"; bad=1; }; done
exit $bad
