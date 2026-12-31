#!/bin/bash
# No test of the library takes an old one: build.sh --is-fresh, and each script that is given libraries, against folders that are not as they should be.
#   mac/blood-ffi/fresh-check.sh <folder with own/ and clang/, as mac/differential/run.sh leaves it>       minutes; needs the pinned blood on PATH
# 31 December 2026: a build that failed left the libraries of before, and run.sh compared those and said "as expected".
# Last, the broken copies: with the question taken out of a script, or a line out of the answer, this has to see it.
set -u
root=$(cd "$(dirname "$0")/../.." && pwd); libs=$(cd "$1" && pwd); t=$(mktemp -d); trap 'rm -rf "$t"' EXIT
# A checkout of its own at the same commit, with what is not committed yet, so that a source can be changed.
git clone -q --shared --no-checkout "$root" "$t/repo"; git -C "$t/repo" checkout -q "$(git -C "$root" rev-parse HEAD)"; c=$t/repo
for f in $(cd "$root" && git diff --name-only HEAD -- mac checks; git ls-files -o --exclude-standard -- mac checks); do cp "$root/$f" "$c/$f"; done
git -C "$c" config user.name check; git -C "$c" config user.email check@invalid
give() { local v; rm -rf "$t/libs"; mkdir "$t/libs"; for v in own clang; do mkdir "$t/libs/$v"; cp "$libs/$v"/{libvulti_blood.a,made-of,vb_mac.h,dispatch.h} "$t/libs/$v/"; done; }
back() { git -C "$c" reset -q --hard "$start"; }
bad=0 n=0
refused() { # <why> <words that have to be said> <command ...>
    n=$((n + 1)); if timeout 120 "${@:3}" > "$t/said" 2>&1; then echo "TAKEN: $1"; bad=1; return 1
    elif ! grep -q "NOT FRESH: $2" "$t/said"; then echo "stopped for another reason: $1: $(tail -1 "$t/said" | cut -c1-160)"; bad=1; return 1; fi; }
ask=("$c/mac/blood-ffi/build.sh" --is-fresh "$t/libs/own" "$t/libs/clang")
all() {
    local v f m
    give; n=$((n + 1)); "${ask[@]}" > "$t/said" 2>&1 || { echo "good libraries refused: $(head -1 "$t/said")"; bad=1; return; }
    for v in own clang; do
        give; rm "$t/libs/$v/libvulti_blood.a"; refused "$v, no library" "it has no library" "${ask[@]}"
        give; : > "$t/libs/$v/libvulti_blood.a"; refused "$v, an empty library" "it has no library" "${ask[@]}"
        give; rm "$t/libs/$v/made-of"; refused "$v, a library of nobody knows what" "nothing says" "${ask[@]}"
        give; printf x >> "$t/libs/$v/libvulti_blood.a"; refused "$v, another library put there" "its library is another" "${ask[@]}"
        give; echo "changed made with --edit" >> "$t/libs/$v/made-of"; refused "$v, a broken copy" "made with --edit" "${ask[@]}"
        give; sed -i 's/^compiler .*/compiler 0000 blood 9.9.9 (#00000000, store vintage #00000000)/' "$t/libs/$v/made-of"; refused "$v, by another compiler" "by another compiler" "${ask[@]}"
    done
    give; echo "// later" >> "$c/blood/genpass/genpass.blood"; git -C "$c" commit -qam later; refused "a port changed since" "made of other sources (ports )" "${ask[@]}"; back
    for f in mac.blood schema/15-log.toml build.sh gather.py dispatch.py; do echo "# later" >> "$c/mac/blood-ffi/$f"; refused "$f changed since" "made of other sources (own )" "${ask[@]}"; back; done
    f=$(cd "$c/mac/blood-ffi" && ls for-tests/*/*.blood | head -1); echo "// later" >> "$c/mac/blood-ffi/$f"; refused "$f changed since" "made of other sources (with )" "${ask[@]}"; back
    # Each script that is given libraries.
    printf '#!/bin/sh\nexit 0\n' > "$t/gen"; chmod +x "$t/gen"; export VB_CASES=$t/gen
    mkdir -p "$t/none"; for f in blood cargo; do printf '#!/bin/sh\nexit 1\n' > "$t/none/$f"; chmod +x "$t/none/$f"; done   # what comes after the question is not wanted
    rm "$t/libs/own/made-of"
    refused "residue.sh" "nothing says" sh "$c/mac/blood-ffi/residue.sh" "$t/libs"; refused "threads.sh" "nothing says" sh "$c/mac/blood-ffi/threads.sh" "$t/libs"
    refused "freed/run.sh" "nothing says" env PATH="$t/none:$PATH" bash "$c/mac/blood-ffi/freed/run.sh" "$t/libs/own" "$t/freed"; refused "freed/pieces.sh" "nothing says" bash "$c/mac/blood-ffi/freed/pieces.sh" "$t/libs/own" "$t/pieces"
    refused "unlock.sh, a folder of CORE" "nothing says" env CORE="$t/libs/own" sh "$c/mac/differential/unlock.sh" here
    rm -rf "$t/w"; mkdir -p "$t/w/blood"; cp -r "$t/libs/own" "$t/w/blood/core"; refused "upgrade/broken.sh" "nothing says" sh "$c/checks/upgrade/broken.sh" "$t/w" "$t/new"
    printf '#!/bin/sh\nexit 0\n' > "$t/none/java"; chmod +x "$t/none/java"
    for m in "upgrade v26.9 1-3 25" "kinds v26.9,blood 1-1" "large v26.9 10000" "logs v26.9,blood,v26.9 1-9" "serve blood x"; do refused "upgrade/run.sh $m" "nothing says" env PATH="$t/none:$PATH" sh "$c/checks/upgrade/run.sh" "$t/w" $m; done
    n=$((n + 1)); env PATH="$t/none:$PATH" sh "$c/checks/upgrade/run.sh" "$t/w" logs v26.8,v26.9 1-9 > "$t/said" 2>&1 || true; ! grep -q FRESH "$t/said" || { echo "upgrade/run.sh asks where no Blood core is: $(tail -1 "$t/said")"; bad=1; }
    # A core.wasm of before over a library nobody knows: built anew, here with a compiler that does not run, and no case of the old one.
    rm -rf "$t/w"; mkdir -p "$t/w" "$t/node"; cp -r "$t/libs/own" "$t/w/core"; echo old > "$t/w/core/core.wasm"; printf '#!/bin/sh\n: > "%s/compared"\n' "$t" > "$t/node/node"; chmod +x "$t/node/node"; rm -f "$t/compared"
    mkdir -p "$c/target/mac-cases/release"; cp "$t/gen" "$c/target/mac-cases/release/vb-mac-cases"
    refused "wasm/run.sh" "nothing says" env PATH="$t/node:$t/none:$PATH" sh "$c/checks/watch/wasm/run.sh" "$t/w" slice; [ ! -e "$t/compared" ] || { echo "COMPARED: wasm/run.sh went on with the core.wasm of before"; bad=1; }
    # run.sh builds its own: here with a compiler that does not run, over good libraries of before. It is not to get as far as a case.
    mkdir -p "$c/target/mac-cases/release"; cp "$t/gen" "$c/target/mac-cases/release/vb-mac-cases"
    rm -rf "$c/target/mac-diff"; mkdir -p "$c/target/mac-diff"; give; cp -r "$t/libs/own" "$t/libs/clang" "$c/target/mac-diff/"; for v in own clang; do printf '#!/bin/sh\n: > "%s/compared"\n' "$t" > "$c/target/mac-diff/$v/test"; chmod +x "$c/target/mac-diff/$v/test"; done; rm -f "$t/compared"
    refused "run.sh, a build that failed over good libraries" "it has no library" env PATH="$t/none:$PATH" sh "$c/mac/differential/run.sh" 1 slice
    [ ! -e "$t/compared" ] || { echo "COMPARED: run.sh went on with the program of before"; bad=1; }
}
git -C "$c" add -A mac checks; git -C "$c" commit -q --allow-empty -m start; start=$(git -C "$c" rev-parse HEAD)
all; [ $bad = 0 ] || { echo "NOT as expected"; exit 1; }; echo "$n folders and scripts as they should be"
# The broken copies.
caught=0 m=0
while IFS='|' read -r file edit; do
    m=$((m + 1)); sed "$edit" "$c/mac/$file" > "$t/edited"; ! cmp -s "$t/edited" "$c/mac/$file" || { echo "THE EDIT CHANGED NOTHING: $file $edit"; continue; }
    cat "$t/edited" > "$c/mac/$file"; git -C "$c" commit -qam broken; good=$start start=$(git -C "$c" rev-parse HEAD)
    # build.sh is a source of its library, and writes the lines: good libraries are given what the broken one would have written.
    keep=$libs; libs=$t/known; rm -rf "$libs"; mkdir "$libs"; for v in own clang; do cp -r "$keep/$v" "$libs/$v"; rm -f "$libs/$v/now"; done
    printf 'ports x\nown x\n%s\nlibrary %s\n' "$(grep '^with ' "$libs/own/made-of")" "$(sed -n 's/^library //p' "$libs/own/made-of")" > "$t/made"; cp -r "$libs/own" "$t/ask"; cp "$t/made" "$t/ask/made-of"
    "$c/mac/blood-ffi/build.sh" --is-fresh "$t/ask" 2> /dev/null
    for v in own clang; do [ ! -s "$t/ask/now" ] || { grep -vE '^(ports|own|with) ' "$libs/$v/made-of" > "$t/rest"; cat "$t/ask/now" "$t/rest" > "$libs/$v/made-of"; }; done; rm -rf "$t/ask"
    bad=0; all > "$t/found"; if [ $bad = 1 ]; then caught=$((caught + 1)); echo "caught: $file: $({ grep -E '^(TAKEN|COMPARED)' "$t/found"; cat "$t/found"; } | head -1 | cut -c1-110)"; else echo "MISSED: $file $edit"; fi
    libs=$keep start=$good; back
done <<'L'
differential/unlock.sh|/^"$b" --is-fresh/d
../checks/upgrade/broken.sh|/--is-fresh/d
../checks/upgrade/run.sh|/--is-fresh/d
../checks/watch/wasm/run.sh|s/ \&\& "$root.mac.blood-ffi.build.sh" --is-fresh "$w.core"//
blood-ffi/residue.sh|/--is-fresh/d
blood-ffi/threads.sh|/--is-fresh/d
blood-ffi/freed/run.sh|s/"$ffi.build.sh" --is-fresh "$lib"; //
blood-ffi/freed/pieces.sh|s/"$here.*build.sh" --is-fresh "$lib"; //
differential/run.sh|/^rm -f .*own.libvulti_blood.a/d;/--is-fresh/d
blood-ffi/build.sh|/|| { no "it has no library"/d
blood-ffi/build.sh|/|| { no "nothing says/d
blood-ffi/build.sh|/|| { no "its library is another/d
blood-ffi/build.sh|/^        ! grep -q '^changed '/d
blood-ffi/build.sh|/|| { no "made of other sources/d
blood-ffi/build.sh|s/^\(    echo "ports \).*/\1x"/
blood-ffi/build.sh|s/ "$here".schema.\*.toml "$here.gather.py"/ "$here\/gather.py"/
blood-ffi/build.sh|s/c=other/c=/g
L
echo "$caught of $m caught"; [ $caught = $m ] && echo "as expected" || { echo "NOT as expected"; exit 1; }
