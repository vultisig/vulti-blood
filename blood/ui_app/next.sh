#!/bin/sh
# What the fork's next compiler (0.0.25, vulti/all-0.0.25) refuses in the app that 0.0.23 lets through: above all `for b in all { let x = b; x.zeroize() }`,
# or the same in a `match` or `if .. is` over a value that is borrowed or used later. It wipes a copy and leaves the secret where it is.
# It does not see all: a function that calls a refused one, directly or through others, is not looked at, so next.known hides what lies above its
# functions and has to become empty; and `let x = all[0]; x.zeroize()` wipes a copy too, which no compiler refuses: that one is looked for as text. A check of the sources alone: nothing is built or run with it, and it proves no wipe.
#   next.sh <a workspace of its own; it is made anew>
# Exit 0: nothing but the functions in next.known, which is only ever to shrink. 1: something else is refused. 2: it could not be asked.
# The first time it builds that compiler and its std, by reports/fork/fork-0.0.25 (ten minutes on 4 cores, 1.5 GB in VB_NEXT, by default
# ~/.cache/vulti-blood-0.0.25), out of the clone and the 0.0.23 that are here where they are; after that a check takes two to three minutes.
# A whole push on 4 cores, 2026-12-27: 12 minutes with it built, 23 when it was built on the way.
set -u
here=$(cd "$(dirname "$0")" && pwd); root=$(git -C "$here" rev-parse --show-toplevel); ws=${1:?the workspace}
fork=$root/reports/fork/fork-0.0.25
R=${VB_NEXT:-$HOME/.cache/vulti-blood-0.0.25}; export R
AT=f81cf33ecc0d7737615fbbd2ed188653fbaedafd
SUM=901550667b71c4a25b0743aa76d84d9d26749fe4d80606a19601909ff6b6fd68
ask() { echo "next: $1" >&2; exit 2; }
if [ ! -x "$R/fork/blood" ]; then
    echo "next: the 0.0.25 compiler is built once, in $R" >&2
    mkdir -p "$R/seed" "$R/fork"
    b=$(command -v blood || true)
    if [ ! -e "$R/seed/blood" ] && [ -n "$b" ]; then case $("$b" --version) in *0.0.23*) ln -s "$b" "$R/seed/blood" ;; esac; fi
    # A clone does not bring what no branch of a shallow one holds: that commit is asked for by its name. One that a run left half done is mended too.
    if git -C "${BLOOD_SRC:-/}" cat-file -e "$AT" 2> /dev/null; then
        [ -d "$R/src-fork" ] || git clone -q --no-checkout "$BLOOD_SRC" "$R/src-fork"
        git -C "$R/src-fork" cat-file -e "$AT" 2> /dev/null || git -C "$R/src-fork" fetch -q --update-shallow "$(cd "$BLOOD_SRC" && pwd)" "$AT"
        git -C "$R/src-fork" checkout -q "$AT"
    fi
    bash "$fork/setup.sh" fork > "$R/setup.out" 2>&1 || { tail -5 "$R/setup.out" >&2; rm -f "$R/fork/blood"; ask "it could not be built ($R/setup.out)"; }
fi
[ "$(git -C "$R/src-fork" rev-parse HEAD)" = "$AT" ] || ask "$R/src-fork is not at $AT"
# The toolkit that workspace.sh takes with this compiler, not the older PIN= beside it: app-check.sh wants it there. That commit alone, out of the clone that is here. A clone made without its old files
# (`--filter=blob:none`) has that one's, since it is checked out, and what is between can come neither from it nor from GitHub.
pin=$(sed -n "s/.*'blood 0\.0\.25 '\*) PIN=\([0-9a-f]*\).*/\1/p" "$here/workspace.sh")
[ ${#pin} = 40 ] || ask "workspace.sh names no toolkit for 0.0.25"
if ! git -C "$R/src-fork" cat-file -e "$pin" 2> /dev/null && git -C "${BLOOD_SRC:-/}" cat-file -e "$pin" 2> /dev/null; then
    git -C "$R/src-fork" fetch -q --update-shallow --depth 1 "$(cd "$BLOOD_SRC" && pwd)" "$pin" || ask "the toolkit at $pin does not come out of $BLOOD_SRC"
fi
# The same bytes wherever it is built, on Linux for x86-64.
if [ "$(uname -sm)" = "Linux x86_64" ] && [ "$(sha256sum < "$R/fork/blood" | cut -c1-64)" != $SUM ]; then ask "$R/fork/blood is not the compiler it should be"; fi
rm -rf "$ws"
# A gate that itself runs on 0.0.25 or later has had these refusals from its own `blood check`, and the app is written for that compiler's toolkit: only the text is
# looked for then. The 0.0.25 compiler is still built above, for the iPhone's types (others.sh).
case $(BLOOD_OFFLINE=1 BLOOD_TOOLCHAIN_AUTO=0 blood --version) in
    'blood 0.0.2'[0-4]' '*) bash "$fork/app-check.sh" "$ws" "app shell/ui_shell shell/ui_keys" > "$ws.said" 2>&1; code=$? ;;
    *) echo "next: the gate's own compiler refuses what 0.0.25 does; the text is looked at"; mkdir -p "$(dirname "$ws")"; echo "ok: check" > "$ws.said"; code=0 ;;
esac
python3 - "$ws.said" "$code" "$here/next.known" "$here" "$here/../ui_shell" "$here/../ui_keys" "$here/../helpers" <<'P'
import re, sys
said, code, known = open(sys.argv[1]).read(), int(sys.argv[2]), open(sys.argv[3]).read()
known = {l.split("#")[0].strip() for l in known.splitlines()} - {""}
found = {}
for l in said.splitlines():
    if not re.match(r"\[\w+\] ", l): continue
    # "... (package:the.function) at file:line:column (expr n)"; a name that is not found in it is told with its file.
    m = re.search(r" at (\S+):\d+:\d+(?: \(expr \d+\))?$", l)
    f = re.search(r"\((?:\w+:)?(app|ui_shell|ui_keys|mac|[a-z0-9_]+)(\.[^()]*)\)$", l[:m.start()]) if m else None
    found.setdefault(f[1] + f[2] if f else m[1] if m else l[:200], l)
if code and not found: sys.exit(print("next: it could not be asked:\n" + said[-1500:]) or 2)
if not code and "ok: check" not in said: sys.exit(print("next: no answer:\n" + said[-1500:]) or 2)
new = [k for k in found if k not in known]
for k in new: print("next: refused by 0.0.25: " + found[k][:500])
for k in sorted(known - set(found)): print(f"next: {k} is refused no more: take it out of next.known")
print(f"next: {len(found)} functions refused, {len(new)} of them new" + ("; what calls them was NOT looked at" if found else ""))
# `let x = <something>[i]` alone, and x wiped in the same function: a copy is. A clone that is wiped is meant so, and a slice cannot be wiped.
import pathlib
blind = 0
for folder in sys.argv[4:]:
    for f in sorted(pathlib.Path(folder).rglob("*.blood")):
        t = f.read_text()
        for m in re.finditer(r"\blet (\w+)(?:: [^=\n]+)? = [\w.()]+\[(?![^\]\n]*\.\.)[^\]\n]+\](?=\s*(?:;|\n|\}))", t):
            rest = t[m.end():]
            end = re.search(r"\n(?:\}|(?:pub )?fn |test \")", rest)
            x = m[1]
            if re.search(rf"\b{x}(?:\.\w+)*\.(?:zeroize|wipe)\(|(?:zeroize|volatile_zero|wipe\w*)\(mut {x}\b", rest[:end.start() if end else None]):
                blind += 1; print(f"next: a copy is wiped: {f}:{t.count(chr(10), 0, m.start()) + 1}: {m[0]}")
sys.exit(1 if new or blind else 0)
P
exit $?
