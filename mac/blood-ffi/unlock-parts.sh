#!/bin/sh
# A vault opened in parts (`unlocked_vault_open_some`) is the same as one opened at once, with 1, 4 and 8 threads; then each broken copy must be told apart.
#   mac/blood-ffi/unlock-parts.sh [scratch folder outside the checkout]
set -eu
here=$(cd "$(dirname "$0")" && pwd); t=${1:-$(mktemp -d)}; mkdir -p "$t"; bad=0
make() { d=$1; shift; mkdir -p "$d" "$d.cache"; BLOOD_CACHE_DIR="$d.cache" "$here/build.sh" -o "$d" "$@" > "$d/log" 2>&1 && cc -O2 -Wall -Wextra -DPARTS -I"$d" "$here/../differential/speed/unlock.c" "$d/libvulti_blood.a" -o "$d/unlock" -lm -lpthread -ldl || { tail -5 "$d/log"; return 1; }; }
same() { for n in 1 4 8; do for f in few many; do echo "$n threads: $(BLOOD_THREADS=$n "$1/unlock" parts "$t/$f" 2>&1 | sort -r | head -1)"; done; done; }
for v in own clang; do
    if [ $v = own ]; then make "$t/$v"; else make "$t/$v" --clang; fi
    [ -s "$t/many" ] || { "$t/own/unlock" make "$t/few" 30; "$t/own/unlock" make "$t/many" 2100; }
    same "$t/$v" > "$t/$v.said"; echo "== $v"; cat "$t/$v.said"; [ "$(grep -c ' 0 wrong$' "$t/$v.said")" = 6 ] || bad=1
done
while IFS='|' read -r what edit; do
    if make "$t/broken" --edit "$edit" mac/reconcile.blood; then
        if same "$t/broken" | grep -v ' 0 wrong$' | head -1 | grep .; then echo "caught: $what"; else echo "MISSED: $what"; bad=1; fi
    else echo "NOT BUILT: $what"; bad=1; fi
done <<'L'
all of them at once|s/if names.len() < most { names.push/if true { names.push/
one that does not open counts as opened|s/if all\[first\].some\[at\].opened { open += 1 }/open += 1/
the last of each few is left out|s/for i in at..std.num.min(at + AT_A_TIME, names.len())/for i in at..std.num.min(at + AT_A_TIME - 1, names.len())/
what one thread opened is dropped|s/for i in 0..hands { if all\[i\].kept/for i in 0..std.num.max(hands - 1, 1) { if all[i].kept/
it says that there are more to the end|s/    open > 0 \&\& shut > names.len()$/    open > 0/
L
[ $bad = 0 ] && echo "as expected" || { echo "NOT as expected"; exit 1; }
